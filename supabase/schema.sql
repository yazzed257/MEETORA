-- MEETORA Supabase schema
-- Run once in Supabase Dashboard > SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.meetora_rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  owner_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
create table if not exists public.meetora_members (
  room_id uuid not null references public.meetora_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  nickname text not null default 'Guest',
  joined_at timestamptz not null default now(),
  primary key(room_id,user_id)
);
create table if not exists public.meetora_messages (
  id bigint generated always as identity primary key,
  room_id uuid not null references public.meetora_rooms(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nickname text not null,
  body text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now()
);
create index if not exists meetora_messages_room_created on public.meetora_messages(room_id,created_at);

alter table public.meetora_rooms enable row level security;
alter table public.meetora_members enable row level security;
alter table public.meetora_messages enable row level security;

drop policy if exists "Members can view their rooms" on public.meetora_rooms;
create policy "Members can view their rooms" on public.meetora_rooms for select to authenticated
using (exists(select 1 from public.meetora_members m where m.room_id=id and m.user_id=auth.uid()));

drop policy if exists "Members can view room members" on public.meetora_members;
create policy "Members can view room members" on public.meetora_members for select to authenticated
using (exists(select 1 from public.meetora_members mine where mine.room_id=meetora_members.room_id and mine.user_id=auth.uid()));

drop policy if exists "Members can read room messages" on public.meetora_messages;
create policy "Members can read room messages" on public.meetora_messages for select to authenticated
using (exists(select 1 from public.meetora_members m where m.room_id=meetora_messages.room_id and m.user_id=auth.uid()));

drop policy if exists "Members can send room messages" on public.meetora_messages;
create policy "Members can send room messages" on public.meetora_messages for insert to authenticated
with check (user_id=auth.uid() and exists(select 1 from public.meetora_members m where m.room_id=meetora_messages.room_id and m.user_id=auth.uid()));

create or replace function public.meetora_create_room(p_nickname text default 'Guest')
returns table(room_id uuid, room_code text)
language plpgsql security definer set search_path=public as $$
declare rid uuid; c text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 c := upper(encode(gen_random_bytes(4),'hex'));
 insert into meetora_rooms(code,owner_id) values(c,auth.uid()) returning id into rid;
 insert into meetora_members(room_id,user_id,nickname) values(rid,auth.uid(),left(coalesce(nullif(trim(p_nickname),''),'Guest'),24));
 return query select rid,c;
end; $$;

create or replace function public.meetora_join_room(p_code text,p_nickname text default 'Guest')
returns table(room_id uuid,room_code text)
language plpgsql security definer set search_path=public as $$
declare r meetora_rooms%rowtype;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into r from meetora_rooms where code=upper(trim(p_code));
 if not found then raise exception 'Room code not found'; end if;
 insert into meetora_members(room_id,user_id,nickname) values(r.id,auth.uid(),left(coalesce(nullif(trim(p_nickname),''),'Guest'),24))
 on conflict(room_id,user_id) do update set nickname=excluded.nickname;
 return query select r.id,r.code;
end; $$;

revoke all on function public.meetora_create_room(text) from public;
revoke all on function public.meetora_join_room(text,text) from public;
grant execute on function public.meetora_create_room(text) to authenticated;
grant execute on function public.meetora_join_room(text,text) to authenticated;
grant select on public.meetora_rooms,public.meetora_members,public.meetora_messages to authenticated;
grant insert on public.meetora_messages to authenticated;

do $$ begin
 alter publication supabase_realtime add table public.meetora_messages;
exception when duplicate_object then null;
end $$;
