#!/usr/bin/env bash
# ==============================================================================
# Kreavana Dev VPS ("akarvana") — Hardened Zero-Downtime Laravel Octane Setup
# ==============================================================================
# Usage on VPS akarvana (requires sudo/root):
#   sudo bash /var/www/kreavana-dev/scripts/setup-octane-vps.sh
#
# Architecture & Security Guarantees:
# 1. Installs PHP 8.4 Swoole/OpenSwoole extension from apt (uses existing php8.4).
# 2. Enforces least-privilege setgid (2775, group www-data) on bootstrap/cache & storage
#    without dirtying git-tracked file modes, preventing tempnam() / log permission errors.
# 3. Binds Octane strictly to loopback 127.0.0.1:8000 (backend) & 127.0.0.1:8001 (users_api).
# 4. Caps workers (2 HTTP + 2 task workers, max-requests=500) -> < 160 MB total RAM.
# 5. Runs systemd units as non-root (www-data) with NoNewPrivileges & PrivateTmp.
# 6. Hooks permission sync + graceful `octane:reload` into CI deploy script.
# ==============================================================================

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: Jalankan skrip ini dengan sudo: sudo bash $0" >&2
  exit 1
fi

APP_ROOT="${KREAVANA_ROOT:-/var/www/kreavana-dev}"
BACKEND_DIR="${BACKEND_DIR:-${APP_ROOT}/backend}"
if [ -z "${USERS_API_DIR:-}" ]; then
  if [ -f "/var/www/kreavana-dev-auth/users_api/artisan" ]; then
    USERS_API_DIR="/var/www/kreavana-dev-auth/users_api"
  else
    USERS_API_DIR="${APP_ROOT}/users_api"
  fi
fi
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
    local orig_owner=""
    orig_owner=$(stat -c '%u:%g' "$env_file" 2>/dev/null || true)
    if grep -qE "^${key}=" "$env_file"; then
      sed -i "s|^${key}=.*|${key}=${val}|" "$env_file"
    else
      printf '\n%s=%s\n' "$key" "$val" >> "$env_file"
    fi
    if [ -n "$orig_owner" ]; then
      chown "${orig_owner%:*}:www-data" "$env_file" 2>/dev/null || chgrp www-data "$env_file" || true
    else
      chgrp www-data "$env_file" || true
    fi
    chmod 0640 "$env_file" 2>/dev/null || chmod g+r "$env_file" || true
  fi
}

ensure_runtime_permissions() {
  local app_dir="$1"

  mkdir -p \
    "${app_dir}/bootstrap/cache" \
    "${app_dir}/storage/logs" \
    "${app_dir}/storage/framework/cache/data" \
    "${app_dir}/storage/framework/sessions" \
    "${app_dir}/storage/framework/testing" \
    "${app_dir}/storage/framework/views" \
    "${app_dir}/storage/app/public" \
    "${app_dir}/storage/app/private"

  # Set group www-data & setgid (2775) so both www-data and root/deploy keep write access
  chgrp -R www-data "${app_dir}/bootstrap/cache" "${app_dir}/storage"
  find "${app_dir}/bootstrap/cache" "${app_dir}/storage" -type d -exec chmod 2775 {} +

  # Ensure runtime cache/log/framework files (excluding git-tracked placeholders/keys) are writable by www-data
  find "${app_dir}/bootstrap/cache" -type f ! -name '.gitignore' ! -name '.gitkeep' \
    -exec chown www-data:www-data {} + -exec chmod 0664 {} +
  find "${app_dir}/storage/logs" "${app_dir}/storage/framework" "${app_dir}/storage/app" \
    -type f ! -name '.gitignore' ! -name '.gitkeep' \
    -exec chgrp www-data {} + -exec chmod ug+rw {} +

  # Keep JWT key files readable by www-data without exposing to world
  for pem in "${app_dir}/storage/"*.pem; do
    if [ -f "$pem" ]; then
      chgrp www-data "$pem" || true
      chmod g+r,o-rwx "$pem" || true
    fi
  done

  if [ -f "${app_dir}/.env" ]; then
    chgrp www-data "${app_dir}/.env" || true
    chmod g+r,o-rwx "${app_dir}/.env" || true
  fi
}

