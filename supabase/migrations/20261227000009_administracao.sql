-- Administração da All with us.
--
-- Quem é administrador decide-se só aqui, no servidor: a app nunca escreve em
-- `administradores`. O primeiro master marca-se uma vez à mão (ver
-- `supabase/definir_admin_master.sql`); a partir daí, só um master nomeia ou
-- retira outros administradores, pelas funções abaixo.
--
-- Todas as tabelas de conteúdo futuras (eventos, farmácias, lojas…) usam
-- `privado.eh_admin()` nas regras: toda a gente lê, só admins escrevem.

-- administradores -------------------------------------------------------------

create table public.administradores (
  utilizador_id uuid primary key references auth.users (id) on delete cascade,
  master boolean not null default false,
  nomeado_por uuid references auth.users (id) on delete set null,
  criado_em timestamptz not null default now()
);

-- Só pode existir um master: os outros administradores são nomeados por ele.
create unique index administradores_um_so_master
  on public.administradores (master) where master;

alter table public.administradores enable row level security;

create function privado.eh_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.administradores where utilizador_id = auth.uid()
  );
$$;

create function privado.eh_master()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.administradores
    where utilizador_id = auth.uid() and master
  );
$$;

grant execute on function privado.eh_admin() to authenticated;
grant execute on function privado.eh_master() to authenticated;

grant select on public.administradores to authenticated;

create policy "ver a própria linha ou todas se admin" on public.administradores
  for select to authenticated
  using (utilizador_id = auth.uid() or privado.eh_admin());

-- 'master', 'admin' ou null. A app usa isto só para mostrar o painel; cada
-- ação do painel volta a ser verificada no servidor.
create function public.meu_papel_administracao()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case when master then 'master' else 'admin' end
  from public.administradores
  where utilizador_id = auth.uid();
$$;

grant execute on function public.meu_papel_administracao() to authenticated;

