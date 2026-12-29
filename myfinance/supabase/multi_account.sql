-- MyFinance: Multi Rekening & Transfer Antar Rekening
-- Jalankan sekali di Supabase Dashboard > SQL Editor.
-- Aman untuk transaksi lama: account_id dibuat nullable sehingga riwayat lama tetap utuh.

create table if not exists public.accounts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) > 0),
  account_type text not null default 'bank'
    check (account_type in ('bank', 'ewallet', 'cash')),
  institution text,
  opening_balance numeric(18,2) not null default 0 check (opening_balance >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.transactions
  add column if not exists account_id uuid
  references public.accounts(id) on delete set null;

create index if not exists accounts_user_id_idx on public.accounts(user_id);
create index if not exists transactions_account_id_idx on public.transactions(account_id);

create table if not exists public.transfers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  from_account_id uuid not null references public.accounts(id) on delete restrict,
  to_account_id uuid not null references public.accounts(id) on delete restrict,
  amount numeric(18,2) not null check (amount > 0),
  transfer_date date not null default current_date,
  description text,
  created_at timestamptz not null default now(),
  constraint transfers_different_accounts check (from_account_id <> to_account_id)
);

create index if not exists transfers_user_id_idx on public.transfers(user_id);
create index if not exists transfers_from_account_idx on public.transfers(from_account_id);
create index if not exists transfers_to_account_idx on public.transfers(to_account_id);

alter table public.accounts enable row level security;
alter table public.transfers enable row level security;

drop policy if exists "Users can view own accounts" on public.accounts;
create policy "Users can view own accounts" on public.accounts
  for select to authenticated using (user_id = auth.uid());

drop policy if exists "Users can insert own accounts" on public.accounts;
create policy "Users can insert own accounts" on public.accounts
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists "Users can update own accounts" on public.accounts;
create policy "Users can update own accounts" on public.accounts
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "Users can delete own accounts" on public.accounts;
create policy "Users can delete own accounts" on public.accounts
  for delete to authenticated using (user_id = auth.uid());

drop policy if exists "Users can view own transfers" on public.transfers;
create policy "Users can view own transfers" on public.transfers
  for select to authenticated using (user_id = auth.uid());

-- Transfer dibuat melalui fungsi agar debit dan kredit selalu atomik.
drop policy if exists "Users cannot insert transfers directly" on public.transfers;

create or replace function public.create_account_transfer(
  p_from_account_id uuid,
  p_to_account_id uuid,
  p_amount numeric,
  p_transfer_date date default current_date,
  p_description text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_transfer_id uuid;
  v_from_owner uuid;
  v_to_owner uuid;
  v_from_balance numeric(18,2);
begin
  if v_user_id is null then
    raise exception 'Silakan login terlebih dahulu.';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Nominal transfer harus lebih besar dari nol.';
  end if;
  if p_from_account_id = p_to_account_id then
    raise exception 'Rekening asal dan tujuan harus berbeda.';
  end if;

  -- Kunci kedua rekening agar transfer bersamaan tidak membuat saldo negatif.
  select user_id into v_from_owner
  from public.accounts where id = p_from_account_id for update;

  select user_id into v_to_owner
  from public.accounts where id = p_to_account_id for update;

  if v_from_owner is distinct from v_user_id or v_to_owner is distinct from v_user_id then
    raise exception 'Rekening tidak ditemukan atau bukan milik akun Anda.';
  end if;

  select
    a.opening_balance
    + coalesce((select sum(t.amount) from public.transactions t
      where t.account_id = a.id and t.user_id = v_user_id and t.type = 'income'), 0)
    - coalesce((select sum(t.amount) from public.transactions t
      where t.account_id = a.id and t.user_id = v_user_id and t.type = 'expense'), 0)
    + coalesce((select sum(x.amount) from public.transfers x
      where x.to_account_id = a.id and x.user_id = v_user_id), 0)
    - coalesce((select sum(x.amount) from public.transfers x
      where x.from_account_id = a.id and x.user_id = v_user_id), 0)
  into v_from_balance
  from public.accounts a where a.id = p_from_account_id;

  if v_from_balance < p_amount then
    raise exception 'Saldo rekening asal tidak mencukupi. Saldo tersedia: %', v_from_balance;
  end if;

  insert into public.transfers(user_id, from_account_id, to_account_id, amount, transfer_date, description)
  values (v_user_id, p_from_account_id, p_to_account_id, p_amount, coalesce(p_transfer_date, current_date), p_description)
  returning id into v_transfer_id;

  return v_transfer_id;
end;
$$;

revoke all on function public.create_account_transfer(uuid, uuid, numeric, date, text) from public;
grant execute on function public.create_account_transfer(uuid, uuid, numeric, date, text) to authenticated;

grant select, insert, update, delete on public.accounts to authenticated;
grant select on public.transfers to authenticated;


create or replace function public.validate_transaction_account_owner()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_owner uuid;
begin
  if new.account_id is not null then
    select user_id into v_owner from public.accounts where id = new.account_id;
    if v_owner is distinct from new.user_id then
      raise exception 'Rekening yang dipilih bukan milik pengguna ini.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists transactions_validate_account_owner on public.transactions;
create trigger transactions_validate_account_owner
before insert or update of account_id, user_id on public.transactions
for each row execute function public.validate_transaction_account_owner();
