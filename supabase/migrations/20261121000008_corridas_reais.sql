-- Corridas reais na app (fase D) e endurecimento antes do lançamento (fase E).
--
--  1. Pagamento escolhido no pedido (dinheiro / M-Pesa / e-Mola, nota).
--  2. Código de subida fora de public.corridas: o motoqueiro tem select em
--     todas as colunas da sua corrida e não pode ver o código. Só 5 tentativas.
--  3. RPCs para acompanhar a corrida (estado + posição do motoqueiro), ver o
--     motoqueiro e o passageiro, histórico e SOS.
--  4. Privacidade: passageiro e motoqueiro só veem o perfil (telefone) um do
--     outro enquanto a corrida está ativa.
--  5. Limites contra abuso: pedidos de corrida por hora e SMS do código por
--     número e por hora; o código não fica à espera se o gateway estiver em
--     baixo.
--  6. A SMS do código passa a dizer "Vila Rota".
--
-- Erros de negócio continuam a vir como mensagem-chave estável (a app
-- traduz). Os do hook das SMS vêm já em português, com o prefixo
-- "[vila_rota] ", porque o Supabase Auth devolve-os tal como estão.

-- 1. Pagamento ----------------------------------------------------------------

create type public.forma_pagamento as enum ('dinheiro', 'mpesa', 'emola');

alter table public.corridas
  add column forma_pagamento public.forma_pagamento not null default 'dinheiro',
  add column nota_pagamento integer
    check (nota_pagamento is null or nota_pagamento between 1 and 10000);

-- 2. Código de subida ---------------------------------------------------------

create table privado.codigos_subida (
  corrida_id uuid primary key references public.corridas (id) on delete cascade,
  codigo text not null check (codigo ~ '^[0-9]{4}$'),
  tentativas smallint not null default 0
);

revoke all on privado.codigos_subida from public, anon, authenticated;

-- 3a. Passageiro: pedir --------------------------------------------------------

drop function public.pedir_corrida(
  double precision, double precision, text, double precision, double precision, text,
  public.tipo_veiculo
);

create function public.pedir_corrida(
  origem_latitude double precision,
  origem_longitude double precision,
  origem_nome text,
  destino_latitude double precision,
  destino_longitude double precision,
  destino_nome text,
  tipo_veiculo public.tipo_veiculo,
  forma_pagamento public.forma_pagamento default 'dinheiro',
  nota_pagamento integer default null
)
returns public.corridas
language plpgsql
security definer
set search_path = ''
as $$
declare
  origem extensions.geography;
  destino extensions.geography;
  distancia numeric;
  preco numeric;
  resultado public.corridas;
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'sessao_invalida';
  end if;
  if origem_latitude not between -90 and 90 or destino_latitude not between -90 and 90
     or origem_longitude not between -180 and 180 or destino_longitude not between -180 and 180 then
    raise exception using errcode = 'P0001', message = 'coordenadas_invalidas';
  end if;

  origem := privado.ponto(origem_latitude, origem_longitude);
  destino := privado.ponto(destino_latitude, destino_longitude);
  distancia := round((extensions.st_distance(origem, destino) / 1000)::numeric, 2);
  if distancia > 150 then
    raise exception using errcode = 'P0001', message = 'destino_demasiado_longe';
  end if;

  -- Um pedido que ninguém aceitou em 10 minutos já não serve: não deixa que
  -- bloqueie o próximo.
  update public.corridas c
  set estado = 'cancelada', cancelada_em = now(), motivo_cancelamento = 'sem_motorista'
  where c.passageiro_id = auth.uid()
    and c.estado = 'pedida'
    and c.pedida_em < now() - interval '10 minutes';

  if exists (
    select 1 from public.corridas c
    where c.passageiro_id = auth.uid() and c.estado in ('pedida', 'aceite', 'em_curso')
  ) then
    raise exception using errcode = 'P0001', message = 'corrida_ativa_existente';
  end if;
  if (select count(*) from public.corridas c
      where c.passageiro_id = auth.uid() and c.pedida_em > now() - interval '1 hour') >= 10 then
    raise exception using errcode = 'P0001', message = 'demasiados_pedidos';
  end if;

  preco := privado.calcular_preco(pedir_corrida.tipo_veiculo, distancia);
  if preco is null then
    raise exception using errcode = 'P0001', message = 'veiculo_indisponivel';
  end if;
  if pedir_corrida.forma_pagamento = 'dinheiro'
     and pedir_corrida.nota_pagamento is not null
     and pedir_corrida.nota_pagamento < preco then
    raise exception using errcode = 'P0001', message = 'nota_insuficiente';
  end if;

  insert into public.corridas (
    passageiro_id, tipo_veiculo, origem, origem_nome, destino, destino_nome,
    distancia_km, preco_estimado, forma_pagamento, nota_pagamento
  ) values (
    auth.uid(), pedir_corrida.tipo_veiculo, origem, left(pedir_corrida.origem_nome, 120),
    destino, left(pedir_corrida.destino_nome, 120), distancia, preco,
    pedir_corrida.forma_pagamento,
    case when pedir_corrida.forma_pagamento = 'dinheiro' then pedir_corrida.nota_pagamento end
  )
  returning * into resultado;

  insert into privado.codigos_subida (corrida_id, codigo)
  values (resultado.id, lpad((floor(random() * 10000))::int::text, 4, '0'));

  return resultado;
