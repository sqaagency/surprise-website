-- Surprise Website tables (run once in Supabase SQL Editor, project vrguzimexivngemtffxe)
create table if not exists public.surprise_creations(
 id text primary key, occasion text, recipient text, sender text, question text,
 letter text, wishes jsonb default '[]', photos jsonb default '[]',
 song_name text, melody boolean default true, activity text, custom_activity text,
 plan_date date, plan_time text, place text,
 created_at timestamptz default now());
create table if not exists public.surprise_replies(
 id bigint generated always as identity primary key, creation_id text,
 recipient text, sender text, occasion text, reply text,
 plan_date date, plan_time text, place text, activity text,
 created_at timestamptz default now());
alter table public.surprise_creations enable row level security;
alter table public.surprise_replies enable row level security;
-- Public: insert only, NO read
drop policy if exists "anon insert creations" on public.surprise_creations;
create policy "anon insert creations" on public.surprise_creations for insert to anon with check (true);
drop policy if exists "anon insert replies" on public.surprise_replies;
create policy "anon insert replies" on public.surprise_replies for insert to anon with check (true);
-- Admin: only the admin email (change if needed) can read
drop policy if exists "admin read creations" on public.surprise_creations;
create policy "admin read creations" on public.surprise_creations for select to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
drop policy if exists "admin read replies" on public.surprise_replies;
create policy "admin read replies" on public.surprise_replies for select to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
-- Surprise Website: table privileges (RLS policies already exist)
-- Public site: sirf insert, read nahi
grant insert on public.surprise_creations to anon;
grant insert on public.surprise_replies to anon;
-- Admin panel: login ke baad read (RLS sirf sqaagency@gmail.com ko allow karta hai)
grant select on public.surprise_creations to authenticated;
grant select on public.surprise_replies to authenticated;

-- Admin moderation: sirf admin email delete kar sakta hai (pics moderation)
drop policy if exists "admin delete creations" on public.surprise_creations;
create policy "admin delete creations" on public.surprise_creations for delete to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
drop policy if exists "admin delete replies" on public.surprise_replies;
create policy "admin delete replies" on public.surprise_replies for delete to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
grant delete on public.surprise_creations to authenticated;
grant delete on public.surprise_replies to authenticated;

-- Custom messages: site ke end wala form (naam + WhatsApp number + message)
create table if not exists public.surprise_messages(
 id bigint generated always as identity primary key,
 name text, whatsapp text, message text,
 created_at timestamptz default now());
alter table public.surprise_messages enable row level security;
-- Public: insert only, NO read (number public nahi hoga)
drop policy if exists "anon insert messages" on public.surprise_messages;
create policy "anon insert messages" on public.surprise_messages for insert to anon with check (true);
grant insert on public.surprise_messages to anon;
-- Admin: sirf admin email read/delete kar sakta hai
drop policy if exists "admin read messages" on public.surprise_messages;
create policy "admin read messages" on public.surprise_messages for select to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
drop policy if exists "admin delete messages" on public.surprise_messages;
create policy "admin delete messages" on public.surprise_messages for delete to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
grant select on public.surprise_messages to authenticated;
grant delete on public.surprise_messages to authenticated;

-- Love counter: center heart, har person ke taps admin mein
create table if not exists public.surprise_love(
 visitor_id text primary key, name text, taps bigint default 0,
 created_at timestamptz default now(), updated_at timestamptz default now());
alter table public.surprise_love enable row level security;
-- Public ko table direct read/write nahi — sirf do RPC functions (total + tap increment)
create or replace function public.love_total() returns bigint
 language sql security definer set search_path=public
 as $$ select coalesce(sum(taps),0) from public.surprise_love $$;
create or replace function public.love_tap(p_visitor text, p_name text, p_delta int)
 returns bigint language plpgsql security definer set search_path=public as $$
begin
 if p_visitor is null or length(p_visitor)<3 or p_delta is null or p_delta<1 or p_delta>1000 then
   return (select coalesce(sum(taps),0) from public.surprise_love); end if;
 insert into public.surprise_love(visitor_id,name,taps,updated_at)
 values(p_visitor, nullif(left(coalesce(p_name,''),60),''), p_delta, now())
 on conflict (visitor_id) do update set
   taps = public.surprise_love.taps + excluded.taps,
   name = coalesce(excluded.name, public.surprise_love.name),
   updated_at = now();
 return (select coalesce(sum(taps),0) from public.surprise_love);
end $$;
revoke all on function public.love_total() from public;
revoke all on function public.love_tap(text,text,int) from public;
grant execute on function public.love_total() to anon, authenticated;
grant execute on function public.love_tap(text,text,int) to anon, authenticated;
-- Admin: sirf admin email har person ka count dekh sakta hai
drop policy if exists "admin read love" on public.surprise_love;
create policy "admin read love" on public.surprise_love for select to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
grant select on public.surprise_love to authenticated;

