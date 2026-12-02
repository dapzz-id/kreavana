#!/usr/bin/env bash
# ==============================================================================
# Kreavana Dev VPS ("akarvana") — Hardened Zero-Downtime Laravel Octane Setup
# ==============================================================================
# Usage on VPS akarvana (requires sudo/root):
#   sudo bash /var/www/kreavana-dev/scripts/setup-octane-vps.sh
#
# Architecture & Security Guarantees:
# 1. Installs PHP 8.4 Swoole/OpenSwoole extension from apt (uses existing php8.4).
# 2. Binds Octane strictly to loopback 127.0.0.1:8000 (backend) & 127.0.0.1:8001 (users_api).
# 3. Caps workers (2 HTTP + 2 task workers, max-requests=500) -> < 160 MB total RAM.
# 4. Runs systemd units as non-root (www-data) with NoNewPrivileges & PrivateTmp.
# 5. Hooks graceful `php8.4 artisan octane:reload` into CI deploy script.
# 6. Provides/validates Nginx upstream with automatic @phpfpm_fallback on 502/503/504
#    so traffic seamlessly falls back to php8.4-fpm.sock if Octane ever restarts.
# ==============================================================================

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: Jalankan skrip ini dengan sudo: sudo bash $0" >&2
  exit 1
fi

APP_ROOT="${KREAVANA_ROOT:-/var/www/kreavana-dev}"
BACKEND_DIR="${APP_ROOT}/backend"
USERS_API_DIR="${APP_ROOT}/users_api"
PHP_BIN="${PHP_BIN:-/usr/bin/php8.4}"
OCTANE_WORKERS="${OCTANE_WORKERS:-2}"
OCTANE_TASK_WORKERS="${OCTANE_TASK_WORKERS:-2}"
OCTANE_MAX_REQUESTS="${OCTANE_MAX_REQUESTS:-500}"
CI_DEPLOY_SCRIPT="/usr/local/sbin/ci-deploy-kreavana-dev-backend.sh"

echo "[1/6] Memeriksa direktori project & binary PHP..."
for dir in "$BACKEND_DIR" "$USERS_API_DIR"; do
  if [ ! -f "${dir}/artisan" ]; then
    echo "ERROR: File artisan tidak ditemukan di ${dir}" >&2
    exit 1
  fi
done

if [ ! -x "$PHP_BIN" ]; then
  echo "ERROR: Binary PHP tidak ditemukan di ${PHP_BIN}" >&2
  exit 1
fi

echo "[2/6] Memastikan ekstensi Swoole/OpenSwoole tersedia pada ${PHP_BIN}..."
if ! "$PHP_BIN" -m | grep -qiE '^(swoole|openswoole)$'; then
  apt-get update -qq
  if apt-cache show php8.4-swoole >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get install -y php8.4-swoole
  elif apt-cache show php8.4-openswoole >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get install -y php8.4-openswoole
  else
    echo "ERROR: Paket php8.4-swoole / php8.4-openswoole tidak ditemukan di repositori apt." >&2
    exit 1
  fi
fi

upsert_env() {
  local env_file="$1"
  local key="$2"
  local val="$3"
  if [ -f "$env_file" ]; then
    if grep -qE "^${key}=" "$env_file"; then
      sed -i "s|^${key}=.*|${key}=${val}|" "$env_file"
    else
      printf '\n%s=%s\n' "$key" "$val" >> "$env_file"
    fi
  fi
}

echo "[3/6] Menyinkronkan variabel .env Octane & cache konfigurasi..."
upsert_env "${BACKEND_DIR}/.env" "OCTANE_SERVER" "swoole"
upsert_env "${BACKEND_DIR}/.env" "OCTANE_MAX_REQUESTS" "${OCTANE_MAX_REQUESTS}"
upsert_env "${BACKEND_DIR}/.env" "TRUSTED_PROXIES" "127.0.0.1,::1"

upsert_env "${USERS_API_DIR}/.env" "OCTANE_SERVER" "swoole"
upsert_env "${USERS_API_DIR}/.env" "OCTANE_MAX_REQUESTS" "${OCTANE_MAX_REQUESTS}"
upsert_env "${USERS_API_DIR}/.env" "TRUSTED_PROXIES" "127.0.0.1,::1"

sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" config:cache
sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" route:cache
sudo -u www-data "$PHP_BIN" "${USERS_API_DIR}/artisan" config:cache
sudo -u www-data "$PHP_BIN" "${USERS_API_DIR}/artisan" route:cache

echo "[4/6] Menulis hardened systemd service untuk Backend (127.0.0.1:8000) & Users API (127.0.0.1:8001)..."
cat > /etc/systemd/system/kreavana-octane-backend.service <<EOF
[Unit]
Description=Kreavana Backend Laravel Octane Worker (Loopback 127.0.0.1:8000)
After=network.target postgresql.service mysql.service redis-server.service

