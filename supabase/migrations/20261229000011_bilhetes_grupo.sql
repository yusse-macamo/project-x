-- Bilhetes de grupo: um QR por compra, com os nomes de quem vai, 5% de
-- desconto a partir de 5 bilhetes, e entrada em dois passos (ler o QR só
-- consulta; o porteiro encerra a compra de uma vez).

-- ---------------------------------------------------------------- colunas

alter table public.encomendas_bilhetes
  add column desconto_percentual numeric(5, 2) not null default 0
    check (desconto_percentual between 0 and 50),
  add column nomes text[],
  -- O código do QR da compra; atribuído quando a compra fica paga.
  add column codigo_entrada text unique
    check (codigo_entrada is null or codigo_entrada ~ '^[2-9A-HJKMNP-Z]{10}$');

-- A posição do nome na compra (os bilhetes nascem todos no mesmo instante).
alter table public.bilhetes
  add column ordem smallint not null default 0;

-- ---------------------------------------------------------------- códigos

-- Os códigos de compra e os de bilhete (papel) partilham o mesmo espaço:
-- um código nunca pode existir nas duas tabelas.
create or replace function privado.gerar_codigo_bilhete()
returns text
language plpgsql
volatile
set search_path = ''
as $$
declare
  alfabeto constant text := '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  bytes bytea;
  candidato text;
begin
  loop
    bytes := uuid_send(gen_random_uuid());
    candidato := '';
    for i in 0..9 loop
      candidato := candidato || substr(alfabeto, (get_byte(bytes, i) % 31) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.bilhetes b where b.codigo = candidato)
      and not exists (
        select 1 from public.encomendas_bilhetes e where e.codigo_entrada = candidato
      );
  end loop;
  return candidato;
end;
$$;

-- Compras já pagas antes desta migração ganham o seu código de grupo.
update public.encomendas_bilhetes
   set codigo_entrada = privado.gerar_codigo_bilhete()
 where estado = 'paga' and codigo_entrada is null;

-- ---------------------------------------------------------------- emissão

