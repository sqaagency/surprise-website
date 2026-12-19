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