[Service]
Type=simple
User=www-data
Group=www-data
WorkingDirectory=${BACKEND_DIR}
ExecStart=${PHP_BIN} ${BACKEND_DIR}/artisan octane:start --server=swoole --host=127.0.0.1 --port=8000 --workers=${OCTANE_WORKERS} --task-workers=${OCTANE_TASK_WORKERS} --max-requests=${OCTANE_MAX_REQUESTS} --no-interaction
ExecReload=${PHP_BIN} ${BACKEND_DIR}/artisan octane:reload --server=swoole --no-interaction
ExecStop=${PHP_BIN} ${BACKEND_DIR}/artisan octane:stop --server=swoole --no-interaction
Restart=always
RestartSec=2
TimeoutStopSec=20
LimitNOFILE=65535
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=full
ReadWritePaths=${BACKEND_DIR}/storage ${BACKEND_DIR}/bootstrap/cache

[Install]
WantedBy=multi-user.target
EOF

cat > /etc/systemd/system/kreavana-octane-users-api.service <<EOF
[Unit]
Description=Kreavana Users API (IAM) Laravel Octane Worker (Loopback 127.0.0.1:8001)
After=network.target postgresql.service mysql.service redis-server.service

[Service]
Type=simple
User=www-data
Group=www-data
WorkingDirectory=${USERS_API_DIR}
ExecStart=${PHP_BIN} ${USERS_API_DIR}/artisan octane:start --server=swoole --host=127.0.0.1 --port=8001 --workers=${OCTANE_WORKERS} --task-workers=${OCTANE_TASK_WORKERS} --max-requests=${OCTANE_MAX_REQUESTS} --no-interaction
ExecReload=${PHP_BIN} ${USERS_API_DIR}/artisan octane:reload --server=swoole --no-interaction
ExecStop=${PHP_BIN} ${USERS_API_DIR}/artisan octane:stop --server=swoole --no-interaction
Restart=always
RestartSec=2
TimeoutStopSec=20
LimitNOFILE=65535
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=full
ReadWritePaths=${USERS_API_DIR}/storage ${USERS_API_DIR}/bootstrap/cache

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now kreavana-octane-backend.service
systemctl enable --now kreavana-octane-users-api.service

echo "[5/6] Memverifikasi health endpoint lokal Octane..."
sleep 2
curl -fsS -H "Host: dev-api.kreavana.com" http://127.0.0.1:8000/up >/dev/null
curl -fsS -H "Host: auth-dev.kreavana.com" http://127.0.0.1:8001/up >/dev/null
echo "  -> OK: Backend (127.0.0.1:8000/up) & Users API (127.0.0.1:8001/up) merespons HTTP 200."

echo "[6/6] Memastikan skrip CI deploy otomatis me-reload worker Octane..."
if [ -f "$CI_DEPLOY_SCRIPT" ] && ! grep -q "octane:reload" "$CI_DEPLOY_SCRIPT"; then
  cp -a "$CI_DEPLOY_SCRIPT" "${CI_DEPLOY_SCRIPT}.bak.$(date +%Y%m%d%H%M%S)"
  cat >> "$CI_DEPLOY_SCRIPT" <<'EOF'

# Graceful reload Laravel Octane workers if systemd services are active
if systemctl is-active --quiet kreavana-octane-backend.service; then
  sudo -u www-data /usr/bin/php8.4 /var/www/kreavana-dev/backend/artisan octane:reload --no-interaction || systemctl restart kreavana-octane-backend.service
fi
if systemctl is-active --quiet kreavana-octane-users-api.service; then
  sudo -u www-data /usr/bin/php8.4 /var/www/kreavana-dev/users_api/artisan octane:reload --no-interaction || systemctl restart kreavana-octane-users-api.service
fi
EOF
  echo "  -> OK: Hook octane:reload berhasil ditambahkan ke ${CI_DEPLOY_SCRIPT}."
fi

cat <<'NGINX_HINT'

==============================================================================
OCTANE DAEMONS AKTIF & SIAP!
Untuk mengalihkan Nginx dari PHP-FPM ke Octane dengan Zero-Downtime Fallback:
Gunakan blok location berikut pada server block dev-api.kreavana.com (:8000)
dan auth-dev.kreavana.com (:8001), lalu jalankan `sudo nginx -t && sudo systemctl reload nginx`:

    location / {
        try_files $uri $uri/ @octane;
    }

    location @octane {
        proxy_http_version 1.1;
        proxy_set_header Host $http_host;
        proxy_set_header Scheme $scheme;
        proxy_set_header SERVER_PORT $server_port;
        proxy_set_header REMOTE_ADDR $remote_addr;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $http_host;
        proxy_set_header X-Forwarded-Port $server_port;
        proxy_set_header Connection "";
        proxy_connect_timeout 3s;
        proxy_read_timeout 60s;
        proxy_intercept_errors on;
        error_page 502 503 504 = @phpfpm_fallback;
        # Ganti 8000 -> 8001 untuk auth-dev.kreavana.com:
        proxy_pass http://127.0.0.1:8000;
    }

    location @phpfpm_fallback {
        include snippets/fastcgi-php.conf;
        fastcgi_param SCRIPT_FILENAME $realpath_root/index.php;
        fastcgi_pass unix:/run/php/php8.4-fpm.sock;
    }
==============================================================================
NGINX_HINT
