-- NÃO é uma migração. Apaga TUDO o que está nos esquemas public e privado
-- (tabelas, dados, tipos, funções), para depois aplicar as migrações 1 a 5
-- num projeto limpo. Não toca nos utilizadores do Auth nem na extensão
-- PostGIS. Depois de correr, este ficheiro pode ser apagado.

-- Gatilho que a migração 2 põe em auth.users (sai também com o cascade
-- abaixo, mas fica explícito).
drop trigger if exists ao_criar_utilizador on auth.users;

-- Políticas que a migração 3 cria no Storage.
drop policy if exists "motoqueiro lê os próprios documentos" on storage.objects;
drop policy if exists "motoqueiro envia os próprios documentos" on storage.objects;
drop policy if exists "motoqueiro substitui os próprios documentos" on storage.objects;
drop policy if exists "motoqueiro apaga os próprios documentos" on storage.objects;

drop schema if exists privado cascade;
drop schema public cascade;

-- O esquema public de um projeto Supabase novo, com as permissões de origem.
create schema public;
grant usage on schema public to postgres, anon, authenticated, service_role;
grant all on schema public to postgres, service_role;
alter default privileges in schema public
  grant all on tables to postgres, anon, authenticated, service_role;
alter default privileges in schema public
  grant all on functions to postgres, anon, authenticated, service_role;
alter default privileges in schema public
  grant all on sequences to postgres, anon, authenticated, service_role;