ensure_composer_octane_installed() {
  local app_dir="$1"
  if [ -f "${app_dir}/vendor/laravel/octane/src/Octane.php" ]; then
    return 0
  fi

  echo "  -> Paket laravel/octane belum terpasang di ${app_dir}/vendor; menjalankan composer install..."
  local composer_bin=""
  for candidate in "$(command -v composer 2>/dev/null || true)" /usr/local/bin/composer /usr/bin/composer; do
    if [ -n "$candidate" ] && [ -f "$candidate" ]; then
      composer_bin="$candidate"
      break
    fi
  done

  if [ -z "$composer_bin" ]; then
    echo "ERROR: Binary composer tidak ditemukan di /usr/local/bin/composer maupun /usr/bin/composer." >&2
    exit 1
  fi

  local dir_owner=""
  dir_owner=$(stat -c '%u:%g' "${app_dir}/artisan" 2>/dev/null || true)

  (
    cd "$app_dir"
    HOME=/root COMPOSER_ALLOW_SUPERUSER=1 "$PHP_BIN" "$composer_bin" install \
      --no-dev \
      --no-interaction \
      --prefer-dist \
      --optimize-autoloader \
      --no-scripts
  )

  if [ -n "$dir_owner" ] && [ -d "${app_dir}/vendor" ]; then
    chown -R "$dir_owner" "${app_dir}/vendor" || true
  fi
}

ensure_app_key_present() {
  local app_dir="$1"
  local env_file="${app_dir}/.env"
  if [ ! -f "$env_file" ]; then
    return 0
  fi

  local current_key=""
  current_key=$(grep -E '^APP_KEY=' "$env_file" | tail -n 1 | cut -d= -f2- | tr -d ' "\047\r\n' || true)
  if [ -z "$current_key" ]; then
    echo "  -> APP_KEY kosong/belum diset di ${env_file}; membuat APP_KEY AES-256 baru..."
    if ! grep -qE '^APP_KEY=' "$env_file"; then
      printf '\nAPP_KEY=\n' >> "$env_file"
    fi
    rm -f "${app_dir}/bootstrap/cache/config.php"
    "$PHP_BIN" "${app_dir}/artisan" key:generate --force --no-interaction
    local orig_owner=""
    orig_owner=$(stat -c '%u:%g' "$env_file" 2>/dev/null || true)
    if [ -n "$orig_owner" ]; then
      chown "${orig_owner%:*}:www-data" "$env_file" 2>/dev/null || chgrp www-data "$env_file" || true
    else
      chgrp www-data "$env_file" || true
    fi
    chmod g+r,o-rwx "$env_file" || true
  fi
}

echo "[3/6] Menyinkronkan paket Composer, variabel .env, izin runtime (www-data), & cache konfigurasi..."
ensure_composer_octane_installed "${BACKEND_DIR}"
ensure_composer_octane_installed "${USERS_API_DIR}"

upsert_env "${BACKEND_DIR}/.env" "OCTANE_SERVER" "swoole"
upsert_env "${BACKEND_DIR}/.env" "OCTANE_HTTPS" "true"
upsert_env "${BACKEND_DIR}/.env" "OCTANE_MAX_REQUESTS" "${OCTANE_MAX_REQUESTS}"
upsert_env "${BACKEND_DIR}/.env" "TRUSTED_PROXIES" "127.0.0.1,::1"

