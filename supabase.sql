-- Cole tudo no Supabase: SQL Editor > New query > Run
-- contas: um nome único por pessoa (só o servidor escreve aqui)
create table if not exists public.profiles (
  id uuid primary key references auth.users on delete cascade,
  name text not null unique check (name ~ '^[a-z0-9_]{3,20}$'));
alter table public.profiles enable row level security;

create or replace function public.novo_usuario() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.email not like '%@login.modcraft.app' then raise exception 'Cadastro só por nome'; end if;
  insert into public.profiles (id, name) values (new.id, split_part(new.email, '@', 1));
  return new;
end $$;
drop trigger if exists novo_usuario on auth.users;
create trigger novo_usuario after insert on auth.users for each row execute function public.novo_usuario();

create or replace function public.nome_existe(n text) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.profiles where name = lower(n)) $$;

create or replace function public.dono() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.profiles where id = auth.uid() and name = '_hunt1_') $$;

create table if not exists public.mods (
  id bigint generated always as identity primary key,
  author_id uuid not null default auth.uid(),
  author_name text,
  section text not null check (section in ('oficial','comunidade','texturas','texturas_com','plugins','plugins_com')),
  path text not null,
  info jsonb not null,
  scan text not null default 'pendente' check (scan in ('pendente','limpo','bloqueado')),
  created_at timestamptz not null default now());

create table if not exists public.posts (
  id bigint generated always as identity primary key,
  author_id uuid not null default auth.uid(),
  author_name text,
  kind text not null check (kind in ('ideia','sugestao')),
  title text not null check (char_length(title) <= 100),
  body text not null check (char_length(body) <= 2000),
  status text not null default 'aberta' check (status in ('aberta','aprovada','fechada')),
  created_at timestamptz not null default now());

create table if not exists public.messages (
  id bigint generated always as identity primary key,
  author_id uuid not null default auth.uid(),
  author_name text,
  post_id bigint not null references public.posts on delete cascade,
  body text not null check (char_length(body) <= 2000),
  created_at timestamptz not null default now());

-- o nome do autor vem da conta, ninguém falsifica
create or replace function public.por_nome() returns trigger language plpgsql security definer set search_path = public as $$
begin
  select name into new.author_name from public.profiles where id = auth.uid();
  if new.author_name is null then raise exception 'Conta inválida'; end if;
  return new;
end $$;
drop trigger if exists nome on public.mods;
create trigger nome before insert on public.mods for each row execute function public.por_nome();
drop trigger if exists nome on public.posts;
create trigger nome before insert on public.posts for each row execute function public.por_nome();
drop trigger if exists nome on public.messages;
create trigger nome before insert on public.messages for each row execute function public.por_nome();

alter table public.mods enable row level security;
alter table public.posts enable row level security;
alter table public.messages enable row level security;

drop policy if exists ver on public.mods;
create policy ver on public.mods for select using (scan = 'limpo' or author_id = auth.uid() or public.dono());
drop policy if exists enviar on public.mods;
create policy enviar on public.mods for insert to authenticated with check (
  author_id = auth.uid() and scan = 'pendente' and path like auth.uid()::text || '/%'
  and (section in ('comunidade','texturas_com','plugins_com') or public.dono()));
drop policy if exists apagar on public.mods;
create policy apagar on public.mods for delete using (public.dono());

drop policy if exists ver on public.posts;
create policy ver on public.posts for select to authenticated using (true);
drop policy if exists enviar on public.posts;
create policy enviar on public.posts for insert to authenticated with check (author_id = auth.uid() and status = 'aberta');
drop policy if exists mudar on public.posts;
create policy mudar on public.posts for update using (public.dono());

drop policy if exists ver on public.messages;
create policy ver on public.messages for select to authenticated using (true);
drop policy if exists enviar on public.messages;
create policy enviar on public.messages for insert to authenticated with check (
  author_id = auth.uid() and exists (select 1 from public.posts p where p.id = post_id and p.status <> 'fechada'));

insert into storage.buckets (id, name, public, file_size_limit) values ('mods','mods',false,33554432) on conflict (id) do nothing;
drop policy if exists mods_enviar on storage.objects;
create policy mods_enviar on storage.objects for insert to authenticated with check (
  bucket_id = 'mods' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists mods_ver on storage.objects;
create policy mods_ver on storage.objects for select using (
  bucket_id = 'mods' and (public.dono() or (storage.foldername(name))[1] = auth.uid()::text
  or exists (select 1 from public.mods m where m.path = name and m.scan = 'limpo')));
drop policy if exists mods_apagar on storage.objects;
create policy mods_apagar on storage.objects for delete using (bucket_id = 'mods' and public.dono());

-- poderes extras do dono
drop policy if exists mudar on public.mods;
create policy mudar on public.mods for update using (public.dono());
drop policy if exists apagar on public.posts;
create policy apagar on public.posts for delete using (public.dono());
drop policy if exists apagar on public.messages;
create policy apagar on public.messages for delete using (public.dono());
