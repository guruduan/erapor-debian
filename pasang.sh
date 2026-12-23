#!/usr/bin/env bash
# Pasang e-Rapor SMA di Debian/Linux dengan Docker.
# Pemakaian: bash pasang.sh /path/ke/Installer-eRapor.exe
# Aplikasi TIDAK disertakan: installer resmi diunduh sendiri dari portal Direktorat SMA.
set -euo pipefail
cd "$(dirname "$0")"
INSTALLER="${1:-}"
[ -n "$INSTALLER" ] && [ -f "$INSTALLER" ] || { echo "Pemakaian: bash pasang.sh <file installer e-Rapor resmi .exe>"; exit 1; }
command -v docker >/dev/null || { echo "Docker belum terpasang. Pasang dulu: apt install docker.io docker-compose-plugin"; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "Plugin docker compose belum ada. Pasang dulu: apt install docker-compose-plugin"; exit 1; }
command -v nginx >/dev/null || { echo "Nginx belum terpasang. Pasang dulu: apt install nginx, lalu jalankan skrip ini lagi."; exit 1; }
command -v curl >/dev/null || { echo "curl belum terpasang. Pasang dulu: apt install curl"; exit 1; }

echo "== 1. Ekstrak installer =="
if ! command -v innoextract >/dev/null; then
  echo "Memasang innoextract..."
  sudo apt-get update -qq && sudo apt-get install -y innoextract
fi
rm -rf ekstrak && mkdir ekstrak
innoextract -d ekstrak "$INSTALLER" >/dev/null
APP=$(find ekstrak -type d -name wwwroot | head -1)
[ -n "$APP" ] || { echo "Folder wwwroot tidak ditemukan di installer."; exit 1; }
BASE=$(dirname "$APP")
# Jalankan ulang tidak boleh menghapus unggahan/sesi lama di wwwroot.
CADANGAN=""
if [ -d wwwroot ]; then
  CADANGAN=$(mktemp -d)
  for d in writable public/restore public/restoresp public/tempup public/uploads public/excel public/pdf public/bcfile; do
    if [ -d "wwwroot/$d" ]; then
      mkdir -p "$CADANGAN/$(dirname "$d")"
      cp -a "wwwroot/$d" "$CADANGAN/$d"
    fi
  done
fi
rm -rf wwwroot && cp -a "$APP" wwwroot
if [ -n "$CADANGAN" ]; then
  cp -a "$CADANGAN"/. wwwroot/
  rm -rf "$CADANGAN"
fi
DUMP=$(find "$BASE" -name "*.sql" | head -1)
[ -n "$DUMP" ] || { echo "Dump database awal tidak ditemukan."; exit 1; }
cp "$DUMP" dump-awal.sql

echo "== 2. Password database dari konfigurasi installer =="
PASS=$(grep -RhiE "PGPASSWORD=" "$BASE" 2>/dev/null | head -1 | sed -E 's/.*PGPASSWORD=//;s/["'"'"' ]//g')
[ -n "$PASS" ] || { echo "Password database tidak ditemukan di installer, isi manual di berkas .env"; exit 1; }
# Password disimpan di .env (masuk .gitignore), BUKAN di docker-compose.yml
# yang ter-commit, supaya tidak ikut ter-push bila repo di-fork.
# .env lama dipertahankan: password volume database yang sudah jadi tidak
# berubah hanya karena .env diganti.
if [ ! -f .env ]; then
  printf 'POSTGRES_PASSWORD=%s\n' "$PASS" > .env
  chmod 600 .env
fi

echo "== 3. Build dan nyalakan container =="
docker compose up -d --build

echo "== 4. Database =="
for i in $(seq 1 30); do docker exec erapor-db pg_isready -U postgres >/dev/null 2>&1 && break; sleep 2; done
if ! docker exec erapor-db psql -U postgres -tAc "SELECT 1 FROM pg_database WHERE datname='db_neweraporsma'" | grep -q 1; then
  docker exec erapor-db psql -U postgres -c "CREATE DATABASE db_neweraporsma;"
  docker exec -i erapor-db psql -U postgres db_neweraporsma < dump-awal.sql >/dev/null
  echo "Dump awal terimpor."
else
  echo "Database sudah ada, impor dilewati (data lama aman)."
fi

echo "== 5. Izin folder =="
for d in writable public/restore public/restoresp public/tempup public/uploads public/excel public/pdf public/bcfile; do
  mkdir -p "wwwroot/$d"
done
sudo chown -R www-data:www-data wwwroot/writable wwwroot/public/restore wwwroot/public/restoresp \
  wwwroot/public/tempup wwwroot/public/uploads wwwroot/public/excel wwwroot/public/pdf wwwroot/public/bcfile || true

echo "== 6. Nginx =="
  ROOT="$(pwd)/wwwroot/public"
  sudo tee /etc/nginx/sites-available/erapor >/dev/null <<NGINX
map \$http_x_forwarded_proto \$erapor_https { default ""; https on; }
server {
    listen 8239;
    root $ROOT;
    index index.php;
    client_max_body_size 512M;
    location / { try_files \$uri \$uri/ /index.php?\$query_string; }
    location ~ \.php\$ {
        fastcgi_pass 127.0.0.1:9001;
        include fastcgi_params;
        fastcgi_param HTTPS \$erapor_https;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_read_timeout 1800s;
        fastcgi_send_timeout 1800s;
    }
}
NGINX
  sudo ln -sf /etc/nginx/sites-available/erapor /etc/nginx/sites-enabled/erapor
  sudo nginx -t && sudo systemctl reload nginx

echo "== 7. Uji =="
sleep 3
CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8239/ || true)
IP=$(hostname -I | awk '{print $1}')
echo "Halaman login: HTTP $CODE"
if [ "$CODE" != "200" ]; then
  echo "Halaman login belum tampil. Periksa: docker compose ps, docker compose logs erapor-app, dan /var/log/nginx/error.log"
  exit 1
fi
echo "Buka: http://$IP:8239"
echo "Login administrator, GANTI password bawaan, lalu restore backup PER SEMESTER"
echo "dari e-Rapor lama lewat jaringan lokal. Jangan buka port 8239 ke internet;"
echo "akses luar pakai Cloudflare Tunnel/VPN."