upsert_env "${USERS_API_DIR}/.env" "OCTANE_SERVER" "swoole"
upsert_env "${USERS_API_DIR}/.env" "OCTANE_HTTPS" "true"
upsert_env "${USERS_API_DIR}/.env" "OCTANE_MAX_REQUESTS" "${OCTANE_MAX_REQUESTS}"
upsert_env "${USERS_API_DIR}/.env" "TRUSTED_PROXIES" "127.0.0.1,::1"

ensure_runtime_permissions "${BACKEND_DIR}"
ensure_runtime_permissions "${USERS_API_DIR}"

ensure_app_key_present "${BACKEND_DIR}"
ensure_app_key_present "${USERS_API_DIR}"

rm -f "${BACKEND_DIR}/bootstrap/cache/services.php" "${BACKEND_DIR}/bootstrap/cache/packages.php"
rm -f "${USERS_API_DIR}/bootstrap/cache/services.php" "${USERS_API_DIR}/bootstrap/cache/packages.php"

sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" package:discover --ansi --no-interaction
sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" config:cache --no-interaction
sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" route:cache --no-interaction

sudo -u www-data "$PHP_BIN" "${USERS_API_DIR}/artisan" package:discover --ansi --no-interaction
sudo -u www-data "$PHP_BIN" "${USERS_API_DIR}/artisan" config:cache --no-interaction
sudo -u www-data "$PHP_BIN" "${USERS_API_DIR}/artisan" route:cache --no-interaction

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
ExecStartPre=-/bin/rm -f ${BACKEND_DIR}/storage/logs/octane-server-state.json
ExecStart=${PHP_BIN} ${BACKEND_DIR}/artisan octane:start --server=swoole --host=127.0.0.1 --port=8000 --workers=${OCTANE_WORKERS} --task-workers=${OCTANE_TASK_WORKERS} --max-requests=${OCTANE_MAX_REQUESTS} --no-interaction
ExecReload=${PHP_BIN} ${BACKEND_DIR}/artisan octane:reload --server=swoole --no-interaction
ExecStop=-${PHP_BIN} ${BACKEND_DIR}/artisan octane:stop --server=swoole --no-interaction
KillSignal=SIGTERM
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
ExecStartPre=-/bin/rm -f ${USERS_API_DIR}/storage/logs/octane-server-state.json
ExecStart=${PHP_BIN} ${USERS_API_DIR}/artisan octane:start --server=swoole --host=127.0.0.1 --port=8001 --workers=${OCTANE_WORKERS} --task-workers=${OCTANE_TASK_WORKERS} --max-requests=${OCTANE_MAX_REQUESTS} --no-interaction
ExecReload=${PHP_BIN} ${USERS_API_DIR}/artisan octane:reload --server=swoole --no-interaction
ExecStop=-${PHP_BIN} ${USERS_API_DIR}/artisan octane:stop --server=swoole --no-interaction
KillSignal=SIGTERM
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
systemctl enable kreavana-octane-backend.service
systemctl enable kreavana-octane-users-api.service
systemctl restart kreavana-octane-backend.service
systemctl restart kreavana-octane-users-api.service

wait_for_health() {
  local service_unit="$1"
  local host_hdr="$2"
  local url="$3"
  local attempt
  for attempt in $(seq 1 15); do
    if curl -fsS -H "Host: ${host_hdr}" "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  echo "ERROR: ${service_unit} belum merespons di ${url}. Log terakhir:" >&2
  journalctl -u "$service_unit" -n 35 --no-pager >&2 || true
  return 1
}

echo "[5/6] Memverifikasi health endpoint lokal Octane..."
wait_for_health "kreavana-octane-backend.service" "dev-api.kreavana.com" "http://127.0.0.1:8000/up"
wait_for_health "kreavana-octane-users-api.service" "auth-dev.kreavana.com" "http://127.0.0.1:8001/up"
echo "  -> OK: Backend (127.0.0.1:8000/up) & Users API (127.0.0.1:8001/up) merespons HTTP 200."

