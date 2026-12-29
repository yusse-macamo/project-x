-- Lotes de preço: o evento tem 1.º, 2.º… lote, cada tipo de bilhete tem um
-- preço em cada lote, e um admin passa o evento inteiro de lote à mão.
-- `tipos_bilhete.preco_mt` continua a ser o preço que se cobra: os gatilhos
-- mantêm-no igual ao preço do lote à venda, por isso a compra, o desconto de
-- grupo e a comissão não mudam. Aplicar depois da 000011.

-- ---------------------------------------------------------------- colunas

alter table public.eventos
  add column numero_lotes smallint not null default 1
    check (numero_lotes between 1 and 5),
  add column lote_atual smallint not null default 1
    check (lote_atual >= 1),
  add constraint eventos_lote_atual_existe check (lote_atual <= numero_lotes);

-- O preço em cada lote, do 1.º ao último. `null` = um só preço (preco_mt).
alter table public.tipos_bilhete
  add column precos_lotes numeric(10, 2)[]
    check (precos_lotes is null or (
      cardinality(precos_lotes) between 1 and 5
      and array_position(precos_lotes, null) is null
      and 0 <= all (precos_lotes)));

-- Em que lote se fez cada compra, e a que preço se gerou cada lote de papel
-- (para a comissão do papel não mudar quando o lote muda).
alter table public.encomendas_bilhetes
  add column lote smallint not null default 1;
alter table public.lotes_papel
  add column preco_mt numeric(10, 2);

update public.lotes_papel lp
   set preco_mt = t.preco_mt
  from public.tipos_bilhete t
 where t.id = lp.tipo_bilhete_id and lp.preco_mt is null;

-- ---------------------------------------------------------------- gatilhos

-- Um tipo gravado fica logo com o preço do lote à venda.
create function privado.tipo_preco_do_lote()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  lote smallint;
begin
  if new.precos_lotes is null or cardinality(new.precos_lotes) = 0 then
    return new;
  end if;
  select ev.lote_atual into lote from public.eventos ev where ev.id = new.evento_id;
  new.preco_mt := new.precos_lotes[least(coalesce(lote, 1), cardinality(new.precos_lotes))];
  return new;
end;
$$;

create trigger tipos_bilhete_preco_do_lote
  before insert or update on public.tipos_bilhete
  for each row execute function privado.tipo_preco_do_lote();

-- Mudar de lote muda o preço de todos os tipos do evento (o gatilho de
-- tipos_bilhete escolhe o preço do lote novo).
create function privado.evento_mudou_lote()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  update public.tipos_bilhete t
     set precos_lotes = t.precos_lotes
   where t.evento_id = new.id and t.precos_lotes is not null;
  return null;
end;
$$;

create trigger eventos_mudou_lote
  after update of lote_atual on public.eventos
  for each row
  when (old.lote_atual is distinct from new.lote_atual)
  execute function privado.evento_mudou_lote();

-- Cada compra guarda o lote em que foi feita.
create function privado.encomenda_lote()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  select ev.lote_atual into new.lote from public.eventos ev where ev.id = new.evento_id;
  new.lote := coalesce(new.lote, 1);
  return new;
end;
$$;

create trigger encomendas_bilhetes_lote
  before insert on public.encomendas_bilhetes
  for each row execute function privado.encomenda_lote();

create function privado.lote_papel_preco()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  select t.preco_mt into new.preco_mt
    from public.tipos_bilhete t where t.id = new.tipo_bilhete_id;
  return new;
end;
$$;

create trigger lotes_papel_preco
  before insert on public.lotes_papel
  for each row execute function privado.lote_papel_preco();

-- ---------------------------------------------------------------- funções

-- Só um admin muda de lote; o lote tem de existir.
create function public.mudar_lote(evento uuid, lote smallint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  ev public.eventos;
begin
  if not privado.eh_admin() then
    raise exception using errcode = 'P0001', message = 'sem_permissao';
  end if;
  select * into ev from public.eventos e where e.id = evento for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'evento_inexistente';
  end if;
  if lote < 1 or lote > ev.numero_lotes then
    raise exception using errcode = 'P0001', message = 'lote_inexistente';
  end if;
  update public.eventos e set lote_atual = lote where e.id = evento;
end;
$$;

-- A comissão do papel passa a usar o preço com que cada lote foi gerado.
create or replace function public.relatorio_evento(evento uuid)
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
      coalesce((select sum(round(coalesce(lp.preco_mt, t.preco_mt) * percentual / 100, 2))
         from public.bilhetes b
         join public.lotes_papel lp on lp.id = b.lote_id
        where b.tipo_bilhete_id = t.id and b.estado = 'usado'), 0),
      (select count(*)::integer from public.bilhetes b
        where b.tipo_bilhete_id = t.id and b.estado = 'usado')
    from public.tipos_bilhete t
    where t.evento_id = evento
    order by t.ordem, t.nome;
end;
$$;

-- Vendas pagas na app, por tipo e lote.
create function public.vendas_por_lote(evento uuid)
returns table (tipo_nome text, lote smallint, vendidos integer, recebido numeric)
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
    select t.nome, e.lote, sum(e.quantidade)::integer, sum(e.total)
      from public.encomendas_bilhetes e
      join public.tipos_bilhete t on t.id = e.tipo_bilhete_id
     where e.evento_id = evento and e.estado = 'paga'
     group by t.id, t.nome, t.ordem, e.lote
     order by t.ordem, t.nome, e.lote;
end;
$$;

-- ---------------------------------------------------------------- permissões

revoke execute on function
  privado.tipo_preco_do_lote(),
  privado.evento_mudou_lote(),
  privado.encomenda_lote(),
  privado.lote_papel_preco()
  from public, anon, authenticated;

revoke execute on function
  public.mudar_lote(uuid, smallint),
  public.vendas_por_lote(uuid)
  from public, anon;
grant execute on function
  public.mudar_lote(uuid, smallint),
  public.vendas_por_lote(uuid)
  to authenticated;
