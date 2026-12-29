-- SMS do login enviadas por um telemóvel Android com o SIM da ROTA (app
-- "ROTA Gateway"), em vez do Twilio.
--
-- O Supabase Auth continua a gerar e a validar o código. O hook "Send SMS"
-- (Authentication → Hooks, tipo Postgres) chama public.gancho_enviar_sms,
-- que só põe a mensagem na fila. O gateway entra com uma conta própria
-- (email e palavra-passe), registada em privado.gateways_sms, e usa as duas
-- RPCs gateway_* para tirar mensagens da fila e dizer como correu.
--
-- O texto da mensagem tem o código: só o gateway o lê, e é apagado assim que
-- a SMS sai, falha de vez ou expira.

create type privado.estado_sms as enum (
  'pendente', 'a_enviar', 'enviada', 'falhada', 'expirada'
);

create table privado.sms_pendentes (
  id bigint generated always as identity primary key,
  telefone text not null,
  mensagem text,
  estado privado.estado_sms not null default 'pendente',
  tentativas smallint not null default 0,
  erro text,
  criada_em timestamptz not null default now(),
  reservada_em timestamptz,
  enviada_em timestamptz
);

create index sms_pendentes_por_enviar
  on privado.sms_pendentes (criada_em)
  where estado in ('pendente', 'a_enviar');

create table privado.gateways_sms (
  utilizador_id uuid primary key references auth.users (id) on delete cascade,
  nome text not null,
  visto_em timestamptz,
  criado_em timestamptz not null default now()
);

-- Hook do Supabase Auth --------------------------------------------------------

create function public.gancho_enviar_sms(event jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  telefone text := event -> 'user' ->> 'phone';
  codigo text := event -> 'sms' ->> 'otp';
begin
  if coalesce(telefone, '') = '' or coalesce(codigo, '') = '' then
    return jsonb_build_object('error', jsonb_build_object(
      'http_code', 400,
      'message', 'Pedido de SMS sem telefone ou sem código.'
    ));
  end if;

  insert into privado.sms_pendentes (telefone, mensagem)
  values (
    '+' || ltrim(telefone, '+'),
    format('ROTA: o teu código é %s. Não o partilhes com ninguém.', codigo)
  );

  return '{}'::jsonb;
end;
$$;

revoke all on function public.gancho_enviar_sms(jsonb) from public, anon, authenticated;
grant execute on function public.gancho_enviar_sms(jsonb) to supabase_auth_admin;

-- RPCs do gateway -------------------------------------------------------------

create function privado.e_gateway()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from privado.gateways_sms g where g.utilizador_id = auth.uid()
  );
$$;

-- Devolve até `limite` mensagens e marca-as como "a enviar". Também faz a
-- manutenção da fila: um código com mais de 5 minutos já não serve a
-- ninguém, e uma reserva sem resposta há mais de 2 minutos (o gateway
-- fechou a meio) volta a ficar pendente.
create function public.gateway_reservar_sms(limite integer default 5)
returns table (id bigint, telefone text, mensagem text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not privado.e_gateway() then
    raise exception 'sem_permissao';
  end if;

  update privado.gateways_sms
  set visto_em = now()
  where utilizador_id = auth.uid();

  update privado.sms_pendentes s
  set estado = 'expirada', mensagem = null
  where s.estado in ('pendente', 'a_enviar')
    and s.criada_em < now() - interval '5 minutes';

  update privado.sms_pendentes s
  set estado = 'pendente'
  where s.estado = 'a_enviar'
    and s.reservada_em < now() - interval '2 minutes';

  delete from privado.sms_pendentes s
  where s.criada_em < now() - interval '30 days';

  return query
  with escolhidas as (
    select s.id
    from privado.sms_pendentes s
    where s.estado = 'pendente'
    order by s.criada_em
    limit greatest(1, least(limite, 20))
    for update skip locked
  )
  update privado.sms_pendentes s
  set estado = 'a_enviar', reservada_em = now(), tentativas = s.tentativas + 1
  from escolhidas e
  where s.id = e.id
  returning s.id, s.telefone, s.mensagem;
end;
$$;

-- Depois de 3 tentativas falhadas a mensagem desiste; antes disso volta à
-- fila para a próxima reserva.
create function public.gateway_confirmar_sms(
  sms_id bigint,
  sucesso boolean,
  erro text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not privado.e_gateway() then
    raise exception 'sem_permissao';
  end if;

  update privado.sms_pendentes s
  set
    estado = case
      when sucesso then 'enviada'::privado.estado_sms
      when s.tentativas >= 3 then 'falhada'::privado.estado_sms
      else 'pendente'::privado.estado_sms
    end,
    enviada_em = case when sucesso then now() else null end,
    mensagem = case when sucesso or s.tentativas >= 3 then null else s.mensagem end,
    erro = case when sucesso then null else left(gateway_confirmar_sms.erro, 500) end
  where s.id = sms_id
    and s.estado = 'a_enviar';
end;
$$;

revoke all on function privado.e_gateway() from public, anon, authenticated;
revoke all on function public.gateway_reservar_sms(integer) from public, anon;
revoke all on function public.gateway_confirmar_sms(bigint, boolean, text) from public, anon;
grant execute on function public.gateway_reservar_sms(integer) to authenticated;
grant execute on function public.gateway_confirmar_sms(bigint, boolean, text) to authenticated;

revoke all on privado.sms_pendentes from public, anon, authenticated;
revoke all on privado.gateways_sms from public, anon, authenticated;
