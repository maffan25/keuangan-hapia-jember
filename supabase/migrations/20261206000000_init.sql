-- Kas HAPIA 4.0: skema awal. Jalankan di Supabase SQL Editor atau `supabase db push`.
-- CATATAN: skrip ini belum dijalankan terhadap database nyata; uji di proyek staging dulu.

create type public.trx_type   as enum ('income', 'expense', 'opening');
create type public.trx_status as enum ('draft', 'pending', 'approved', 'rejected', 'cancelled');

-- ===== Tabel =====
create table public.roles (code text primary key, name text not null, description text);
insert into public.roles values
 ('admin','Administrator','Kelola pengguna, konfigurasi, dan seluruh data'),
 ('ketua','Ketua','Melihat semua, memeriksa, menyetujui, membatalkan'),
 ('bendahara','Bendahara','Mencatat dan mengelola data keuangan'),
 ('pengurus','Pengurus','Melihat transaksi yang disetujui dan event'),
 ('auditor','Auditor','Baca saja, termasuk riwayat perubahan');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 80),
  role_code text not null default 'pengurus' references public.roles(code),
  active boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table public.organization_settings (
  id boolean primary key default true check (id),
  org_name text not null default 'HAPIA',
  approval_threshold numeric(18,2) check (approval_threshold >= 0),   -- NULL = tanpa batas persetujuan (belum ditetapkan)
  period_length_months smallint not null default 6 check (period_length_months in (1,3,6,12)),
  updated_at timestamptz not null default now(), updated_by uuid references public.profiles(id));
insert into public.organization_settings default values;

