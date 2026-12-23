# Resep e-Rapor SMA di Debian/Linux (Docker)

Paket ini HANYA resep: Dockerfile + docker-compose. Aplikasi e-Rapor TIDAK
disertakan dan tidak boleh disebarluaskan ulang. Tiap sekolah mengunduh Full
Installer resmi dari portal Direktorat SMA sendiri:
https://sma.kemendikdasmen.go.id/erapor
(Full Installer e-Rapor SMA versi terbaru ada di halaman itu, beserta updater
 dan dokumentasi/panduan resminya.)

## Langkah
1. Unduh Full Installer e-Rapor SMA resmi dari
   https://sma.kemendikdasmen.go.id/erapor lalu ekstrak isinya (innoextract di Linux).
2. Salin folder `wwwroot` hasil ekstrak ke folder ini (sejajar Dockerfile).
3. Ambil dump database awal dari folder `temp` installer.
4. Isi POSTGRES_PASSWORD di berkas `.env` (jangan di docker-compose.yml,
   supaya password tidak ikut ter-commit) dengan password database dari
   berkas konfigurasi bawaan installer.
5. `docker compose up -d --build`
6. Buat database dan impor dump awal:
   `docker exec -i erapor-db psql -U postgres -c "CREATE DATABASE db_neweraporsma;"`
   `docker exec -i erapor-db psql -U postgres db_neweraporsma < dump-awal.sql`
7. Izin folder yang ditulis aplikasi:
   `chown -R www-data:www-data wwwroot/writable wwwroot/public/restore wwwroot/public/restoresp wwwroot/public/tempup wwwroot/public/uploads wwwroot/public/excel wwwroot/public/pdf wwwroot/public/bcfile`
8. Nginx host: root ke `wwwroot/public`, port 8239, fastcgi ke 127.0.0.1:9001,
   client_max_body_size 512M, fastcgi timeout 1800s.
   Di belakang tunnel HTTPS, teruskan header X-Forwarded-Proto ke PHP
   (fastcgi_param HTTPS) supaya login tidak berputar (mixed content).
9. Buka http://IP-server:8239, login administrator, GANTI password bawaan,
   lalu restore backup PER SEMESTER dari e-Rapor lama, urut terlama ke terbaru,
   lewat jaringan lokal. Backup semua data ukuran besar pernah gagal direstore
   tanpa keterangan; jalur per semester terbukti berhasil.
10. Jangan buka port 8239/54945 langsung ke internet. Akses luar lewat
    Cloudflare Tunnel atau VPN. Firewall izinkan 8239 dari LAN sekolah saja.

Catatan: image php:8.2-fpm biasa tidak jalan di sebagian prosesor lama,
wajib varian -bookworm seperti di Dockerfile ini.

## Cara cepat (skrip otomatis)
Unduh Full Installer resmi, lalu:
`bash pasang.sh /path/ke/Installer-eRapor.exe`
Skrip mengekstrak installer, menyalin wwwroot + dump awal, mengisi password
database dari konfigurasi installer, build + menyalakan container, membuat
database, mengatur izin folder, menulis konfigurasi nginx, dan menguji login.
Database yang sudah ada tidak ditimpa dan folder unggahan lama dipertahankan,
aman dijalankan ulang. Password database disimpan skrip di `.env`.
