-- Data wajah bersama untuk prototipe Dompet Wajah Santri (dompet-wajah-santri.html).
-- Diterapkan ke proyek Supabase "Website science" (ref rxfmwgubbmwlyxeefbdk) sebagai migrasi
-- "siima_wajah_bersama". File ini sebagai catatan/cadangan.
--
-- Prinsip privasi:
-- * Yang disimpan hanya templat wajah (descriptor 128 angka dari face-api.js, rata-rata 3 sampel)
--   plus nama, NIS/NIP, kelas, asrama. TIDAK ada foto, PIN, saldo, atau riwayat.
-- * Tabel tertutup total untuk publik (RLS aktif tanpa policy + semua hak dicabut).
--   Akses hanya lewat 4 fungsi di bawah:
--     siima_wajah_daftar()            -> daftar orang yang punya wajah terdaftar, TANPA descriptor
--     siima_wajah_cocokkan(descriptor)-> pencocokan di server; hanya mengembalikan id + jarak
--                                        bila cocok (jarak < 0,5). Descriptor tidak pernah dikirim balik.
--     siima_wajah_simpan(...)         -> mendaftarkan wajah; butuh "kunci" rahasia acak dari perangkat pendaftar
--     siima_wajah_hapus(id, kunci)    -> hanya perangkat pendaftar (pemegang kunci) yang bisa menghapus
-- * Kunci disimpan sebagai hash SHA-256, bukan teks asli.
-- * Data otomatis dihapus setelah 90 hari. Maks. 30 pendaftaran per 10 menit dan 500 wajah total.

create table if not exists public.siima_wajah (
  id          uuid primary key default gen_random_uuid(),
  peran       text not null check (peran in ('santri','ustadz')),
  nis         text not null unique check (char_length(btrim(nis)) between 1 and 30),
  nama        text not null check (char_length(btrim(nama)) between 1 and 80),
  kelas       text not null default '-' check (char_length(kelas) <= 80),
  asrama      text not null default '-' check (char_length(asrama) <= 80),
  descriptor  real[] not null check (array_length(descriptor, 1) = 128 and array_ndims(descriptor) = 1),
  kunci_hash  text not null check (char_length(kunci_hash) = 64),
  dibuat      timestamptz not null default now()
);
alter table public.siima_wajah enable row level security;
revoke all on public.siima_wajah from public, anon, authenticated;

create or replace function public.siima_wajah_daftar()
returns table (id uuid, peran text, nis text, nama text, kelas text, asrama text, dibuat timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.siima_wajah w where w.dibuat < now() - interval '90 days';
  return query select w.id, w.peran, w.nis, w.nama, w.kelas, w.asrama, w.dibuat
    from public.siima_wajah w order by w.dibuat;
end $$;

create or replace function public.siima_wajah_cocokkan(q real[])
returns table (id uuid, jarak real)
language plpgsql stable security definer set search_path = '' as $$
begin
  if q is null or array_length(q, 1) is distinct from 128 then
    raise exception 'Descriptor harus 128 angka' using errcode = '22023';
  end if;
  return query
    select x.id, x.jarak from (
      select w.id, sqrt(sum((u.a - u.b) * (u.a - u.b)))::real as jarak
      from public.siima_wajah w
      cross join lateral unnest(w.descriptor, q) as u(a, b)
      where w.dibuat >= now() - interval '90 days'
      group by w.id
    ) x
    where x.jarak < 0.5
    order by x.jarak
    limit 1;
end $$;

create or replace function public.siima_wajah_simpan(
  p_peran text, p_nis text, p_nama text, p_kelas text, p_asrama text, p_descriptor real[], p_kunci text)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare n int; h text; v real; rid uuid; ada public.siima_wajah%rowtype;
begin
  if p_kunci is null or char_length(p_kunci) < 32 or char_length(p_kunci) > 128 then
    raise exception 'Kunci perangkat tidak valid' using errcode = '22023';
  end if;
  if p_descriptor is null or array_length(p_descriptor, 1) is distinct from 128 then
    raise exception 'Descriptor harus 128 angka' using errcode = '22023';
  end if;
  foreach v in array p_descriptor loop
    if v is null or v = 'NaN'::real or abs(v) > 2 then
      raise exception 'Descriptor tidak valid' using errcode = '22023';
    end if;
  end loop;
  h := encode(extensions.digest(p_kunci, 'sha256'), 'hex');
  delete from public.siima_wajah w where w.dibuat < now() - interval '90 days';

  select * into ada from public.siima_wajah w where w.nis = btrim(p_nis);
  if found then
    if ada.kunci_hash <> h then
      raise exception 'NIS/NIP ini sudah terdaftar dengan wajah dari perangkat lain' using errcode = 'P0001';
    end if;
    update public.siima_wajah w set peran = p_peran, nama = btrim(p_nama), kelas = coalesce(nullif(btrim(p_kelas), ''), '-'),
      asrama = coalesce(nullif(btrim(p_asrama), ''), '-'), descriptor = p_descriptor, dibuat = now()
      where w.id = ada.id;
    return ada.id;
  end if;

  select count(*) into n from public.siima_wajah w where w.dibuat > now() - interval '10 minutes';
  if n >= 30 then
    raise exception 'Terlalu banyak pendaftaran, coba lagi beberapa menit lagi' using errcode = 'P0001';
  end if;
  select count(*) into n from public.siima_wajah;
  if n >= 500 then
    raise exception 'Kapasitas data wajah prototipe penuh' using errcode = 'P0001';
  end if;
  insert into public.siima_wajah (peran, nis, nama, kelas, asrama, descriptor, kunci_hash)
    values (p_peran, btrim(p_nis), btrim(p_nama), coalesce(nullif(btrim(p_kelas), ''), '-'),
            coalesce(nullif(btrim(p_asrama), ''), '-'), p_descriptor, h)
    returning siima_wajah.id into rid;
  return rid;
end $$;

create or replace function public.siima_wajah_hapus(p_id uuid, p_kunci text)
returns boolean
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  delete from public.siima_wajah w
    where w.id = p_id and w.kunci_hash = encode(extensions.digest(coalesce(p_kunci, ''), 'sha256'), 'hex');
  get diagnostics n = row_count;
  return n > 0;
end $$;

revoke all on function public.siima_wajah_daftar() from public;
revoke all on function public.siima_wajah_cocokkan(real[]) from public;
revoke all on function public.siima_wajah_simpan(text, text, text, text, text, real[], text) from public;
revoke all on function public.siima_wajah_hapus(uuid, text) from public;
grant execute on function public.siima_wajah_daftar() to anon, authenticated;
grant execute on function public.siima_wajah_cocokkan(real[]) to anon, authenticated;
grant execute on function public.siima_wajah_simpan(text, text, text, text, text, real[], text) to anon, authenticated;
grant execute on function public.siima_wajah_hapus(uuid, text) to anon, authenticated;