echo "[6/6] Memastikan skrip CI deploy otomatis menjaga izin www-data & me-reload worker Octane..."
if [ -f "$CI_DEPLOY_SCRIPT" ]; then
  if grep -q "octane:reload" "$CI_DEPLOY_SCRIPT"; then
    # Update path jika sebelumnya menunjuk ke /var/www/kreavana-dev/users_api padahal USERS_API_DIR berbeda
    if [ "$USERS_API_DIR" != "/var/www/kreavana-dev/users_api" ] && grep -q "/var/www/kreavana-dev/users_api" "$CI_DEPLOY_SCRIPT"; then
      sed -i "s|/var/www/kreavana-dev/users_api|${USERS_API_DIR}|g" "$CI_DEPLOY_SCRIPT"
      echo "  -> OK: Path USERS_API di ${CI_DEPLOY_SCRIPT} diperbarui ke ${USERS_API_DIR}."
    fi
  else
    cp -a "$CI_DEPLOY_SCRIPT" "${CI_DEPLOY_SCRIPT}.bak.$(date +%Y%m%d%H%M%S)"
    cat >> "$CI_DEPLOY_SCRIPT" <<EOF

# Keep runtime cache/storage writable by www-data after root artisan cache commands & reload Octane workers
for _dir in ${BACKEND_DIR} ${USERS_API_DIR}; do
  if [ -d "\${_dir}/bootstrap/cache" ] && [ -d "\${_dir}/storage" ]; then
    chgrp -R www-data "\${_dir}/bootstrap/cache" "\${_dir}/storage" || true
    find "\${_dir}/bootstrap/cache" "\${_dir}/storage" -type d -exec chmod 2775 {} + || true
    find "\${_dir}/bootstrap/cache" -type f ! -name '.gitignore' ! -name '.gitkeep' -exec chown www-data:www-data {} + -exec chmod 0664 {} + || true
  fi
done
if systemctl is-active --quiet kreavana-octane-backend.service; then
  sudo -u www-data ${PHP_BIN} ${BACKEND_DIR}/artisan octane:reload --no-interaction || systemctl restart kreavana-octane-backend.service
fi
if systemctl is-active --quiet kreavana-octane-users-api.service; then
  sudo -u www-data ${PHP_BIN} ${USERS_API_DIR}/artisan octane:reload --no-interaction || systemctl restart kreavana-octane-users-api.service
fi
EOF
    echo "  -> OK: Hook izin + octane:reload berhasil ditambahkan ke ${CI_DEPLOY_SCRIPT}."
  fi
fi

echo ""
echo "File konfigurasi Nginx aktif yang terdeteksi:"
grep -rlE "dev-api\.kreavana\.com|auth-dev\.kreavana\.com" /etc/nginx/sites-enabled/ /etc/nginx/conf.d/ 2>/dev/null || echo "  (cek di /etc/nginx/sites-available/)"

cat <<'NGINX_HINT'

==============================================================================
OCTANE DAEMONS AKTIF & SIAP!
Untuk mengalihkan Nginx dari PHP-FPM ke Octane dengan Zero-Downtime Fallback:
Gunakan blok location berikut pada server block dev-api.kreavana.com (:8000)
dan auth-dev.kreavana.com (:8001), lalu jalankan `sudo nginx -t && sudo systemctl reload nginx`:

    location = /index.php {
        try_files /not_exists @octane;
    }

    location / {
        try_files $uri @octane;
    }

    location @octane {
        proxy_http_version 1.1;
        proxy_set_header Host $http_host;
        proxy_set_header Scheme $scheme;
        proxy_set_header SERVER_PORT $server_port;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Forwarded-Host $http_host;
        proxy_set_header X-Forwarded-Port $server_port;
        proxy_set_header Connection "";
        proxy_connect_timeout 3s;
        proxy_read_timeout 60s;
        error_page 502 504 = @phpfpm_fallback;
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
