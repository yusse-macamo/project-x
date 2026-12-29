-- Registo fiável: o perfil nasce já com o nome e a cidade que a pessoa
-- escreveu ao criar conta (vêm em `raw_user_meta_data`), mesmo quando só
-- entra dias depois, ao confirmar o email. O gatilho nunca pode falhar: um
-- erro aqui recusaria a criação da conta inteira ("Database error saving
-- new user"), por isso valores estranhos ficam simplesmente vazios.

alter table public.perfis
  add column cidade text check (cidade is null or cidade in ('vilankulos', 'maputo'));

create function privado.nome_do_registo(dados jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when char_length(limpo) between 3 and 80 then limpo
  end
  from (select btrim(regexp_replace(coalesce(dados ->> 'nome', ''), '\s+', ' ', 'g')) as limpo) n;
$$;

create function privado.cidade_do_registo(dados jsonb)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when dados ->> 'cidade' in ('vilankulos', 'maputo') then dados ->> 'cidade'
  end;
$$;

create or replace function privado.criar_perfil()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Quem se regista por email é cliente (papel passageiro); a conta por
  -- telefone (apps antigas) continua a escolher depois.
  insert into public.perfis (id, telefone, nome, cidade, papel)
  values (
    new.id,
    nullif(new.phone, ''),
    privado.nome_do_registo(new.raw_user_meta_data),
    privado.cidade_do_registo(new.raw_user_meta_data),
    case when new.email is not null then 'passageiro' end
  )
  on conflict (id) do nothing;
  return new;
exception when others then
  -- Último recurso: a conta nasce na mesma, com um perfil vazio.
  insert into public.perfis (id) values (new.id) on conflict (id) do nothing;
  return new;
end;
$$;

-- Contas criadas antes desta migração: o nome e a cidade que ficaram só
-- nos dados do registo passam para o perfil.
update public.perfis p
   set nome = coalesce(p.nome, privado.nome_do_registo(u.raw_user_meta_data)),
       cidade = coalesce(p.cidade, privado.cidade_do_registo(u.raw_user_meta_data)),
       papel = coalesce(p.papel, case when u.email is not null then 'passageiro' end)
  from auth.users u
 where u.id = p.id
   and (p.nome is null or p.cidade is null or p.papel is null);

-- Perfis em falta (contas criadas quando o gatilho falhou).
insert into public.perfis (id, nome, cidade, papel)
select u.id,
       privado.nome_do_registo(u.raw_user_meta_data),
       privado.cidade_do_registo(u.raw_user_meta_data),
       case when u.email is not null then 'passageiro' end
  from auth.users u
 where not exists (select 1 from public.perfis p where p.id = u.id);

revoke execute on function
  privado.nome_do_registo(jsonb),
  privado.cidade_do_registo(jsonb)
  from public, anon, authenticated;

grant update (cidade) on public.perfis to authenticated;