end;
$$;

create function public.codigo_subida(corrida_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select s.codigo
  from privado.codigos_subida s
  join public.corridas c on c.id = s.corrida_id
  where s.corrida_id = codigo_subida.corrida_id
    and c.passageiro_id = auth.uid()
    and c.estado in ('pedida', 'aceite', 'em_curso');
$$;

-- 3b. Ver o outro lado ---------------------------------------------------------

create function privado.avaliacao_media(utilizador uuid)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select round(avg(a.nota)::numeric, 1)
  from public.avaliacoes a
  where a.avaliado_id = utilizador;
$$;

drop function public.motoqueiro_da_corrida(uuid);

create function public.motoqueiro_da_corrida(corrida_id uuid)
returns table (
  nome text,
  url_foto text,
  telefone text,
  matricula text,
  marca text,
  modelo text,
  cor text,
  tipo_veiculo public.tipo_veiculo,
  avaliacao numeric,
  viagens bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    m.nome_completo,
    p.url_foto,
    case when c.estado in ('aceite', 'em_curso') then p.telefone end,
    m.matricula,
    m.marca,
    m.modelo,
    m.cor,
    m.tipo_veiculo,
    privado.avaliacao_media(m.id),
    (select count(*) from public.corridas t
     where t.motoqueiro_id = m.id and t.estado = 'terminada')
  from public.corridas c
  join public.motoqueiros m on m.id = c.motoqueiro_id
  join public.perfis p on p.id = m.id
  where c.id = motoqueiro_da_corrida.corrida_id
    and c.passageiro_id = auth.uid();
$$;

create function public.passageiro_da_corrida(corrida_id uuid)
returns table (nome text, telefone text, avaliacao numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select split_part(coalesce(p.nome, 'Passageiro'), ' ', 1), p.telefone,
         privado.avaliacao_media(p.id)
  from public.corridas c
  join public.perfis p on p.id = c.passageiro_id
  where c.id = passageiro_da_corrida.corrida_id
    and c.motoqueiro_id = auth.uid()
    and c.estado in ('aceite', 'em_curso');
$$;

-- 3c. Acompanhar ---------------------------------------------------------------

-- Uma chamada dá o estado e a posição do motoqueiro: a app consulta-a de
-- poucos em poucos segundos, sem depender do Realtime.
create function public.estado_corrida(corrida_id uuid)
returns table (
  estado public.estado_corrida,
  motoqueiro_latitude double precision,
  motoqueiro_longitude double precision,
  posicao_atualizada_em timestamptz,
  iniciada_em timestamptz,
  terminada_em timestamptz,
  preco numeric,
  cancelada_por_mim boolean,
  motivo_cancelamento text
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    c.estado,
    case when c.estado in ('aceite', 'em_curso')
      then extensions.st_y(p.posicao::extensions.geometry) end,
    case when c.estado in ('aceite', 'em_curso')
      then extensions.st_x(p.posicao::extensions.geometry) end,
    case when c.estado in ('aceite', 'em_curso') then p.atualizada_em end,
    c.iniciada_em,
    c.terminada_em,
    coalesce(c.preco_final, c.preco_estimado),
    c.cancelada_por = auth.uid(),
    c.motivo_cancelamento
  from public.corridas c
  left join public.posicoes_motoqueiro p on p.motoqueiro_id = c.motoqueiro_id
  where c.id = estado_corrida.corrida_id
    and auth.uid() in (c.passageiro_id, c.motoqueiro_id);
$$;

create function public.minhas_viagens(limite integer default 30)
returns table (
  id uuid,
  estado public.estado_corrida,
  tipo_veiculo public.tipo_veiculo,
  origem_nome text,
  destino_nome text,
  distancia_km numeric,
  preco numeric,
  pedida_em timestamptz,
  terminada_em timestamptz,
  motoqueiro_nome text
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.estado, c.tipo_veiculo, c.origem_nome, c.destino_nome, c.distancia_km,
         coalesce(c.preco_final, c.preco_estimado), c.pedida_em, c.terminada_em,
         split_part(m.nome_completo, ' ', 1)
  from public.corridas c
  left join public.motoqueiros m on m.id = c.motoqueiro_id
  where c.passageiro_id = auth.uid()
    and c.estado = 'terminada'
  order by c.pedida_em desc
  limit greatest(1, least(limite, 100));
$$;

-- A corrida que ainda está a decorrer para quem chama, como passageiro ou
-- como motoqueiro: a app retoma-a se tiver sido fechada a meio. Os dados do
-- passageiro só vão para o motoqueiro.
create function public.corrida_ativa()
returns table (
  id uuid,
  papel text,
  estado public.estado_corrida,
  tipo_veiculo public.tipo_veiculo,
  origem_latitude double precision,
  origem_longitude double precision,
  origem_nome text,
  destino_latitude double precision,
  destino_longitude double precision,
  destino_nome text,
  distancia_km numeric,
  preco numeric,
  forma_pagamento public.forma_pagamento,
  nota_pagamento integer,
  passageiro_nome text,
  passageiro_telefone text
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    c.id,
    case when c.passageiro_id = auth.uid() then 'passageiro' else 'motoqueiro' end,
    c.estado,
    c.tipo_veiculo,
    extensions.st_y(c.origem::extensions.geometry),
    extensions.st_x(c.origem::extensions.geometry),
    c.origem_nome,
    extensions.st_y(c.destino::extensions.geometry),
    extensions.st_x(c.destino::extensions.geometry),
    c.destino_nome,
    c.distancia_km,
    coalesce(c.preco_final, c.preco_estimado),
    c.forma_pagamento,
    c.nota_pagamento,
    case when c.motoqueiro_id = auth.uid()
      then split_part(coalesce(p.nome, 'Passageiro'), ' ', 1) end,
    case when c.motoqueiro_id = auth.uid() then p.telefone end
  from public.corridas c
  join public.perfis p on p.id = c.passageiro_id
  where (c.passageiro_id = auth.uid() and c.estado in ('pedida', 'aceite', 'em_curso'))
     or (c.motoqueiro_id = auth.uid() and c.estado in ('aceite', 'em_curso'))
  order by c.pedida_em desc
  limit 2;
$$;

-- 3d. Motoqueiro ---------------------------------------------------------------

drop function public.corridas_disponiveis(double precision);

-- Só pedidos com menos de 10 minutos, e só para quem mandou a posição há
-- menos de 2 minutos (quem fechou a app sem ficar offline deixa de receber).
create function public.corridas_disponiveis(raio_km double precision default 5)
returns table (
  id uuid,
  tipo_veiculo public.tipo_veiculo,
  origem_latitude double precision,
  origem_longitude double precision,
  origem_nome text,
  destino_latitude double precision,
  destino_longitude double precision,
  destino_nome text,
  distancia_km numeric,
  preco_estimado numeric,
  distancia_ate_origem_km numeric,
  pedida_em timestamptz,
  passageiro_nome text,
  passageiro_avaliacao numeric,
  forma_pagamento public.forma_pagamento,
  nota_pagamento integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    c.id,
    c.tipo_veiculo,
    extensions.st_y(c.origem::extensions.geometry),
    extensions.st_x(c.origem::extensions.geometry),
    c.origem_nome,
    extensions.st_y(c.destino::extensions.geometry),
    extensions.st_x(c.destino::extensions.geometry),
    c.destino_nome,
    c.distancia_km,
    c.preco_estimado,
    round((extensions.st_distance(c.origem, p.posicao) / 1000)::numeric, 2),
    c.pedida_em,
    split_part(coalesce(pp.nome, 'Passageiro'), ' ', 1),
    privado.avaliacao_media(c.passageiro_id),
    c.forma_pagamento,
    c.nota_pagamento
  from public.posicoes_motoqueiro p
  join public.motoqueiros m on m.id = p.motoqueiro_id
  join public.corridas c
    on c.estado = 'pedida'
   and c.tipo_veiculo = m.tipo_veiculo
   and c.pedida_em > now() - interval '10 minutes'
   and extensions.st_dwithin(c.origem, p.posicao, least(raio_km, 20) * 1000)
  join public.perfis pp on pp.id = c.passageiro_id
  where p.motoqueiro_id = auth.uid()
    and p.disponivel
    and p.atualizada_em > now() - interval '2 minutes'
    and m.estado_verificacao = 'aprovado'
    and c.passageiro_id <> auth.uid()
  order by extensions.st_distance(c.origem, p.posicao)
  limit 10;
$$;

-- Ganhos e corridas do dia (hora de Moçambique) para o painel do motoqueiro.
create function public.resumo_motoqueiro_hoje()
returns table (corridas bigint, ganhos numeric)
language sql
stable
security definer
set search_path = ''
as $$
  select count(*), coalesce(sum(coalesce(c.preco_final, c.preco_estimado)), 0)
  from public.corridas c
  where c.motoqueiro_id = auth.uid()
    and c.estado = 'terminada'
    and c.terminada_em >= (date_trunc('day', now() at time zone 'Africa/Maputo')
                           at time zone 'Africa/Maputo');
$$;

drop function public.iniciar_corrida(uuid);

-- Devolve null quando o código está errado (em vez de lançar exceção), para
-- a tentativa ficar contada: uma exceção desfazia o incremento.
create function public.iniciar_corrida(corrida_id uuid, codigo text)
returns public.corridas
language plpgsql
security definer
set search_path = ''
as $$
declare
  guardado privado.codigos_subida;
  resultado public.corridas;
begin
  if not exists (
    select 1 from public.corridas c
    where c.id = iniciar_corrida.corrida_id
      and c.motoqueiro_id = auth.uid()
      and c.estado = 'aceite'
  ) then
    raise exception using errcode = 'P0001', message = 'transicao_invalida';
  end if;

  select * into guardado
  from privado.codigos_subida s
  where s.corrida_id = iniciar_corrida.corrida_id
  for update;

  if found then
    if guardado.tentativas >= 5 then
      raise exception using errcode = 'P0001', message = 'demasiadas_tentativas';
    end if;
    if guardado.codigo <> coalesce(iniciar_corrida.codigo, '') then
      update privado.codigos_subida s
      set tentativas = s.tentativas + 1
      where s.corrida_id = iniciar_corrida.corrida_id;
      return null;
    end if;
  end if;

  update public.corridas c
  set estado = 'em_curso', iniciada_em = now()
  where c.id = iniciar_corrida.corrida_id
    and c.motoqueiro_id = auth.uid()
    and c.estado = 'aceite'
  returning * into resultado;

  return resultado;
end;
$$;

-- 3e. Avaliar com etiquetas -------------------------------------------------------

alter table public.avaliacoes
  add column etiquetas text[] not null default '{}'
    check (cardinality(etiquetas) <= 10);

drop function public.avaliar_corrida(uuid, smallint, text);

create function public.avaliar_corrida(
  corrida_id uuid,
  nota smallint,
  comentario text default null,
  etiquetas text[] default '{}'
)
returns public.avaliacoes
language plpgsql
security definer
set search_path = ''
as $$
declare
  corrida public.corridas;
  resultado public.avaliacoes;
begin
  select * into corrida from public.corridas c where c.id = avaliar_corrida.corrida_id;

  if not found or corrida.estado <> 'terminada'
     or auth.uid() not in (corrida.passageiro_id, corrida.motoqueiro_id) then
    raise exception using errcode = 'P0001', message = 'corrida_indisponivel';
  end if;

  insert into public.avaliacoes (corrida_id, autor_id, avaliado_id, nota, comentario, etiquetas)
  values (
    corrida.id,
    auth.uid(),
    case when auth.uid() = corrida.passageiro_id then corrida.motoqueiro_id else corrida.passageiro_id end,
    avaliar_corrida.nota,
    left(avaliar_corrida.comentario, 500),
    coalesce(avaliar_corrida.etiquetas[1:10], '{}')
  )
  on conflict on constraint avaliacoes_pkey do nothing
  returning * into resultado;

  if not found then
    raise exception using errcode = 'P0001', message = 'avaliacao_ja_feita';
  end if;
  return resultado;
end;
$$;

-- 3f. SOS ---------------------------------------------------------------------

-- Vê-se no painel do Supabase (tabela public.alertas_sos). A app não lê esta
-- tabela: só escreve pela RPC.
create table public.alertas_sos (
  id bigint generated always as identity primary key,
  corrida_id uuid references public.corridas (id) on delete set null,
  autor_id uuid not null references public.perfis (id) on delete cascade,
  posicao extensions.geography(point, 4326),
  criado_em timestamptz not null default now(),
  resolvido boolean not null default false
);

alter table public.alertas_sos enable row level security;
revoke all on public.alertas_sos from anon, authenticated;

create function public.registar_sos(
  corrida_id uuid,
  latitude double precision default null,
  longitude double precision default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'sessao_invalida';
  end if;
  if registar_sos.corrida_id is not null and not exists (
    select 1 from public.corridas c
    where c.id = registar_sos.corrida_id
      and auth.uid() in (c.passageiro_id, c.motoqueiro_id)
  ) then
    raise exception using errcode = 'P0001', message = 'corrida_indisponivel';
  end if;

  insert into public.alertas_sos (corrida_id, autor_id, posicao)
  values (
    registar_sos.corrida_id,
    auth.uid(),
    case when latitude is not null and longitude is not null
      then privado.ponto(latitude, longitude) end
  );
end;
$$;

-- 4. Privacidade ----------------------------------------------------------------

drop policy "passageiro e motoqueiro veem-se numa corrida partilhada" on public.perfis;

create policy "passageiro e motoqueiro veem-se numa corrida ativa" on public.perfis
  for select to authenticated
  using (exists (
    select 1 from public.corridas c
    where c.estado in ('aceite', 'em_curso')
      and ((c.passageiro_id = auth.uid() and c.motoqueiro_id = perfis.id)
        or (c.motoqueiro_id = auth.uid() and c.passageiro_id = perfis.id))
  ));

-- 5 e 6. SMS do código: limites, gateway em baixo e nome novo ----------------------

create or replace function public.gancho_enviar_sms(event jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  destinatario text := '+' || ltrim(coalesce(event -> 'user' ->> 'phone', ''), '+');
  codigo text := event -> 'sms' ->> 'otp';
begin
  if destinatario = '+' or coalesce(codigo, '') = '' then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 400,
      'message', '[vila_rota] Não foi possível enviar o código. Confirma o número.'
    ));
  end if;

  if not exists (
    select 1 from privado.gateways_sms g where g.visto_em > now() - interval '1 minute'
  ) then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 503,
      'message', '[vila_rota] O envio de códigos está em baixo. Tenta daqui a uns minutos.'
    ));
  end if;

  if (select count(*) from privado.sms_pendentes s
      where s.telefone = destinatario
        and s.criada_em > now() - interval '1 hour') >= 5 then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 429,
      'message', '[vila_rota] Pediste demasiados códigos. Espera uma hora e tenta de novo.'
    ));
  end if;

  if (select count(*) from privado.sms_pendentes s
      where s.criada_em > now() - interval '1 hour') >= 300 then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 429,
      'message', '[vila_rota] Há muitos pedidos neste momento. Tenta daqui a uns minutos.'
    ));
  end if;

  insert into privado.sms_pendentes (telefone, mensagem)
  values (
    destinatario,
    format('Vila Rota: o teu código é %s. Não o partilhes com ninguém.', codigo)
  );

  return '{}'::jsonb;
end;
$$;

-- Permissões ------------------------------------------------------------------------

revoke all on function privado.avaliacao_media(uuid) from public, anon, authenticated;
revoke all on function public.gancho_enviar_sms(jsonb) from public, anon, authenticated;
grant execute on function public.gancho_enviar_sms(jsonb) to supabase_auth_admin;

revoke all on function public.pedir_corrida(double precision, double precision, text, double precision, double precision, text, public.tipo_veiculo, public.forma_pagamento, integer) from public, anon;
revoke all on function public.codigo_subida(uuid) from public, anon;
revoke all on function public.motoqueiro_da_corrida(uuid) from public, anon;
revoke all on function public.passageiro_da_corrida(uuid) from public, anon;
revoke all on function public.estado_corrida(uuid) from public, anon;
revoke all on function public.minhas_viagens(integer) from public, anon;
revoke all on function public.corrida_ativa() from public, anon;
revoke all on function public.resumo_motoqueiro_hoje() from public, anon;
revoke all on function public.corridas_disponiveis(double precision) from public, anon;
revoke all on function public.iniciar_corrida(uuid, text) from public, anon;
revoke all on function public.avaliar_corrida(uuid, smallint, text, text[]) from public, anon;
revoke all on function public.registar_sos(uuid, double precision, double precision) from public, anon;

grant execute on function public.pedir_corrida(double precision, double precision, text, double precision, double precision, text, public.tipo_veiculo, public.forma_pagamento, integer) to authenticated;
grant execute on function public.codigo_subida(uuid) to authenticated;
grant execute on function public.motoqueiro_da_corrida(uuid) to authenticated;
grant execute on function public.passageiro_da_corrida(uuid) to authenticated;
grant execute on function public.estado_corrida(uuid) to authenticated;
grant execute on function public.minhas_viagens(integer) to authenticated;
grant execute on function public.corrida_ativa() to authenticated;
grant execute on function public.resumo_motoqueiro_hoje() to authenticated;
grant execute on function public.corridas_disponiveis(double precision) to authenticated;
grant execute on function public.iniciar_corrida(uuid, text) to authenticated;
grant execute on function public.avaliar_corrida(uuid, smallint, text, text[]) to authenticated;
grant execute on function public.registar_sos(uuid, double precision, double precision) to authenticated;
