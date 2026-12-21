-- Data bersama prototipe Dompet Wajah Santri: akun, saldo, absensi, jadwal, transaksi, akun wali/pengelola.
-- Diterapkan ke proyek Supabase "Website science" (ref rxfmwgubbmwlyxeefbdk) sebagai migrasi
-- "siima_data_bersama". File ini sebagai catatan/cadangan.
--
-- Satu dokumen JSON (baris id=1) dengan nomor versi. Peramban menggabungkan perubahan per catatan
-- (stempel waktu "u" + daftar hapus "mati"), lalu menyimpan dengan cek versi (compare-and-swap)
-- supaya perubahan dari dua perangkat tidak saling menimpa.
-- Templat wajah, foto wajah, dan descriptor TIDAK ada di sini (lihat siima-wajah.sql).
-- Cadangan otomatis: salinan lama masuk siima_data_riwayat paling sering tiap 30 menit (50 terakhir disimpan),
-- untuk memulihkan bila data dihapus pengunjung.

create table if not exists public.siima_data (
  id      smallint primary key default 1 check (id = 1),
  data    jsonb not null check (jsonb_typeof(data) = 'object'),
  versi   bigint not null default 1,
  diubah  timestamptz not null default now()
);
create table if not exists public.siima_data_riwayat (
  id        bigint generated always as identity primary key,
  versi     bigint not null,
  data      jsonb not null,
  disimpan  timestamptz not null default now()
);
alter table public.siima_data enable row level security;
alter table public.siima_data_riwayat enable row level security;
revoke all on public.siima_data, public.siima_data_riwayat from public, anon, authenticated;

-- Ambil data. Bila p_versi sama dengan versi server, hanya versi yang dikirim (hemat kuota).
create or replace function public.siima_data_ambil(p_versi bigint default null)
returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select case when d.versi = p_versi then jsonb_build_object('versi', d.versi)
                 else jsonb_build_object('versi', d.versi, 'data', d.data) end
       from public.siima_data d where d.id = 1),
    jsonb_build_object('versi', 0));
$$;

-- Simpan bila p_versi = versi server. Bila tidak, kembalikan data terbaru agar peramban menggabungkan lalu mencoba lagi.
create or replace function public.siima_data_simpan(p_data jsonb, p_versi bigint)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare d public.siima_data%rowtype;
begin
  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    raise exception 'Data tidak valid' using errcode = '22023';
  end if;
  if octet_length(p_data::text) > 3000000 then
    raise exception 'Data terlalu besar (maks. 3 MB)' using errcode = '22023';
  end if;
  select * into d from public.siima_data where id = 1 for update;
  if not found then
    if coalesce(p_versi, 0) <> 0 then
      return jsonb_build_object('ok', false, 'versi', 0);
    end if;
    insert into public.siima_data (id, data, versi) values (1, p_data, 1);
    return jsonb_build_object('ok', true, 'versi', 1);
  end if;
  if d.versi <> p_versi then
    return jsonb_build_object('ok', false, 'versi', d.versi, 'data', d.data);
  end if;
  if not exists (select 1 from public.siima_data_riwayat r where r.disimpan > now() - interval '30 minutes') then
    insert into public.siima_data_riwayat (versi, data) values (d.versi, d.data);
    delete from public.siima_data_riwayat r where r.id not in
      (select r2.id from public.siima_data_riwayat r2 order by r2.id desc limit 50);
  end if;
  update public.siima_data set data = p_data, versi = d.versi + 1, diubah = now() where id = 1;
  return jsonb_build_object('ok', true, 'versi', d.versi + 1);
end $$;

revoke all on function public.siima_data_ambil(bigint) from public;
revoke all on function public.siima_data_simpan(jsonb, bigint) from public;
grant execute on function public.siima_data_ambil(bigint) to anon, authenticated;
grant execute on function public.siima_data_simpan(jsonb, bigint) to anon, authenticated;
