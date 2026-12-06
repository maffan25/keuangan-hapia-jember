-- Migrasi data localStorage v3.x -> database. Atomik (semua atau tidak sama sekali) dan idempoten
-- (menjalankan ulang tidak menggandakan data: kunci legacy_source + legacy_id).
create function public.import_legacy(p_source text, p_account uuid, p_events jsonb, p_trx jsonb, p_failed int default 0) returns jsonb
language plpgsql security definer set search_path = public as $$
declare ev_n int := jsonb_array_length(p_events); tr_n int := jsonb_array_length(p_trx); ev_in int; tr_in int; r jsonb;
begin
  if public.app_role() not in ('admin','bendahara') then raise exception 'Tidak berwenang'; end if;
  if p_source !~ '^[0-9a-f-]{8,40}$' then raise exception 'Sumber tidak valid'; end if;
  if ev_n > 5000 or tr_n > 50000 then raise exception 'Data terlalu banyak'; end if;
  if not exists (select 1 from public.accounts where id = p_account and is_active) then raise exception 'Kas tujuan tidak valid'; end if;

  insert into public.events (name, event_date, description, budget, status, legacy_source, legacy_id)
  select x.name, x.event_date, coalesce(x.description,''), coalesce(x.budget,0), 'active', p_source, x.legacy_id
  from jsonb_to_recordset(p_events) as x(legacy_id bigint, name text, event_date date, description text, budget numeric)
  on conflict (legacy_source, legacy_id) where legacy_id is not null do nothing;
  get diagnostics ev_in = row_count;

  insert into public.transactions (trx_date, type, amount, category, description, event_id, account_id, status, legacy_source, legacy_id)
  select x.trx_date, x.type, x.amount, x.category, coalesce(x.description,''), e.id, p_account, 'draft', p_source, x.legacy_id
  from jsonb_to_recordset(p_trx) as x(legacy_id bigint, trx_date date, type public.trx_type, amount numeric, category text, description text, event_legacy bigint)
  left join public.events e on e.legacy_source = p_source and e.legacy_id = x.event_legacy
  on conflict (legacy_source, legacy_id) where legacy_id is not null do nothing;
  get diagnostics tr_in = row_count;

  -- data historis sudah sah: langsung disetujui, tanpa alur persetujuan baru
  perform set_config('app.rpc','1',true);
  update public.transactions set status = 'approved' where legacy_source = p_source and status = 'draft';
  perform set_config('app.rpc','',true);

  r := jsonb_build_object('events_imported', ev_in, 'events_skipped', ev_n - ev_in, 'trx_imported', tr_in, 'trx_skipped', tr_n - tr_in, 'failed_validation', p_failed);
  insert into public.legacy_import_log (source, imported, skipped, failed, report)
  values (p_source, ev_in + tr_in, (ev_n - ev_in) + (tr_n - tr_in), p_failed, r);
  return r;
end $$;
revoke all on function public.import_legacy(text,uuid,jsonb,jsonb,int) from public, anon;
grant execute on function public.import_legacy(text,uuid,jsonb,jsonb,int) to authenticated;