create function public.nomear_administrador(email_alvo text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  alvo uuid;
begin
  if not privado.eh_master() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  select id into alvo from auth.users
  where lower(email) = lower(trim(email_alvo));
  if alvo is null then
    raise exception using errcode = 'P0001', message = 'conta_inexistente';
  end if;
  insert into public.administradores (utilizador_id, nomeado_por)
  values (alvo, auth.uid())
  on conflict (utilizador_id) do nothing;
  return alvo;
end;
$$;

create function public.retirar_administrador(alvo uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not privado.eh_master() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  -- Um master não se retira a si próprio: o sistema nunca fica sem master.
  if alvo = auth.uid() then
    raise exception using errcode = 'P0001', message = 'nao_pode_retirar_se';
  end if;
  delete from public.administradores where utilizador_id = alvo and not master;
end;
$$;

-- Lista para o painel, com nome e email (que a app não vê de outra forma).
create function public.listar_administradores()
returns table (utilizador_id uuid, nome text, email text, master boolean)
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
    select a.utilizador_id, p.nome, u.email::text, a.master
    from public.administradores a
    join auth.users u on u.id = a.utilizador_id
    left join public.perfis p on p.id = a.utilizador_id
    order by a.master desc, a.criado_em;
end;
$$;

grant execute on function public.nomear_administrador(text) to authenticated;
grant execute on function public.retirar_administrador(uuid) to authenticated;
grant execute on function public.listar_administradores() to authenticated;

-- serviços por cidade ---------------------------------------------------------

create table public.servicos_cidade (
  cidade text not null check (cidade in ('vilankulos', 'maputo')),
  servico text not null check (servico in (
    'taxi', 'comida', 'farmacias', 'profissionais', 'riqueza_nossa_terra',
    'eventos', 'xitique'
  )),
  -- `false` = não aparece nessa cidade.
  visivel boolean not null default true,
  -- `false` = aparece como "Em breve".
  disponivel boolean not null default false,
  ordem smallint not null default 0,
  atualizado_em timestamptz not null default now(),
  primary key (cidade, servico)
);

create trigger servicos_cidade_atualizado_em before update on public.servicos_cidade
  for each row execute function privado.definir_atualizado_em();

alter table public.servicos_cidade enable row level security;

grant select on public.servicos_cidade to anon, authenticated;
grant update (visivel, disponivel, ordem) on public.servicos_cidade to authenticated;

create policy "toda a gente vê os serviços" on public.servicos_cidade
  for select to anon, authenticated
  using (true);

create policy "só admins mudam os serviços" on public.servicos_cidade
  for update to authenticated
  using (privado.eh_admin())
  with check (privado.eh_admin());

insert into public.servicos_cidade (cidade, servico, visivel, disponivel, ordem) values
  ('vilankulos', 'taxi', true, true, 1),
  ('vilankulos', 'comida', true, false, 2),
  ('vilankulos', 'farmacias', true, false, 3),
  ('vilankulos', 'profissionais', true, false, 4),
  ('vilankulos', 'riqueza_nossa_terra', true, false, 5),
  ('vilankulos', 'eventos', true, false, 6),
  ('vilankulos', 'xitique', true, false, 7),
  ('maputo', 'taxi', false, false, 1),
  ('maputo', 'comida', false, false, 2),
  ('maputo', 'farmacias', false, false, 3),
  ('maputo', 'profissionais', false, false, 4),
  ('maputo', 'riqueza_nossa_terra', false, false, 5),
  ('maputo', 'eventos', false, false, 6),
  ('maputo', 'xitique', true, false, 7);

-- motoristas: aprovação no painel ----------------------------------------------

create policy "admins veem todos os cadastros" on public.motoqueiros
  for select to authenticated
  using (privado.eh_admin());

create policy "admins veem todos os documentos" on public.documentos
  for select to authenticated
  using (privado.eh_admin());

create policy "admins veem todos os perfis" on public.perfis
  for select to authenticated
  using (privado.eh_admin());

create policy "admins veem as fotos dos cadastros" on storage.objects
  for select to authenticated
  using (bucket_id = 'documentos' and privado.eh_admin());

-- Cadastros à espera de decisão, com os caminhos das fotos (a app pede URLs
-- assinados ao Storage, que só um admin consegue pela regra acima).
create function public.cadastros_pendentes()
returns table (
  id uuid,
  nome_completo text,
  email text,
  telefone text,
  tipo_veiculo text,
  matricula text,
  marca text,
  modelo text,
  cor text,
  submetido_em timestamptz,
  documentos jsonb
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
    select m.id, m.nome_completo, m.email, p.telefone, m.tipo_veiculo::text,
           m.matricula, m.marca, m.modelo, m.cor, m.submetido_em,
           coalesce(
             (select jsonb_object_agg(d.tipo::text, d.caminho_storage)
              from public.documentos d where d.motoqueiro_id = m.id),
             '{}'::jsonb
           )
    from public.motoqueiros m
    left join public.perfis p on p.id = m.id
    where m.estado_verificacao = 'pendente'
    order by m.submetido_em nulls last;
end;
$$;

grant execute on function public.cadastros_pendentes() to authenticated;

create function public.decidir_cadastro(
  motorista uuid,
  aprovar boolean,
  motivo text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  if not aprovar and coalesce(trim(motivo), '') = '' then
    raise exception using errcode = 'P0001', message = 'motivo_em_falta';
  end if;
  update public.motoqueiros
  set estado_verificacao = case when aprovar then 'aprovado' else 'rejeitado' end
        ::public.estado_verificacao,
      motivo_rejeicao = case when aprovar then null else trim(motivo) end,
      verificado_em = now()
  where id = motorista and estado_verificacao = 'pendente';
  if not found then
    raise exception using errcode = 'P0001', message = 'transicao_invalida';
  end if;
end;
$$;

grant execute on function public.decidir_cadastro(uuid, boolean, text) to authenticated;