-- FIX 2026-12-19: live tables ke columns site/admin se match karo
-- (test mein mila: creations mein melody, replies mein occasion column missing tha,
--  is liye creation/reply save fail ho raha tha)
alter table public.surprise_creations
 add column if not exists recipient text,
 add column if not exists sender text,
 add column if not exists song_name text,
 add column if not exists melody boolean default true,
 add column if not exists custom_activity text;
alter table public.surprise_replies
 add column if not exists recipient text,
 add column if not exists sender text,
 add column if not exists occasion text,
 add column if not exists plan_date date,
 add column if not exists plan_time text,
 add column if not exists place text,
 add column if not exists activity text;
notify pgrst, 'reload schema';

-- Clear love count (admin only): site count goes back to 0
create or replace function public.love_clear() returns bigint
 language plpgsql security definer set search_path=public as $$
begin
 if coalesce(auth.jwt() ->> 'email','') <> 'sqaagency@gmail.com' then
   raise exception 'admin only';
 end if;
 delete from public.surprise_love where true;
 return 0;
end $$;
revoke all on function public.love_clear() from public;
revoke all on function public.love_clear() from anon;
grant execute on function public.love_clear() to authenticated;
notify pgrst, 'reload schema';

-- New free features 2026-12-19: themes, melody choice, scratch, voice, countdown, seen
alter table public.surprise_creations
 add column if not exists theme text,
 add column if not exists melody_choice text,
 add column if not exists scratch text,
 add column if not exists voice text,
 add column if not exists unlock_at timestamptz;
create table if not exists public.surprise_views(
 id bigint generated always as identity primary key,
 creation_id text, recipient text, sender text, occasion text,
 created_at timestamptz default now());
alter table public.surprise_views enable row level security;
drop policy if exists "anon insert views" on public.surprise_views;
create policy "anon insert views" on public.surprise_views for insert to anon with check (true);
grant insert on public.surprise_views to anon;
drop policy if exists "admin read views" on public.surprise_views;
create policy "admin read views" on public.surprise_views for select to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
drop policy if exists "admin delete views" on public.surprise_views;
create policy "admin delete views" on public.surprise_views for delete to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
grant select on public.surprise_views to authenticated;
grant delete on public.surprise_views to authenticated;
notify pgrst, 'reload schema';

-- Trash: Clear all moves everything here; restore brings it back; empty deletes forever
create table if not exists public.surprise_trash(
 id bigint generated always as identity primary key,
 batch_id uuid, source_table text, row_data jsonb,
 trashed_at timestamptz default now());
alter table public.surprise_trash enable row level security;
drop policy if exists "admin read trash" on public.surprise_trash;
create policy "admin read trash" on public.surprise_trash for select to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
grant select on public.surprise_trash to authenticated;

create or replace function public.admin_clear_all() returns bigint
 language plpgsql security definer set search_path=public as $$
declare b uuid := gen_random_uuid(); n bigint := 0; c bigint;
begin
 if coalesce(auth.jwt() ->> 'email','') <> 'sqaagency@gmail.com' then
   raise exception 'admin only'; end if;
 insert into public.surprise_trash(batch_id,source_table,row_data)
   select b,'surprise_creations',to_jsonb(t) from public.surprise_creations t;
 get diagnostics c = row_count; n := n + c;
 insert into public.surprise_trash(batch_id,source_table,row_data)
   select b,'surprise_replies',to_jsonb(t) from public.surprise_replies t;
 get diagnostics c = row_count; n := n + c;
 insert into public.surprise_trash(batch_id,source_table,row_data)
   select b,'surprise_messages',to_jsonb(t) from public.surprise_messages t;
 get diagnostics c = row_count; n := n + c;
 insert into public.surprise_trash(batch_id,source_table,row_data)
   select b,'surprise_views',to_jsonb(t) from public.surprise_views t;
 get diagnostics c = row_count; n := n + c;
 insert into public.surprise_trash(batch_id,source_table,row_data)
   select b,'surprise_love',to_jsonb(t) from public.surprise_love t;
 get diagnostics c = row_count; n := n + c;
 delete from public.surprise_replies where true;
 delete from public.surprise_views where true;
 delete from public.surprise_creations where true;
 delete from public.surprise_messages where true;
 delete from public.surprise_love where true;
 return n;
end $$;

create or replace function public.admin_restore_trash() returns bigint
 language plpgsql security definer set search_path=public as $$
