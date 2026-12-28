-- MEETORA friend requests migration
-- Run once in Supabase Dashboard > SQL Editor.
create table if not exists public.meetora_friend_requests (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.meetora_rooms(id) on delete cascade,
 sender_id uuid not null references auth.users(id) on delete cascade,
 receiver_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'pending' check (status in ('pending','accepted','rejected')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint meetora_friend_no_self check (sender_id <> receiver_id),
 constraint meetora_friend_unique_pair unique(room_id,sender_id,receiver_id)
);
create index if not exists meetora_friend_requests_room on public.meetora_friend_requests(room_id,created_at desc);
alter table public.meetora_friend_requests enable row level security;
drop policy if exists "Participants can view their friend requests" on public.meetora_friend_requests;
create policy "Participants can view their friend requests"
 on public.meetora_friend_requests for select to authenticated
 using (sender_id=auth.uid() or receiver_id=auth.uid());

create or replace function public.meetora_send_friend_request(p_room_id uuid,p_receiver_id uuid)
returns text language plpgsql security definer set search_path=public as $$
declare result_status text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if p_receiver_id=auth.uid() then raise exception 'You cannot add yourself'; end if;
 if not exists(select 1 from meetora_members where room_id=p_room_id and user_id=auth.uid())
    or not exists(select 1 from meetora_members where room_id=p_room_id and user_id=p_receiver_id) then
   raise exception 'Both people must be members of the same room';
 end if;
 insert into meetora_friend_requests(room_id,sender_id,receiver_id)
 values(p_room_id,auth.uid(),p_receiver_id)
 on conflict(room_id,sender_id,receiver_id) do update
 set status='pending',created_at=now(),updated_at=now()
 where meetora_friend_requests.status='rejected';
 select status into result_status from meetora_friend_requests
 where room_id=p_room_id and sender_id=auth.uid() and receiver_id=p_receiver_id;
 return result_status;
end; $$;

create or replace function public.meetora_respond_friend_request(p_request_id uuid,p_accept boolean)
returns text language plpgsql security definer set search_path=public as $$
declare result_status text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 update meetora_friend_requests
 set status=case when p_accept then 'accepted' else 'rejected' end,updated_at=now()
 where id=p_request_id and receiver_id=auth.uid() and status='pending'
 returning status into result_status;
 if result_status is null then raise exception 'Request not found or already handled'; end if;
 return result_status;
end; $$;

revoke all on function public.meetora_send_friend_request(uuid,uuid) from public;
revoke all on function public.meetora_respond_friend_request(uuid,boolean) from public;
grant execute on function public.meetora_send_friend_request(uuid,uuid) to authenticated;
grant execute on function public.meetora_respond_friend_request(uuid,boolean) to authenticated;
grant select on public.meetora_friend_requests to authenticated;
