-- Skema backend siima.scientaz.id. Diterapkan ke proyek Supabase "Website science"
-- (ref rxfmwgubbmwlyxeefbdk) sebagai migrasi "siima_backend". File ini sebagai catatan/cadangan.

create table if not exists public.siima_testimoni (
  id         bigint generated always as identity primary key,
  nama       text check (nama is null or char_length(btrim(nama)) between 1 and 60),
  asal       text check (asal is null or char_length(asal) <= 80),
  rating     smallint not null default 5 check (rating between 1 and 5),
  pesan      text not null check (char_length(btrim(pesan)) between 5 and 600),
  bahasa     text not null default 'id' check (bahasa in ('id','en','ar')),
  status     text not null default 'menunggu' check (status in ('menunggu','disetujui','ditolak')),
  created_at timestamptz not null default now()
);
create index if not exists siima_testimoni_status_idx on public.siima_testimoni (status, created_at desc);
alter table public.siima_testimoni enable row level security;
create policy "siima testimoni disetujui dibaca publik" on public.siima_testimoni
  for select to anon, authenticated using (status = 'disetujui');
create policy "siima testimoni kirim sebagai menunggu" on public.siima_testimoni
  for insert to anon, authenticated with check (status = 'menunggu');
revoke all on public.siima_testimoni from anon, authenticated;
grant select (id, nama, asal, rating, pesan, bahasa, created_at) on public.siima_testimoni to anon, authenticated;
grant insert (nama, asal, rating, pesan, bahasa) on public.siima_testimoni to anon, authenticated;

-- Rem spam: maks. 20 kiriman per 10 menit.
create or replace function public.siima_batas_kiriman()
returns trigger language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  select count(*) into n from public.siima_testimoni where created_at > now() - interval '10 minutes';
  if n >= 20 then
    raise exception 'Terlalu banyak kiriman, coba lagi beberapa menit lagi' using errcode = 'P0001';
  end if;
  return new;
end $$;
revoke all on function public.siima_batas_kiriman() from public, anon, authenticated;
create trigger siima_testimoni_batas before insert on public.siima_testimoni
  for each row execute function public.siima_batas_kiriman();