create table public.accounts (
  id uuid primary key default gen_random_uuid(),
  name text not null unique check (char_length(name) between 1 and 60),
  kind text not null default 'cash' check (kind in ('cash','bank')),
  is_active boolean not null default true,
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
insert into public.accounts (name) values ('Kas umum');

create table public.events (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  event_date date not null check (event_date between '2000-01-01' and '2100-12-31'),
  description text not null default '' check (char_length(description) <= 140),
  person_in_charge text not null default '',
  budget numeric(18,2) not null default 0 check (budget >= 0 and budget <= 9000000000000),
  status text not null default 'planned' check (status in ('planned','active','done','archived')),
  legacy_source text, legacy_id bigint,
  created_by uuid default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create unique index events_legacy_uq on public.events (legacy_source, legacy_id) where legacy_id is not null;

create table public.financial_periods (
  id uuid primary key default gen_random_uuid(),
  starts_on date not null, ends_on date not null check (ends_on > starts_on),
  status text not null default 'closed' check (status in ('open','closed')),
  closing_balances jsonb not null default '{}',
  closed_by uuid references public.profiles(id), closed_at timestamptz default now(),
  exclude using gist (daterange(starts_on, ends_on, '[]') with &&));

create table public.transactions (
  id uuid primary key default gen_random_uuid(),
  trx_date date not null check (trx_date between '2000-01-01' and '2100-12-31'),
  type public.trx_type not null,
  amount numeric(18,2) not null check (amount > 0 and amount <= 9000000000000),
  category text not null check (char_length(category) between 1 and 40),
  description text not null default '' check (char_length(description) <= 120),
  notes text check (char_length(notes) <= 500),
  event_id uuid references public.events(id) on delete restrict,
  account_id uuid not null references public.accounts(id) on delete restrict,
  status public.trx_status not null default 'draft',
  created_by uuid not null default auth.uid() references public.profiles(id),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  cancelled_by uuid references public.profiles(id), cancelled_at timestamptz, cancel_reason text,
  legacy_source text, legacy_id bigint,
  check ((status = 'cancelled') = (cancelled_at is not null)));
create unique index trx_legacy_uq on public.transactions (legacy_source, legacy_id) where legacy_id is not null;
create index trx_date_idx on public.transactions (trx_date);
create index trx_event_idx on public.transactions (event_id);
create index trx_account_idx on public.transactions (account_id);
create index trx_status_idx on public.transactions (status);

create table public.transfers (   -- perpindahan internal: bukan pemasukan/pengeluaran organisasi
  id uuid primary key default gen_random_uuid(),
  from_account uuid not null references public.accounts(id), to_account uuid not null references public.accounts(id),
  amount numeric(18,2) not null check (amount > 0 and amount <= 9000000000000),
  transfer_date date not null check (transfer_date between '2000-01-01' and '2100-12-31'),
  note text not null default '' check (char_length(note) <= 120),
  created_by uuid not null default auth.uid() references public.profiles(id), created_at timestamptz not null default now(),
  cancelled_at timestamptz, check (from_account <> to_account));

create table public.approvals (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null references public.transactions(id) on delete restrict,
  decision text not null check (decision in ('approved','rejected')),
  note text check (char_length(note) <= 300),
  decided_by uuid not null default auth.uid() references public.profiles(id), decided_at timestamptz not null default now());

create table public.transaction_attachments (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null references public.transactions(id) on delete restrict,
  storage_path text not null unique, file_name text not null check (char_length(file_name) <= 120),
  mime_type text not null check (mime_type in ('image/jpeg','image/png','image/webp','application/pdf')),
  size_bytes integer not null check (size_bytes > 0 and size_bytes <= 5242880),
  uploaded_by uuid not null default auth.uid() references public.profiles(id), created_at timestamptz not null default now());

create table public.audit_logs (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(), actor uuid, table_name text not null, row_id text,
  action text not null, old_data jsonb, new_data jsonb);
create index audit_row_idx on public.audit_logs (table_name, row_id);

create table public.legacy_import_log (
  id uuid primary key default gen_random_uuid(), run_by uuid default auth.uid(), at timestamptz not null default now(),
  source text not null, imported int not null, skipped int not null, failed int not null, report jsonb not null default '{}');

-- ===== Fungsi bantu =====
create function public.app_role() returns text language sql stable security definer set search_path = public as
$$ select role_code from public.profiles where id = auth.uid() and active $$;

create function public.touch() returns trigger language plpgsql as
$$ begin new.updated_at := now(); return new; end $$;

create function public.audit_row() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_logs (actor, table_name, row_id, action, old_data, new_data)
  values (auth.uid(), tg_table_name, coalesce(to_jsonb(new)->>'id', to_jsonb(old)->>'id'), tg_op,
          case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end,
          case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end);
  return coalesce(new, old);
end $$;

create function public.initial_status(p_type public.trx_type, p_amount numeric) returns public.trx_status
language sql stable security definer set search_path = public as $$
  select case when p_type = 'expense' and s.approval_threshold is not null and p_amount > s.approval_threshold
              then 'pending'::public.trx_status else 'approved'::public.trx_status end
  from public.organization_settings s $$;

create function public.period_closed(p_date date) returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.financial_periods where status = 'closed' and p_date between starts_on and ends_on) $$;

create function public.trx_guard() returns trigger language plpgsql security definer set search_path = public as $$
declare rpc boolean := coalesce(current_setting('app.rpc', true), '') = '1';
begin
  if tg_op = 'INSERT' then
    new.created_by := auth.uid(); new.created_at := now();
    new.cancelled_by := null; new.cancelled_at := null; new.cancel_reason := null;
    if new.status <> 'draft' or rpc is false then
      new.status := case when new.status = 'draft' then 'draft' else public.initial_status(new.type, new.amount) end;
    end if;
    if public.period_closed(new.trx_date) then raise exception 'Periode % sudah ditutup', new.trx_date; end if;
    return new;
  end if;
  if new.id <> old.id or new.created_by <> old.created_by or new.created_at <> old.created_at then
    raise exception 'Kolom identitas transaksi tidak boleh diubah'; end if;
  if old.status = 'cancelled' then raise exception 'Transaksi yang dibatalkan tidak dapat diubah'; end if;
  if public.period_closed(old.trx_date) or public.period_closed(new.trx_date) then
    raise exception 'Periode sudah ditutup; koreksi memerlukan prosedur khusus'; end if;
  if not rpc then
    if new.status is distinct from old.status then
      if old.status = 'draft' and new.status in ('pending','approved') then new.status := public.initial_status(new.type, new.amount);
      else raise exception 'Status hanya dapat diubah melalui prosedur resmi'; end if;
    elsif old.status <> 'draft' and (new.amount, new.type, new.account_id, new.trx_date) is distinct from (old.amount, old.type, old.account_id, old.trx_date) then
      new.status := public.initial_status(new.type, new.amount);   -- ubah nominal/jenis/kas/tanggal => evaluasi ulang persetujuan
    end if;
    new.cancelled_by := old.cancelled_by; new.cancelled_at := old.cancelled_at; new.cancel_reason := old.cancel_reason;
  end if;
  return new;
end $$;
create trigger trx_guard_t before insert or update on public.transactions for each row execute function public.trx_guard();

create function public.no_delete() returns trigger language plpgsql as
$$ begin raise exception 'Penghapusan permanen tidak diizinkan pada %', tg_table_name; end $$;
create function public.no_change() returns trigger language plpgsql as
$$ begin raise exception 'audit_logs bersifat append-only'; end $$;

create trigger trx_nodel before delete on public.transactions for each row execute function public.no_delete();
create trigger apr_nodel before delete on public.approvals for each row execute function public.no_delete();
create trigger att_nodel before delete on public.transaction_attachments for each row execute function public.no_delete();
create trigger trf_nodel before delete on public.transfers for each row execute function public.no_delete();
create trigger audit_nochg before update or delete on public.audit_logs for each row execute function public.no_change();
create trigger audit_notrunc before truncate on public.audit_logs for each statement execute function public.no_change();

do $$ declare t text; begin
  foreach t in array array['transactions','events','accounts','profiles','organization_settings','transfers','approvals','transaction_attachments','financial_periods'] loop
    execute format('create trigger %I after insert or update or delete on public.%I for each row execute function public.audit_row()', t||'_audit', t);
  end loop;
  foreach t in array array['transactions','events','accounts','profiles','organization_settings'] loop
    execute format('create trigger %I before update on public.%I for each row execute function public.touch()', t||'_touch', t);
  end loop;
end $$;

-- profil otomatis (nonaktif sampai admin mengaktifkan)
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
begin insert into public.profiles (id, full_name) values (new.id, left(coalesce(new.raw_user_meta_data->>'full_name',''), 80)); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

-- ===== Prosedur resmi (RPC) =====
create function public.decide_transaction(p_id uuid, p_decision text, p_note text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.app_role() not in ('ketua','admin') then raise exception 'Tidak berwenang menyetujui'; end if;
  if p_decision not in ('approved','rejected') then raise exception 'Keputusan tidak valid'; end if;
  perform set_config('app.rpc','1',true);
  update public.transactions set status = p_decision::public.trx_status where id = p_id and status = 'pending';
  if not found then raise exception 'Transaksi tidak ditemukan atau tidak menunggu persetujuan'; end if;
  insert into public.approvals (transaction_id, decision, note) values (p_id, p_decision, left(p_note, 300));
  perform set_config('app.rpc','',true);
end $$;

create function public.cancel_transaction(p_id uuid, p_reason text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if public.app_role() not in ('ketua','bendahara','admin') then raise exception 'Tidak berwenang membatalkan'; end if;
  perform set_config('app.rpc','1',true);
  update public.transactions set status = 'cancelled', cancelled_by = auth.uid(), cancelled_at = now(), cancel_reason = left(p_reason, 300)
   where id = p_id and status <> 'cancelled';
  if not found then raise exception 'Transaksi tidak ditemukan atau sudah dibatalkan'; end if;
  perform set_config('app.rpc','',true);
end $$;

create function public.create_transfer(p_from uuid, p_to uuid, p_amount numeric, p_date date, p_note text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  if public.app_role() not in ('bendahara','admin') then raise exception 'Tidak berwenang'; end if;
  if public.period_closed(p_date) then raise exception 'Periode sudah ditutup'; end if;
  if not exists (select 1 from public.accounts where id = p_from and is_active) or not exists (select 1 from public.accounts where id = p_to and is_active)
    then raise exception 'Kas asal/tujuan tidak valid'; end if;
  insert into public.transfers (from_account, to_account, amount, transfer_date, note) values (p_from, p_to, p_amount, p_date, left(coalesce(p_note,''),120)) returning id into v;
  return v;
end $$;

create function public.balances_asof(p_date date) returns table (account_id uuid, balance numeric)
language sql stable as $$
  select a.id,
    coalesce((select sum(case t.type when 'expense' then -t.amount else t.amount end) from public.transactions t
              where t.account_id = a.id and t.status = 'approved' and t.trx_date <= p_date), 0)
  + coalesce((select sum(x.amount) from public.transfers x where x.to_account = a.id and x.cancelled_at is null and x.transfer_date <= p_date), 0)
  - coalesce((select sum(x.amount) from public.transfers x where x.from_account = a.id and x.cancelled_at is null and x.transfer_date <= p_date), 0)
  from public.accounts a $$;

create function public.close_period(p_start date, p_end date) returns uuid
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  if public.app_role() not in ('admin','ketua') then raise exception 'Tidak berwenang menutup periode'; end if;
  if exists (select 1 from public.transactions where trx_date between p_start and p_end and status in ('draft','pending'))
    then raise exception 'Masih ada transaksi draft/menunggu persetujuan pada periode ini'; end if;
  insert into public.financial_periods (starts_on, ends_on, closed_by, closing_balances)
  select p_start, p_end, auth.uid(), coalesce(jsonb_object_agg(b.account_id, b.balance), '{}') from public.balances_asof(p_end) b
  returning id into v;
  return v;
end $$;

create view public.account_balances with (security_invoker = true) as
select a.id as account_id, a.name, a.kind, s.*, s.opening + s.income - s.expense + s.transfer_in - s.transfer_out as balance
from public.accounts a
cross join lateral (select
  coalesce((select sum(amount) from public.transactions t where t.account_id = a.id and t.status='approved' and t.type='opening'),0) as opening,
  coalesce((select sum(amount) from public.transactions t where t.account_id = a.id and t.status='approved' and t.type='income'),0)  as income,
  coalesce((select sum(amount) from public.transactions t where t.account_id = a.id and t.status='approved' and t.type='expense'),0) as expense,
  coalesce((select sum(amount) from public.transfers x where x.to_account = a.id and x.cancelled_at is null),0) as transfer_in,
  coalesce((select sum(amount) from public.transfers x where x.from_account = a.id and x.cancelled_at is null),0) as transfer_out) s;

-- ===== Hak akses (RLS) =====
revoke all on all tables in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon;
grant execute on function public.app_role(), public.decide_transaction(uuid,text,text), public.cancel_transaction(uuid,text),
  public.create_transfer(uuid,uuid,numeric,date,text), public.close_period(date,date), public.balances_asof(date) to authenticated;
grant select on public.roles, public.profiles, public.organization_settings, public.accounts, public.events, public.financial_periods,
  public.transactions, public.transfers, public.approvals, public.transaction_attachments, public.audit_logs, public.account_balances to authenticated;
grant insert, update on public.accounts, public.events, public.transactions to authenticated;
grant insert on public.transaction_attachments, public.legacy_import_log to authenticated;
grant select on public.legacy_import_log to authenticated;
grant update (role_code, active, full_name) on public.profiles to authenticated;
grant update (org_name, approval_threshold, period_length_months, updated_by) on public.organization_settings to authenticated;

do $$ declare t text; begin
  foreach t in array array['roles','profiles','organization_settings','accounts','events','financial_periods','transactions','transfers','approvals','transaction_attachments','audit_logs','legacy_import_log'] loop
    execute format('alter table public.%I enable row level security', t); end loop; end $$;

create policy roles_r  on public.roles  for select to authenticated using (public.app_role() is not null);
create policy prof_r   on public.profiles for select to authenticated using (id = auth.uid() or public.app_role() in ('admin','ketua','auditor'));
create policy prof_u   on public.profiles for update to authenticated using (public.app_role() = 'admin') with check (public.app_role() = 'admin');
create policy org_r    on public.organization_settings for select to authenticated using (public.app_role() is not null);
create policy org_u    on public.organization_settings for update to authenticated using (public.app_role() = 'admin') with check (public.app_role() = 'admin');
create policy acc_r    on public.accounts for select to authenticated using (public.app_role() is not null);
create policy acc_w    on public.accounts for insert to authenticated with check (public.app_role() in ('admin','bendahara'));
create policy acc_u    on public.accounts for update to authenticated using (public.app_role() in ('admin','bendahara')) with check (public.app_role() in ('admin','bendahara'));
create policy evt_r    on public.events for select to authenticated using (public.app_role() is not null);
create policy evt_w    on public.events for insert to authenticated with check (public.app_role() in ('admin','bendahara'));
create policy evt_u    on public.events for update to authenticated using (public.app_role() in ('admin','bendahara')) with check (public.app_role() in ('admin','bendahara'));
create policy per_r    on public.financial_periods for select to authenticated using (public.app_role() is not null);
create policy trx_r    on public.transactions for select to authenticated
  using (public.app_role() in ('admin','ketua','bendahara','auditor') or (public.app_role() = 'pengurus' and status = 'approved'));
create policy trx_w    on public.transactions for insert to authenticated with check (public.app_role() in ('admin','bendahara'));
create policy trx_u    on public.transactions for update to authenticated using (public.app_role() in ('admin','bendahara')) with check (public.app_role() in ('admin','bendahara'));
create policy trf_r    on public.transfers for select to authenticated using (public.app_role() in ('admin','ketua','bendahara','auditor'));
create policy apr_r    on public.approvals for select to authenticated using (public.app_role() in ('admin','ketua','bendahara','auditor'));
create policy att_r    on public.transaction_attachments for select to authenticated
  using (exists (select 1 from public.transactions t where t.id = transaction_id));
create policy att_w    on public.transaction_attachments for insert to authenticated with check (public.app_role() in ('admin','bendahara'));
create policy aud_r    on public.audit_logs for select to authenticated using (public.app_role() in ('admin','ketua','auditor'));
create policy leg_r    on public.legacy_import_log for select to authenticated using (public.app_role() in ('admin','bendahara'));
create policy leg_w    on public.legacy_import_log for insert to authenticated with check (public.app_role() in ('admin','bendahara'));

-- ===== Storage: bukti transaksi (privat, 5 MB, gambar/PDF) =====
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('bukti', 'bukti', false, 5242880, array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = 5242880, allowed_mime_types = excluded.allowed_mime_types;
create policy bukti_r on storage.objects for select to authenticated using (bucket_id = 'bukti' and public.app_role() in ('admin','ketua','bendahara','auditor'));
create policy bukti_w on storage.objects for insert to authenticated with check (bucket_id = 'bukti' and public.app_role() in ('admin','bendahara'));
