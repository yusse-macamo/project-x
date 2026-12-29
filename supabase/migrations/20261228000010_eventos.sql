-- Eventos e bilhetes.
--
-- Os administradores criam os eventos em nome dos organizadores. O cliente
-- compra com pagamento manual por M-Pesa/e-Mola para a conta da All with us,
-- com uma referência; um administrador confirma o pagamento e os bilhetes
-- nascem nesse momento. Bilhetes em papel são gerados em lotes pelo
-- administrador. À porta, os porteiros do evento validam o código (cada
-- bilhete só entra uma vez). O relatório diz quanto pagar ao organizador e
-- quanto fica de comissão.
--
-- Valores em meticais, com duas casas. Depende da 000009 (privado.eh_admin).

create type public.estado_evento as enum ('rascunho', 'publicado', 'cancelado');
create type public.estado_encomenda as enum (
  'pendente',       -- à espera de pagamento
  'por_confirmar',  -- o cliente diz que pagou
  'paga',
  'rejeitada',
  'cancelada',
  'expirada'
);
create type public.estado_bilhete as enum ('valido', 'usado', 'anulado');

-- ---------------------------------------------------------------- eventos

create table public.eventos (
  id uuid primary key default gen_random_uuid(),
  cidade text not null check (cidade in ('vilankulos', 'maputo')),
  titulo text not null check (length(btrim(titulo)) between 3 and 120),
  descricao text not null default '' check (length(descricao) <= 4000),
  local_nome text not null check (length(btrim(local_nome)) between 2 and 160),
  inicio timestamptz not null,
  fim timestamptz check (fim is null or fim > inicio),
  cartaz_caminho text,
  organizador_nome text not null check (length(btrim(organizador_nome)) between 2 and 120),
  organizador_telefone text,
  comissao_percentual numeric(5, 2) not null default 8
    check (comissao_percentual between 0 and 50),
  -- true: o cliente paga a comissão por cima do preço (taxa de serviço);
  -- false: sai do preço, e o organizador recebe o preço menos a comissão.
  taxa_paga_pelo_cliente boolean not null default false,
  estado public.estado_evento not null default 'rascunho',
  criado_por uuid references auth.users (id) on delete set null default auth.uid(),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create index eventos_publicados on public.eventos (cidade, inicio)
  where estado = 'publicado';

create trigger eventos_atualizado_em
  before update on public.eventos
  for each row execute function privado.definir_atualizado_em();

create table public.tipos_bilhete (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventos (id) on delete cascade,
  nome text not null check (length(btrim(nome)) between 1 and 60),
  preco_mt numeric(10, 2) not null check (preco_mt >= 0),
  lotacao integer check (lotacao is null or lotacao > 0),
  ordem smallint not null default 0
);

create index tipos_bilhete_do_evento on public.tipos_bilhete (evento_id, ordem);

-- Números para onde o cliente envia o dinheiro. Uma só linha.
create table public.definicoes_pagamento (
  id boolean primary key default true check (id),
  mpesa_numero text,
  mpesa_titular text,
  emola_numero text,
  emola_titular text,
  atualizado_em timestamptz not null default now()
);

insert into public.definicoes_pagamento (id) values (true);

create trigger definicoes_pagamento_atualizado_em
  before update on public.definicoes_pagamento
  for each row execute function privado.definir_atualizado_em();

-- ---------------------------------------------------------------- compras

create table public.encomendas_bilhetes (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventos (id),
  tipo_bilhete_id uuid not null references public.tipos_bilhete (id),
  comprador_id uuid not null references auth.users (id) on delete cascade,
  quantidade smallint not null check (quantidade between 1 and 10),
  preco_unitario numeric(10, 2) not null,
  taxa_unitaria numeric(10, 2) not null default 0,
  total numeric(10, 2) not null,
  -- Fixados na compra: mudar a comissão depois não mexe no que já se vendeu.
  valor_organizador numeric(10, 2) not null,
  valor_plataforma numeric(10, 2) not null,
  referencia text not null unique,
  metodo text not null check (metodo in ('mpesa', 'emola')),
  estado public.estado_encomenda not null default 'pendente',
  telefone_pagamento text,
  comprovativo text check (comprovativo is null or length(comprovativo) <= 60),
  motivo_rejeicao text,
  criada_em timestamptz not null default now(),
  expira_em timestamptz not null default now() + interval '2 hours',
  pagamento_indicado_em timestamptz,
  decidida_por uuid references auth.users (id) on delete set null,
  decidida_em timestamptz
);

create index encomendas_do_comprador on public.encomendas_bilhetes (comprador_id, criada_em desc);
create index encomendas_por_confirmar on public.encomendas_bilhetes (pagamento_indicado_em)
  where estado = 'por_confirmar';
create index encomendas_do_tipo on public.encomendas_bilhetes (tipo_bilhete_id)
  where estado in ('pendente', 'por_confirmar', 'paga');

create table public.lotes_papel (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventos (id),
  tipo_bilhete_id uuid not null references public.tipos_bilhete (id),
  quantidade integer not null check (quantidade between 1 and 1000),
  criado_por uuid references auth.users (id) on delete set null default auth.uid(),
  criado_em timestamptz not null default now()
);

create table public.bilhetes (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventos (id),
  tipo_bilhete_id uuid not null references public.tipos_bilhete (id),
  encomenda_id uuid references public.encomendas_bilhetes (id),
  lote_id uuid references public.lotes_papel (id),
  -- 10 caracteres sem os que se confundem (0/O, 1/I/L); mostrado como
  -- XXX-XXXX-XXX.
  codigo text not null unique check (codigo ~ '^[2-9A-HJKMNP-Z]{10}$'),
  titular_nome text,
  estado public.estado_bilhete not null default 'valido',
  usado_em timestamptz,
  validado_por uuid references auth.users (id) on delete set null,
  criado_em timestamptz not null default now(),
  check ((encomenda_id is null) <> (lote_id is null))
);

create index bilhetes_do_evento on public.bilhetes (evento_id);
create index bilhetes_da_encomenda on public.bilhetes (encomenda_id);

-- Quem valida bilhetes à porta de cada evento (gente do organizador).
create table public.porteiros_evento (
  evento_id uuid not null references public.eventos (id) on delete cascade,
  utilizador_id uuid not null references auth.users (id) on delete cascade,
  nomeado_por uuid references auth.users (id) on delete set null default auth.uid(),
  criado_em timestamptz not null default now(),
  primary key (evento_id, utilizador_id)
);

-- Pagamentos já feitos ao organizador (para o saldo do relatório).
create table public.pagamentos_organizador (
  id uuid primary key default gen_random_uuid(),
  evento_id uuid not null references public.eventos (id),
  valor numeric(10, 2) not null check (valor > 0),
  nota text check (nota is null or length(nota) <= 200),
  registado_por uuid references auth.users (id) on delete set null default auth.uid(),
  criado_em timestamptz not null default now()
);

-- ---------------------------------------------------------------- auxiliares

create function privado.gerar_codigo_bilhete()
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
    -- gen_random_uuid usa o gerador seguro do Postgres; 10 dos seus bytes
    -- dão ~49 bits, mais do que chega para ninguém adivinhar um código.
    bytes := uuid_send(gen_random_uuid());
    candidato := '';
    for i in 0..9 loop
      candidato := candidato || substr(alfabeto, (get_byte(bytes, i) % 31) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.bilhetes b where b.codigo = candidato);
  end loop;
  return candidato;
end;
$$;

create function privado.normalizar_codigo(entrada text)
returns text
language sql
immutable
set search_path = ''
as $$
  select upper(regexp_replace(coalesce(entrada, ''), '[^A-Za-z0-9]', '', 'g'));
$$;

-- Lugares já tomados de um tipo de bilhete: encomendas em curso ou pagas,
-- mais os bilhetes em papel.
create function privado.lugares_ocupados(tipo uuid)
returns integer
language sql
stable
set search_path = ''
as $$
  select coalesce((
    select sum(e.quantidade)::integer from public.encomendas_bilhetes e
    where e.tipo_bilhete_id = tipo
      and (e.estado in ('por_confirmar', 'paga')
           or (e.estado = 'pendente' and e.expira_em > now()))
  ), 0) + coalesce((
    select sum(l.quantidade)::integer from public.lotes_papel l
    where l.tipo_bilhete_id = tipo
  ), 0);
$$;

create function privado.eh_porteiro(evento uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.porteiros_evento p
    where p.evento_id = evento and p.utilizador_id = auth.uid()
  );
$$;

grant execute on function privado.eh_porteiro(uuid) to authenticated;

-- Cria os bilhetes de uma encomenda paga e, se a fila de SMS do gateway
-- existir (migração 000007), manda os códigos ao número que pagou.
create function privado.emitir_bilhetes(encomenda uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.encomendas_bilhetes;
  titulo text;
  nome text;
  codigos text[] := '{}';
  novo text;
begin
  select * into e from public.encomendas_bilhetes where id = encomenda;
  select ev.titulo into titulo from public.eventos ev where ev.id = e.evento_id;
  select p.nome into nome from public.perfis p where p.id = e.comprador_id;
  for i in 1..e.quantidade loop
    novo := privado.gerar_codigo_bilhete();
    insert into public.bilhetes (evento_id, tipo_bilhete_id, encomenda_id, codigo, titular_nome)
    values (e.evento_id, e.tipo_bilhete_id, e.id, novo, nome);
    codigos := codigos || (substr(novo, 1, 3) || '-' || substr(novo, 4, 4) || '-' || substr(novo, 8, 3));
  end loop;

  if e.telefone_pagamento is not null
     and to_regclass('privado.sms_pendentes') is not null then
    execute 'insert into privado.sms_pendentes (telefone, mensagem) values ($1, $2)'
      using e.telefone_pagamento,
            left('All with us: bilhete(s) para ' || titulo || ': '
                 || array_to_string(codigos, ', ') || '. Mostra o código à porta.', 600);
  end if;
end;
$$;

-- Uma encomenda pendente fora do prazo já não guarda lugar: só continua se
-- os lugares ainda chegarem.
create function privado.garantir_lugares_se_expirada(e public.encomendas_bilhetes)
returns void
language plpgsql
set search_path = ''
as $$
declare
  t public.tipos_bilhete;
begin
  if e.estado <> 'pendente' or e.expira_em >= now() then
    return;
  end if;
  select * into t from public.tipos_bilhete where id = e.tipo_bilhete_id for update;
  if t.lotacao is not null
     and privado.lugares_ocupados(t.id) + e.quantidade > t.lotacao then
    raise exception using errcode = 'P0001', message = 'esgotado';
  end if;
end;
$$;

-- ---------------------------------------------------------------- RPCs: cliente

create function public.comprar_bilhetes(tipo uuid, quantidade integer, metodo text)
returns public.encomendas_bilhetes
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.tipos_bilhete;
  ev public.eventos;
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

  -- O bloqueio do tipo de bilhete impede duas compras de passarem a lotação.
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

  comissao := round(t.preco_mt * ev.comissao_percentual / 100, 2);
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
    taxa_unitaria, total, valor_organizador, valor_plataforma, referencia, metodo
  ) values (
    ev.id, t.id, auth.uid(), quantidade, t.preco_mt, taxa,
    (t.preco_mt + taxa) * quantidade,
    (t.preco_mt - case when ev.taxa_paga_pelo_cliente then 0 else comissao end) * quantidade,
    comissao * quantidade,
    nova_referencia, metodo
  ) returning * into nova;

  -- Bilhetes grátis não precisam de pagamento.
  if nova.total = 0 then
    update public.encomendas_bilhetes
      set estado = 'paga', decidida_em = now()
      where id = nova.id
      returning * into nova;
    perform privado.emitir_bilhetes(nova.id);
  end if;
  return nova;
end;
$$;

create function public.indicar_pagamento(encomenda uuid, telefone text, comprovativo text)
returns public.encomendas_bilhetes
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.encomendas_bilhetes;
begin
  select * into e from public.encomendas_bilhetes
    where id = encomenda and comprador_id = auth.uid() for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'encomenda_inexistente';
  end if;
  if e.estado <> 'pendente' then
    raise exception using errcode = 'P0001', message = 'transicao_invalida';
  end if;
  -- Quem pagou mesmo no fim do prazo não perde o dinheiro: aceita-se
  -- enquanto ainda houver lugares.
  perform privado.garantir_lugares_se_expirada(e);
  if indicar_pagamento.telefone is null
     or indicar_pagamento.telefone !~ '^\+?[0-9]{9,15}$' then
    raise exception using errcode = 'P0001', message = 'telefone_invalido';
  end if;
  update public.encomendas_bilhetes
    set estado = 'por_confirmar',
        telefone_pagamento = indicar_pagamento.telefone,
        comprovativo = nullif(btrim(indicar_pagamento.comprovativo), ''),
        pagamento_indicado_em = now()
    where id = encomenda
    returning * into e;
  return e;
end;
$$;

create function public.cancelar_encomenda(encomenda uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.encomendas_bilhetes
    set estado = 'cancelada'
    where id = encomenda and comprador_id = auth.uid() and estado = 'pendente';
  if not found then
    raise exception using errcode = 'P0001', message = 'transicao_invalida';
  end if;
end;
$$;

-- ---------------------------------------------------------------- RPCs: administração

create function public.encomendas_por_confirmar()
returns table (
  id uuid,
  referencia text,
  evento_titulo text,
  tipo_nome text,
  quantidade smallint,
  total numeric,
  metodo text,
  estado public.estado_encomenda,
  comprador_nome text,
  telefone_pagamento text,
  comprovativo text,
  pagamento_indicado_em timestamptz,
  criada_em timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  return query
    select e.id, e.referencia, ev.titulo, t.nome, e.quantidade, e.total,
           e.metodo, e.estado, p.nome, e.telefone_pagamento, e.comprovativo,
           e.pagamento_indicado_em, e.criada_em
    from public.encomendas_bilhetes e
    join public.eventos ev on ev.id = e.evento_id
    join public.tipos_bilhete t on t.id = e.tipo_bilhete_id
    left join public.perfis p on p.id = e.comprador_id
    where e.estado = 'por_confirmar'
       or (e.estado = 'pendente' and e.expira_em > now())
    order by (e.estado = 'por_confirmar') desc,
             coalesce(e.pagamento_indicado_em, e.criada_em);
end;
$$;

create function public.decidir_pagamento(encomenda uuid, aprovar boolean, motivo text default null)
returns public.encomendas_bilhetes
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.encomendas_bilhetes;
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  select * into e from public.encomendas_bilhetes where id = encomenda for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'encomenda_inexistente';
  end if;
  -- Também se aceita uma pendente: o admin pode ver o dinheiro antes de o
  -- cliente carregar em "Já paguei".
  if e.estado not in ('pendente', 'por_confirmar') then
    raise exception using errcode = 'P0001', message = 'transicao_invalida';
  end if;
  if not aprovar and (motivo is null or btrim(motivo) = '') then
    raise exception using errcode = 'P0001', message = 'motivo_em_falta';
  end if;
  if aprovar and e.estado = 'pendente' then
    perform privado.garantir_lugares_se_expirada(e);
  end if;

  update public.encomendas_bilhetes
    set estado = case when aprovar then 'paga'::public.estado_encomenda
                      else 'rejeitada'::public.estado_encomenda end,
        motivo_rejeicao = case when aprovar then null else btrim(motivo) end,
        decidida_por = auth.uid(),
        decidida_em = now()
    where id = encomenda
    returning * into e;

  if aprovar then
    perform privado.emitir_bilhetes(e.id);
  end if;
  return e;
end;
$$;

create function public.gerar_lote_papel(tipo uuid, quantidade integer)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.tipos_bilhete;
  lote uuid;
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  if quantidade is null or quantidade not between 1 and 1000 then
    raise exception using errcode = 'P0001', message = 'quantidade_invalida';
  end if;
  select * into t from public.tipos_bilhete where id = tipo for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'bilhete_inexistente';
  end if;
  if t.lotacao is not null and privado.lugares_ocupados(t.id) + quantidade > t.lotacao then
    raise exception using errcode = 'P0001', message = 'esgotado';
  end if;

  insert into public.lotes_papel (evento_id, tipo_bilhete_id, quantidade)
    values (t.evento_id, t.id, quantidade)
    returning id into lote;
  for i in 1..quantidade loop
    insert into public.bilhetes (evento_id, tipo_bilhete_id, lote_id, codigo)
      values (t.evento_id, t.id, lote, privado.gerar_codigo_bilhete());
  end loop;
  return lote;
end;
$$;

create function public.registar_pagamento_organizador(evento uuid, valor numeric, nota text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  insert into public.pagamentos_organizador (evento_id, valor, nota)
    values (evento, valor, nullif(btrim(nota), ''));
end;
$$;

-- Por tipo de bilhete: vendas na app, papel e entradas. O dinheiro das
-- vendas na app passa pela All with us; o do papel fica com o organizador,
-- que deve a comissão dos bilhetes em papel que entraram.
create function public.relatorio_evento(evento uuid)
returns table (
  tipo_id uuid,
  tipo_nome text,
  preco numeric,
  vendidos_app integer,
  recebido_app numeric,
  organizador_app numeric,
  comissao_app numeric,
  papel_gerados integer,
  papel_usados integer,
  comissao_papel numeric,
  entradas integer
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  percentual numeric;
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  select ev.comissao_percentual into percentual from public.eventos ev where ev.id = evento;
  return query
    select t.id, t.nome, t.preco_mt,
      coalesce((select sum(e.quantidade)::integer from public.encomendas_bilhetes e
                where e.tipo_bilhete_id = t.id and e.estado = 'paga'), 0),
      coalesce((select sum(e.total) from public.encomendas_bilhetes e
                where e.tipo_bilhete_id = t.id and e.estado = 'paga'), 0),
      coalesce((select sum(e.valor_organizador) from public.encomendas_bilhetes e
                where e.tipo_bilhete_id = t.id and e.estado = 'paga'), 0),
      coalesce((select sum(e.valor_plataforma) from public.encomendas_bilhetes e
                where e.tipo_bilhete_id = t.id and e.estado = 'paga'), 0),
      (select count(*)::integer from public.bilhetes b
        where b.tipo_bilhete_id = t.id and b.lote_id is not null),
      (select count(*)::integer from public.bilhetes b
        where b.tipo_bilhete_id = t.id and b.lote_id is not null and b.estado = 'usado'),
      round(t.preco_mt * percentual / 100, 2) * (select count(*) from public.bilhetes b
        where b.tipo_bilhete_id = t.id and b.lote_id is not null and b.estado = 'usado'),
      (select count(*)::integer from public.bilhetes b
        where b.tipo_bilhete_id = t.id and b.estado = 'usado')
    from public.tipos_bilhete t
    where t.evento_id = evento
    order by t.ordem, t.nome;
end;
$$;

create function public.nomear_porteiro(evento uuid, email_alvo text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  alvo uuid;
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  select u.id into alvo from auth.users u where lower(u.email) = lower(btrim(email_alvo));
  if alvo is null then
    raise exception using errcode = 'P0001', message = 'conta_inexistente';
  end if;
  insert into public.porteiros_evento (evento_id, utilizador_id)
    values (evento, alvo)
    on conflict do nothing;
end;
$$;

create function public.retirar_porteiro(evento uuid, alvo uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  delete from public.porteiros_evento where evento_id = evento and utilizador_id = alvo;
end;
$$;

create function public.listar_porteiros(evento uuid)
returns table (utilizador_id uuid, nome text, email text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  return query
    select p.utilizador_id, pf.nome, u.email::text
    from public.porteiros_evento p
    join auth.users u on u.id = p.utilizador_id
    left join public.perfis pf on pf.id = p.utilizador_id
    where p.evento_id = evento
    order by pf.nome;
end;
$$;

-- ---------------------------------------------------------------- RPCs: porta

-- Eventos em que a pessoa valida bilhetes (os admins validam em todos).
create function public.eventos_para_validar()
returns setof public.eventos
language sql
stable
security definer
set search_path = ''
as $$
  select ev.* from public.eventos ev
  where ev.estado = 'publicado'
    and coalesce(ev.fim, ev.inicio + interval '6 hours') > now() - interval '1 day'
    and (privado.eh_admin() or exists (
      select 1 from public.porteiros_evento p
      where p.evento_id = ev.id and p.utilizador_id = auth.uid()))
  order by ev.inicio;
$$;

create function public.validar_bilhete(evento uuid, codigo text)
returns table (
  resultado text,   -- valido | ja_usado | inexistente | anulado | outro_evento
  tipo_nome text,
  titular text,
  usado_em timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  b public.bilhetes;
  nome_tipo text;
begin
  if not (privado.eh_admin() or privado.eh_porteiro(evento)) then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  -- O bloqueio garante que duas portas ao mesmo tempo não deixam entrar
  -- o mesmo código duas vezes.
  select * into b from public.bilhetes x
    where x.codigo = privado.normalizar_codigo(validar_bilhete.codigo)
    for update;
  if not found then
    return query select 'inexistente'::text, null::text, null::text, null::timestamptz;
    return;
  end if;
  select t.nome into nome_tipo from public.tipos_bilhete t where t.id = b.tipo_bilhete_id;
  if b.evento_id <> evento then
    return query select 'outro_evento'::text, nome_tipo, b.titular_nome, null::timestamptz;
  elsif b.estado = 'anulado' then
    return query select 'anulado'::text, nome_tipo, b.titular_nome, null::timestamptz;
  elsif b.estado = 'usado' then
    return query select 'ja_usado'::text, nome_tipo, b.titular_nome, b.usado_em;
  else
    update public.bilhetes
      set estado = 'usado', usado_em = now(), validado_por = auth.uid()
      where id = b.id;
    return query select 'valido'::text, nome_tipo, b.titular_nome, now();
  end if;
end;
$$;

-- Para validar sem rede: a lista de códigos do evento, descarregada antes
-- de abrir as portas.
create function public.bilhetes_para_portaria(evento uuid)
returns table (codigo text, estado public.estado_bilhete, tipo_nome text, titular text)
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
    select b.codigo, b.estado, t.nome, b.titular_nome
    from public.bilhetes b
    join public.tipos_bilhete t on t.id = b.tipo_bilhete_id
    where b.evento_id = evento and b.estado <> 'anulado';
end;
$$;

-- Entradas validadas sem rede, enviadas quando a ligação volta. Devolve os
-- códigos que, entretanto, já tinham entrado por outra porta.
create function public.registar_entradas_offline(evento uuid, entradas jsonb)
returns table (codigo text, conflito boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  entrada jsonb;
  b public.bilhetes;
begin
  if not (privado.eh_admin() or privado.eh_porteiro(evento)) then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  for entrada in select * from jsonb_array_elements(coalesce(entradas, '[]'::jsonb)) loop
    select * into b from public.bilhetes x
      where x.codigo = privado.normalizar_codigo(entrada ->> 'codigo')
        and x.evento_id = evento
      for update;
    continue when not found;
    if b.estado = 'valido' then
      update public.bilhetes
        set estado = 'usado',
            usado_em = coalesce((entrada ->> 'em')::timestamptz, now()),
            validado_por = auth.uid()
        where id = b.id;
      return query select b.codigo, false;
    else
      return query select b.codigo, true;
    end if;
  end loop;
end;
$$;

-- ---------------------------------------------------------------- segurança

alter table public.eventos enable row level security;
alter table public.tipos_bilhete enable row level security;
alter table public.definicoes_pagamento enable row level security;
alter table public.encomendas_bilhetes enable row level security;
alter table public.lotes_papel enable row level security;
alter table public.bilhetes enable row level security;
alter table public.porteiros_evento enable row level security;
alter table public.pagamentos_organizador enable row level security;

create policy "contas veem eventos publicados" on public.eventos
  for select to authenticated
  using (estado <> 'rascunho' or privado.eh_admin());
create policy "admins criam eventos" on public.eventos
  for insert to authenticated with check (privado.eh_admin());
create policy "admins alteram eventos" on public.eventos
  for update to authenticated
  using (privado.eh_admin()) with check (privado.eh_admin());

create policy "contas veem bilhetes de eventos visíveis" on public.tipos_bilhete
  for select to authenticated
  using (exists (
    select 1 from public.eventos ev
    where ev.id = evento_id and (ev.estado <> 'rascunho' or privado.eh_admin())));
create policy "admins gerem tipos de bilhete" on public.tipos_bilhete
  for all to authenticated
  using (privado.eh_admin()) with check (privado.eh_admin());

create policy "contas veem os números de pagamento" on public.definicoes_pagamento
  for select to authenticated using (true);
create policy "admins mudam os números de pagamento" on public.definicoes_pagamento
  for update to authenticated
  using (privado.eh_admin()) with check (privado.eh_admin());

create policy "comprador vê as suas encomendas" on public.encomendas_bilhetes
  for select to authenticated
  using (comprador_id = auth.uid() or privado.eh_admin());

create policy "comprador vê os seus bilhetes" on public.bilhetes
  for select to authenticated
  using (privado.eh_admin() or exists (
    select 1 from public.encomendas_bilhetes e
    where e.id = encomenda_id and e.comprador_id = auth.uid()));

create policy "admins veem lotes" on public.lotes_papel
  for select to authenticated using (privado.eh_admin());
create policy "porteiro vê a sua nomeação" on public.porteiros_evento
  for select to authenticated
  using (utilizador_id = auth.uid() or privado.eh_admin());
create policy "admins veem pagamentos ao organizador" on public.pagamentos_organizador
  for select to authenticated using (privado.eh_admin());

grant select on public.eventos, public.tipos_bilhete to authenticated;
grant insert, update on public.eventos to authenticated;
grant insert, update, delete on public.tipos_bilhete to authenticated;
grant select on public.definicoes_pagamento to authenticated;
grant update (mpesa_numero, mpesa_titular, emola_numero, emola_titular)
  on public.definicoes_pagamento to authenticated;
grant select on public.encomendas_bilhetes, public.bilhetes, public.lotes_papel,
  public.porteiros_evento, public.pagamentos_organizador to authenticated;

revoke execute on function
  public.comprar_bilhetes(uuid, integer, text),
  public.indicar_pagamento(uuid, text, text),
  public.cancelar_encomenda(uuid),
  public.encomendas_por_confirmar(),
  public.decidir_pagamento(uuid, boolean, text),
  public.gerar_lote_papel(uuid, integer),
  public.registar_pagamento_organizador(uuid, numeric, text),
  public.relatorio_evento(uuid),
  public.nomear_porteiro(uuid, text),
  public.retirar_porteiro(uuid, uuid),
  public.listar_porteiros(uuid),
  public.eventos_para_validar(),
  public.validar_bilhete(uuid, text),
  public.bilhetes_para_portaria(uuid),
  public.registar_entradas_offline(uuid, jsonb)
  from public, anon;
grant execute on function
  public.comprar_bilhetes(uuid, integer, text),
  public.indicar_pagamento(uuid, text, text),
  public.cancelar_encomenda(uuid),
  public.encomendas_por_confirmar(),
  public.decidir_pagamento(uuid, boolean, text),
  public.gerar_lote_papel(uuid, integer),
  public.registar_pagamento_organizador(uuid, numeric, text),
  public.relatorio_evento(uuid),
  public.nomear_porteiro(uuid, text),
  public.retirar_porteiro(uuid, uuid),
  public.listar_porteiros(uuid),
  public.eventos_para_validar(),
  public.validar_bilhete(uuid, text),
  public.bilhetes_para_portaria(uuid),
  public.registar_entradas_offline(uuid, jsonb)
  to authenticated;

-- Cartazes: públicos para ver, só admins enviam.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('cartazes', 'cartazes', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "admins enviam cartazes" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'cartazes' and privado.eh_admin());
create policy "admins substituem cartazes" on storage.objects
  for update to authenticated
  using (bucket_id = 'cartazes' and privado.eh_admin());
create policy "admins apagam cartazes" on storage.objects
  for delete to authenticated
  using (bucket_id = 'cartazes' and privado.eh_admin());
create policy "todos veem cartazes" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'cartazes');

-- O serviço Eventos passa a abrir em Vilankulos (o painel pode escondê-lo).
update public.servicos_cidade
   set disponivel = true
 where cidade = 'vilankulos' and servico = 'eventos';
