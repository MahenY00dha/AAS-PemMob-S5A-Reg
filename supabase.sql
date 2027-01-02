create table downloads (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users,
  url text not null, title text, format text, quality text,
  created_at timestamptz default now()
);
alter table downloads enable row level security;
create policy "data milik sendiri" on downloads
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