create or replace function privado.emitir_bilhetes(encomenda uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.encomendas_bilhetes;
  titulo text;
  comprador text;
  codigo text;
begin
  select * into e from public.encomendas_bilhetes where id = encomenda;
  select ev.titulo into titulo from public.eventos ev where ev.id = e.evento_id;
  select p.nome into comprador from public.perfis p where p.id = e.comprador_id;
  codigo := privado.gerar_codigo_bilhete();
  update public.encomendas_bilhetes set codigo_entrada = codigo where id = e.id;
  -- Um bilhete por pessoa (para o relatório e as entradas); o QR é o da compra.
  for i in 1..e.quantidade loop
    insert into public.bilhetes (
      evento_id, tipo_bilhete_id, encomenda_id, codigo, titular_nome, ordem
    ) values (
      e.evento_id, e.tipo_bilhete_id, e.id, privado.gerar_codigo_bilhete(),
      coalesce(nullif(e.nomes[i], ''), comprador), i
    );
  end loop;

  if e.telefone_pagamento is not null
     and to_regclass('privado.sms_pendentes') is not null then
    execute 'insert into privado.sms_pendentes (telefone, mensagem) values ($1, $2)'
      using e.telefone_pagamento,
            left('All with us: ' || e.quantidade || ' bilhete(s) para ' || titulo
                 || '. Código: ' || substr(codigo, 1, 3) || '-' || substr(codigo, 4, 4)
                 || '-' || substr(codigo, 8, 3) || '. Mostra-o à porta.', 600);
  end if;
end;
$$;

-- ---------------------------------------------------------------- compra

drop function public.comprar_bilhetes(uuid, integer, text);

create function public.comprar_bilhetes(
  tipo uuid,
  quantidade integer,
  metodo text,
  nomes text[]
)
returns public.encomendas_bilhetes
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.tipos_bilhete;
  ev public.eventos;
  limpos text[] := '{}';
  nome text;
  desconto numeric(5, 2) := 0;
  preco numeric(10, 2);
  comissao numeric(10, 2);
  taxa numeric(10, 2) := 0;
  nova_referencia text;
  nova public.encomendas_bilhetes;
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'sem_sessao';
  end if;
  if quantidade is null or quantidade not between 1 and 10 then
    raise exception using errcode = 'P0001', message = 'quantidade_invalida';
  end if;
  if metodo not in ('mpesa', 'emola') then
    raise exception using errcode = 'P0001', message = 'metodo_invalido';
  end if;
  if coalesce(array_length(nomes, 1), 0) <> quantidade then
    raise exception using errcode = 'P0001', message = 'nomes_invalidos';
  end if;
  foreach nome in array nomes loop
    nome := btrim(regexp_replace(coalesce(nome, ''), '\s+', ' ', 'g'));
    if length(nome) not between 2 and 80 then
      raise exception using errcode = 'P0001', message = 'nomes_invalidos';
    end if;
    limpos := limpos || nome;
  end loop;

  select * into t from public.tipos_bilhete where id = tipo for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'bilhete_inexistente';
  end if;
  select * into ev from public.eventos where id = t.evento_id;
  if ev.estado <> 'publicado' or coalesce(ev.fim, ev.inicio + interval '6 hours') < now() then
    raise exception using errcode = 'P0001', message = 'evento_indisponivel';
  end if;
  if t.lotacao is not null and privado.lugares_ocupados(t.id) + quantidade > t.lotacao then
    raise exception using errcode = 'P0001', message = 'esgotado';
  end if;
  if (select count(*) from public.encomendas_bilhetes x
      where x.comprador_id = auth.uid() and x.estado = 'pendente'
        and x.expira_em > now()) >= 3 then
    raise exception using errcode = 'P0001', message = 'demasiadas_encomendas';
  end if;

  -- Desconto de grupo: 5% a partir de 5 bilhetes. A comissão é calculada
  -- sobre o preço já com desconto (o desconto sai da All with us e do
  -- organizador, na mesma proporção).
  if quantidade >= 5 then
    desconto := 5;
  end if;
  preco := round(t.preco_mt * (100 - desconto) / 100, 2);
  comissao := round(preco * ev.comissao_percentual / 100, 2);
  if ev.taxa_paga_pelo_cliente then
    taxa := comissao;
  end if;

  loop
    nova_referencia := 'EV-' || substr(privado.gerar_codigo_bilhete(), 1, 5);
    exit when not exists (
      select 1 from public.encomendas_bilhetes x where x.referencia = nova_referencia
    );
  end loop;

  insert into public.encomendas_bilhetes (
    evento_id, tipo_bilhete_id, comprador_id, quantidade, preco_unitario,
    taxa_unitaria, total, valor_organizador, valor_plataforma, referencia, metodo,
    desconto_percentual, nomes
  ) values (
    ev.id, t.id, auth.uid(), quantidade, t.preco_mt, taxa,
    (preco + taxa) * quantidade,
    (preco - case when ev.taxa_paga_pelo_cliente then 0 else comissao end) * quantidade,
    comissao * quantidade,
    nova_referencia, metodo, desconto, limpos
  ) returning * into nova;

  if nova.total = 0 then
    update public.encomendas_bilhetes
      set estado = 'paga', decidida_em = now()
      where id = nova.id;
    perform privado.emitir_bilhetes(nova.id);
    select * into nova from public.encomendas_bilhetes where id = nova.id;
  end if;
  return nova;
end;
$$;

-- ---------------------------------------------------------------- cliente

-- As compras pagas da pessoa, uma linha por QR, com o estado da entrada.
create function public.minhas_entradas()
returns table (
  encomenda_id uuid,
  codigo text,
  evento_id uuid,
  evento_titulo text,
  evento_inicio timestamptz,
  local_nome text,
  tipo_nome text,
  quantidade integer,
  nomes text[],
  por_entrar integer,
  encerrado_em timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select e.id, e.codigo_entrada, ev.id, ev.titulo, ev.inicio, ev.local_nome, t.nome,
    e.quantidade,
    (select array_agg(b.titular_nome order by b.ordem, b.id)
       from public.bilhetes b where b.encomenda_id = e.id),
    (select count(*)::integer from public.bilhetes b
       where b.encomenda_id = e.id and b.estado = 'valido'),
    (select max(b.usado_em) from public.bilhetes b where b.encomenda_id = e.id)
  from public.encomendas_bilhetes e
  join public.eventos ev on ev.id = e.evento_id
  join public.tipos_bilhete t on t.id = e.tipo_bilhete_id
  where e.comprador_id = auth.uid() and e.estado = 'paga'
    and e.codigo_entrada is not null
  order by ev.inicio desc;
$$;

-- ---------------------------------------------------------------- porta

-- Resultado comum de consultar e encerrar.
--   resultado: por_entrar | encerrado | encerrado_agora | por_pagar |
--              inexistente | anulado | outro_evento
--   origem:    compra | papel
create function privado.estado_entrada(evento uuid, entrada text, encerrar boolean)
returns table (
  resultado text,
  origem text,
  codigo_lido text,
  quantidade integer,
  nomes text[],
  tipo_nome text,
  comprador text,
  encerrado_em timestamptz,
  encerrado_por text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  c text := privado.normalizar_codigo(entrada);
  e public.encomendas_bilhetes;
  b public.bilhetes;
  nome_tipo text;
  nome_comprador text;
  lista text[];
  validos integer;
  quando timestamptz;
  quem text;
begin
  -- 1) O QR de uma compra.
  select * into e from public.encomendas_bilhetes x where x.codigo_entrada = c for update;
  if found then
    select t.nome into nome_tipo from public.tipos_bilhete t where t.id = e.tipo_bilhete_id;
    select p.nome into nome_comprador from public.perfis p where p.id = e.comprador_id;
    if e.evento_id <> evento then
      return query select 'outro_evento', 'compra', c, e.quantidade::integer, null::text[],
        nome_tipo, null::text, null::timestamptz, null::text;
      return;
    end if;
    if e.estado <> 'paga' then
      return query select 'por_pagar', 'compra', c, e.quantidade::integer, e.nomes,
        nome_tipo, nome_comprador, null::timestamptz, null::text;
      return;
    end if;
    -- O bloqueio dos bilhetes impede duas portas de encerrarem ao mesmo tempo.
    perform 1 from public.bilhetes x where x.encomenda_id = e.id for update;
    select array_agg(x.titular_nome order by x.ordem, x.id),
           count(*) filter (where x.estado = 'valido')
      into lista, validos
      from public.bilhetes x where x.encomenda_id = e.id and x.estado <> 'anulado';
    if coalesce(array_length(lista, 1), 0) = 0 then
      return query select 'anulado', 'compra', c, e.quantidade::integer, e.nomes,
        nome_tipo, nome_comprador, null::timestamptz, null::text;
      return;
    end if;
    if validos > 0 and encerrar then
      update public.bilhetes
        set estado = 'usado', usado_em = now(), validado_por = auth.uid()
        where encomenda_id = e.id and estado = 'valido';
      select p.nome into quem from public.perfis p where p.id = auth.uid();
      return query select 'encerrado_agora', 'compra', c, array_length(lista, 1), lista,
        nome_tipo, nome_comprador, now(), quem;
      return;
    end if;
    if validos > 0 then
      return query select 'por_entrar', 'compra', c, array_length(lista, 1), lista,
        nome_tipo, nome_comprador, null::timestamptz, null::text;
      return;
    end if;
    select x.usado_em, p.nome into quando, quem
      from public.bilhetes x left join public.perfis p on p.id = x.validado_por
      where x.encomenda_id = e.id and x.estado = 'usado'
      order by x.usado_em desc limit 1;
    return query select 'encerrado', 'compra', c, array_length(lista, 1), lista,
      nome_tipo, nome_comprador, quando, quem;
    return;
  end if;

  -- 2) Um bilhete individual (papel, ou de uma compra antiga).
  select * into b from public.bilhetes x where x.codigo = c for update;
  if not found then
    return query select 'inexistente', null::text, c, 0, null::text[],
      null::text, null::text, null::timestamptz, null::text;
    return;
  end if;
  select t.nome into nome_tipo from public.tipos_bilhete t where t.id = b.tipo_bilhete_id;
  lista := case when b.titular_nome is null then null else array[b.titular_nome] end;
  if b.evento_id <> evento then
    return query select 'outro_evento', 'papel', c, 1, null::text[],
      nome_tipo, null::text, null::timestamptz, null::text;
  elsif b.estado = 'anulado' then
    return query select 'anulado', 'papel', c, 1, lista,
      nome_tipo, null::text, null::timestamptz, null::text;
  elsif b.estado = 'usado' then
    select p.nome into quem from public.perfis p where p.id = b.validado_por;
    return query select 'encerrado', 'papel', c, 1, lista,
      nome_tipo, null::text, b.usado_em, quem;
  elsif encerrar then
    update public.bilhetes
      set estado = 'usado', usado_em = now(), validado_por = auth.uid()
      where id = b.id;
    select p.nome into quem from public.perfis p where p.id = auth.uid();
    return query select 'encerrado_agora', 'papel', c, 1, lista,
      nome_tipo, null::text, now(), quem;
  else
    return query select 'por_entrar', 'papel', c, 1, lista,
      nome_tipo, null::text, null::timestamptz, null::text;
  end if;
end;
$$;

-- Ler o QR: só mostra, não muda nada.
create function public.consultar_entrada(evento uuid, codigo text)
returns table (
  resultado text, origem text, codigo_lido text, quantidade integer, nomes text[],
  tipo_nome text, comprador text, encerrado_em timestamptz, encerrado_por text
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not (privado.eh_admin() or privado.eh_porteiro(evento)) then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  return query select * from privado.estado_entrada(evento, consultar_entrada.codigo, false);
end;
$$;

-- O porteiro deixa entrar: fecha a compra inteira de uma vez.
create function public.encerrar_entrada(evento uuid, codigo text)
returns table (
  resultado text, origem text, codigo_lido text, quantidade integer, nomes text[],
  tipo_nome text, comprador text, encerrado_em timestamptz, encerrado_por text
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not (privado.eh_admin() or privado.eh_porteiro(evento)) then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  return query select * from privado.estado_entrada(evento, encerrar_entrada.codigo, true);
end;
$$;

-- Para portas sem rede: as compras pagas (um QR cada) e os bilhetes em papel.
create function public.entradas_para_portaria(evento uuid)
returns table (
  codigo text, origem text, quantidade integer, nomes text[], tipo_nome text,
  encerrado boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not (privado.eh_admin() or privado.eh_porteiro(evento)) then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  return query
    select e.codigo_entrada, 'compra'::text, count(b.id)::integer,
      array_agg(b.titular_nome order by b.ordem, b.id), t.nome,
      bool_and(b.estado = 'usado')
    from public.encomendas_bilhetes e
    join public.bilhetes b on b.encomenda_id = e.id and b.estado <> 'anulado'
    join public.tipos_bilhete t on t.id = e.tipo_bilhete_id
    where e.evento_id = evento and e.estado = 'paga' and e.codigo_entrada is not null
    group by e.id, t.nome
    union all
    select b.codigo, 'papel'::text, 1, null::text[], t.nome, b.estado = 'usado'
    from public.bilhetes b
    join public.tipos_bilhete t on t.id = b.tipo_bilhete_id
    where b.evento_id = evento and b.lote_id is not null and b.estado <> 'anulado';
end;
$$;

-- Entradas encerradas sem rede. Devolve os códigos que outra porta já
-- tinha encerrado (conflito = alguém tentou entrar duas vezes).
create or replace function public.registar_entradas_offline(evento uuid, entradas jsonb)
returns table (codigo text, conflito boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entrada jsonb;
  c text;
  quando timestamptz;
  e public.encomendas_bilhetes;
  b public.bilhetes;
  mudados integer;
begin
  if not (privado.eh_admin() or privado.eh_porteiro(evento)) then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  for entrada in select * from jsonb_array_elements(coalesce(entradas, '[]'::jsonb)) loop
    c := privado.normalizar_codigo(entrada ->> 'codigo');
    quando := coalesce((entrada ->> 'em')::timestamptz, now());
    select * into e from public.encomendas_bilhetes x
      where x.codigo_entrada = c and x.evento_id = evento and x.estado = 'paga'
      for update;
    if found then
      update public.bilhetes
        set estado = 'usado', usado_em = quando, validado_por = auth.uid()
        where encomenda_id = e.id and estado = 'valido';
      get diagnostics mudados = row_count;
      return query select c, mudados = 0;
      continue;
    end if;
    select * into b from public.bilhetes x
      where x.codigo = c and x.evento_id = evento
      for update;
    continue when not found;
    if b.estado = 'valido' then
      update public.bilhetes
        set estado = 'usado', usado_em = quando, validado_por = auth.uid()
        where id = b.id;
      return query select c, false;
    else
      return query select c, true;
    end if;
  end loop;
end;
$$;

-- A validação num só passo dava para "ler duas vezes"; sai.
drop function public.validar_bilhete(uuid, text);
drop function public.bilhetes_para_portaria(uuid);

-- ---------------------------------------------------------------- permissões

revoke execute on function privado.estado_entrada(uuid, text, boolean) from public, anon, authenticated;
revoke execute on function
  public.comprar_bilhetes(uuid, integer, text, text[]),
  public.minhas_entradas(),
  public.consultar_entrada(uuid, text),
  public.encerrar_entrada(uuid, text),
  public.entradas_para_portaria(uuid)
  from public, anon;
grant execute on function
  public.comprar_bilhetes(uuid, integer, text, text[]),
  public.minhas_entradas(),
  public.consultar_entrada(uuid, text),
  public.encerrar_entrada(uuid, text),
  public.entradas_para_portaria(uuid)
  to authenticated;
