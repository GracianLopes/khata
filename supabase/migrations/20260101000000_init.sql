-- Khata: initial schema for Supabase (Postgres) + PowerSync.
--
-- Requirements:
--   * wal_level = logical (Supabase default)
--   * publication `powersync` for the synced tables
--   * replica identity full so PowerSync can resolve old rows on update/delete
--
-- Note: there is intentionally NO `profiles` table here. The profile
-- (display name / phone) is device-local and never synced.

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------- contacts

create table public.contacts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  phone_e164 text,
  email text,
  notes text,
  avatar_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index contacts_user_idx on public.contacts (user_id);

-- ------------------------------------------------------- ledger_transactions

create table public.ledger_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  contact_id uuid not null references public.contacts (id) on delete cascade,
  direction text not null check (direction in ('receivable', 'payable')),
  amount_minor bigint not null check (amount_minor >= 0),
  note text,
  entry_date date not null,
  due_date date,
  client_id text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index ledger_transactions_user_idx
  on public.ledger_transactions (user_id);
create index ledger_transactions_contact_idx
  on public.ledger_transactions (contact_id);
create index ledger_transactions_entry_date_idx
  on public.ledger_transactions (entry_date);
create index ledger_transactions_due_date_idx
  on public.ledger_transactions (due_date);

-- ----------------------------------------------------------------- payments

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  transaction_id uuid not null
    references public.ledger_transactions (id) on delete cascade,
  amount_minor bigint not null check (amount_minor > 0),
  paid_at date not null,
  method text,
  note text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index payments_user_idx on public.payments (user_id);
create index payments_transaction_idx on public.payments (transaction_id);

-- -------------------------------------------------------------- attachments

create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  transaction_id uuid
    references public.ledger_transactions (id) on delete cascade,
  contact_id uuid references public.contacts (id) on delete cascade,
  kind text not null,
  local_path text,
  remote_path text,
  mime text,
  size_bytes bigint,
  sha256 text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index attachments_user_idx on public.attachments (user_id);
create index attachments_transaction_idx on public.attachments (transaction_id);

-- ------------------------------------------------------------ reminder_logs

create table public.reminder_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  transaction_id uuid not null
    references public.ledger_transactions (id) on delete cascade,
  channel text not null,
  sent_at timestamptz not null default now()
);

create index reminder_logs_user_idx on public.reminder_logs (user_id);
create index reminder_logs_transaction_idx
  on public.reminder_logs (transaction_id);

-- ---------------------------------------------------------------------- RLS

alter table public.contacts enable row level security;
alter table public.ledger_transactions enable row level security;
alter table public.payments enable row level security;
alter table public.attachments enable row level security;
alter table public.reminder_logs enable row level security;

create policy "contacts owner select" on public.contacts
  for select using (user_id = auth.uid());
create policy "contacts owner insert" on public.contacts
  for insert with check (user_id = auth.uid());
create policy "contacts owner update" on public.contacts
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "contacts owner delete" on public.contacts
  for delete using (user_id = auth.uid());

create policy "ledger_transactions owner select" on public.ledger_transactions
  for select using (user_id = auth.uid());
create policy "ledger_transactions owner insert" on public.ledger_transactions
  for insert with check (user_id = auth.uid());
create policy "ledger_transactions owner update" on public.ledger_transactions
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "ledger_transactions owner delete" on public.ledger_transactions
  for delete using (user_id = auth.uid());

create policy "payments owner select" on public.payments
  for select using (user_id = auth.uid());
create policy "payments owner insert" on public.payments
  for insert with check (user_id = auth.uid());
create policy "payments owner update" on public.payments
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "payments owner delete" on public.payments
  for delete using (user_id = auth.uid());

create policy "attachments owner select" on public.attachments
  for select using (user_id = auth.uid());
create policy "attachments owner insert" on public.attachments
  for insert with check (user_id = auth.uid());
create policy "attachments owner update" on public.attachments
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "attachments owner delete" on public.attachments
  for delete using (user_id = auth.uid());

create policy "reminder_logs owner select" on public.reminder_logs
  for select using (user_id = auth.uid());
create policy "reminder_logs owner insert" on public.reminder_logs
  for insert with check (user_id = auth.uid());
create policy "reminder_logs owner update" on public.reminder_logs
  for update using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "reminder_logs owner delete" on public.reminder_logs
  for delete using (user_id = auth.uid());

-- -------------------------------------------------------- PowerSync wiring

alter table public.contacts replica identity full;
alter table public.ledger_transactions replica identity full;
alter table public.payments replica identity full;
alter table public.attachments replica identity full;
alter table public.reminder_logs replica identity full;

-- Supabase already publishes most tables; creating a dedicated publication
-- keeps the PowerSync replication slot scoped to ledger data only. The
-- PowerSync Supabase integration also creates a publication named `powersync`,
-- so only create it when absent (keeps this script safe to re-run).
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'powersync') then
    create publication powersync for table
      public.contacts,
      public.ledger_transactions,
      public.payments,
      public.attachments,
      public.reminder_logs;
  end if;
end $$;

-- ------------------------------------------------------------------ storage

insert into storage.buckets (id, name, public)
values ('attachments', 'attachments', false)
on conflict (id) do nothing;

create policy "attachments read own" on storage.objects
  for select using (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "attachments insert own" on storage.objects
  for insert with check (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "attachments update own" on storage.objects
  for update using (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "attachments delete own" on storage.objects
  for delete using (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