declare n bigint;
begin
 if coalesce(auth.jwt() ->> 'email','') <> 'sqaagency@gmail.com' then
   raise exception 'admin only'; end if;
 insert into public.surprise_creations
   select r.* from public.surprise_trash t,
     jsonb_populate_record(null::public.surprise_creations, t.row_data) r
   where t.source_table='surprise_creations'
   on conflict (id) do nothing;
 insert into public.surprise_replies overriding system value
   select r.* from public.surprise_trash t,
     jsonb_populate_record(null::public.surprise_replies, t.row_data) r
   where t.source_table='surprise_replies'
   on conflict (id) do nothing;
 insert into public.surprise_messages overriding system value
   select r.* from public.surprise_trash t,
     jsonb_populate_record(null::public.surprise_messages, t.row_data) r
   where t.source_table='surprise_messages'
   on conflict (id) do nothing;
 insert into public.surprise_views overriding system value
   select r.* from public.surprise_trash t,
     jsonb_populate_record(null::public.surprise_views, t.row_data) r
   where t.source_table='surprise_views'
   on conflict (id) do nothing;
 insert into public.surprise_love
   select r.* from public.surprise_trash t,
     jsonb_populate_record(null::public.surprise_love, t.row_data) r
   where t.source_table='surprise_love'
   on conflict (visitor_id) do nothing;
 select count(*) into n from public.surprise_trash;
 delete from public.surprise_trash where true;
 return n;
end $$;

create or replace function public.admin_empty_trash() returns bigint
 language plpgsql security definer set search_path=public as $$
declare n bigint;
begin
 if coalesce(auth.jwt() ->> 'email','') <> 'sqaagency@gmail.com' then
   raise exception 'admin only'; end if;
 select count(*) into n from public.surprise_trash;
 delete from public.surprise_trash where true;
 return n;
end $$;

revoke all on function public.admin_clear_all() from public;
revoke all on function public.admin_clear_all() from anon;
revoke all on function public.admin_restore_trash() from public;
revoke all on function public.admin_restore_trash() from anon;
revoke all on function public.admin_empty_trash() from public;
revoke all on function public.admin_empty_trash() from anon;
grant execute on function public.admin_clear_all() to authenticated;
grant execute on function public.admin_restore_trash() to authenticated;
grant execute on function public.admin_empty_trash() to authenticated;
notify pgrst, 'reload schema';

-- Anniversary + frames/stickers/effects/love meter/timeline/promises (2026-12-19)
alter table public.surprise_creations
 add column if not exists frame text,
 add column if not exists stickers jsonb default '[]'::jsonb,
 add column if not exists effect text,
 add column if not exists love_meter boolean default true,
 add column if not exists timeline jsonb default '[]'::jsonb,
 add column if not exists promises jsonb default '[]'::jsonb;
notify pgrst, 'reload schema';

-- Fun & games (2026-12-19): quiz, spin wheel, fortune cookie, star map,
-- balloons, photo puzzle, together counter, secret code, gift box,
-- fireworks and daily quote.
alter table public.surprise_creations
 add column if not exists quiz jsonb default '[]'::jsonb,
 add column if not exists spin_options jsonb default '[]'::jsonb,
 add column if not exists fortune_messages jsonb default '[]'::jsonb,
 add column if not exists star_date date,
 add column if not exists balloon_messages jsonb default '[]'::jsonb,
 add column if not exists puzzle boolean default true,
 add column if not exists together_since date,
 add column if not exists secret_code_hash text,
 add column if not exists gift_box boolean default true,
 add column if not exists fireworks boolean default true,
 add column if not exists daily_quote boolean default true;
notify pgrst, 'reload schema';

-- Admin site settings + puzzle photo (2026-12-19)
create table if not exists public.surprise_settings(
 key text primary key,
 value jsonb not null default '{}'::jsonb,
 updated_at timestamptz default now());
alter table public.surprise_settings enable row level security;
drop policy if exists "public read settings" on public.surprise_settings;
create policy "public read settings" on public.surprise_settings
 for select to anon, authenticated using (true);
grant select on public.surprise_settings to anon, authenticated;
drop policy if exists "admin insert settings" on public.surprise_settings;
create policy "admin insert settings" on public.surprise_settings
 for insert to authenticated
 with check ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
drop policy if exists "admin update settings" on public.surprise_settings;
create policy "admin update settings" on public.surprise_settings
 for update to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com')
 with check ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
drop policy if exists "admin delete settings" on public.surprise_settings;
create policy "admin delete settings" on public.surprise_settings
 for delete to authenticated
 using ((auth.jwt() ->> 'email') = 'sqaagency@gmail.com');
grant insert, update, delete on public.surprise_settings to authenticated;
notify pgrst, 'reload schema';
