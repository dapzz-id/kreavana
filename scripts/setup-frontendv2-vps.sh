#!/usr/bin/env bash
# ==============================================================================
# Kreavana Dev V2 ("akarvana") — Hardened Next.js Standalone & Symlink Setup
# ==============================================================================
# Usage on VPS akarvana (requires sudo/root):
#   sudo bash /var/www/kreavana-dev/scripts/setup-frontendv2-vps.sh
#
# Architecture & Security Guarantees:
# 1. Dedicated runtime root (/var/www/kreavana-dev-v2) separate from monorepo git tree:
#    - /var/www/kreavana-dev-v2/source -> /var/www/kreavana-dev/frontendv2
#    - /var/www/kreavana-dev-v2/app    -> /var/www/kreavana-dev-v2/releases/<id>
# 2. Runs Next.js standalone on loopback 127.0.0.1:3002 as www-data with
#    NoNewPrivileges=true, PrivateTmp=true, ProtectHome=true, ProtectSystem=full.
# 3. Ensures global Node.js (>=20) binary accessible to www-data outside /root or /home.
# 4. Creates least-privilege root reload helper + sudoers rule validated by visudo.
# 5. Appends dev-v2.kreavana.com to backend .env CORS/Turnstile lists if missing.
# ==============================================================================

set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: Jalankan skrip ini dengan sudo: sudo bash $0" >&2
  exit 1
fi

MONOREPO_ROOT="${KREAVANA_ROOT:-/var/www/kreavana-dev}"
BACKEND_DIR="${BACKEND_DIR:-${MONOREPO_ROOT}/backend}"
SOURCE_DIR="${MONOREPO_ROOT}/frontendv2"
V2_ROOT="${V2_ROOT:-/var/www/kreavana-dev-v2}"
RELEASES_DIR="${V2_ROOT}/releases"
APP_LINK="${V2_ROOT}/app"
SOURCE_LINK="${V2_ROOT}/source"
STAGE_BOOTSTRAP="/var/www/kreavana-dev-build/kreavana_frontendv2_bootstrap.tar.gz"
PORT="${FRONTENDV2_PORT:-3002}"
if [ -z "${DEPLOY_USER:-}" ]; then
  for _path in "${MONOREPO_ROOT}" "${MONOREPO_ROOT}/backend"; do
    _cand="$(stat -c '%U' "${_path}" 2>/dev/null || true)"
    if [ -n "${_cand}" ] && [ "${_cand}" != "UNKNOWN" ] && id -u "${_cand}" >/dev/null 2>&1; then
      DEPLOY_USER="${_cand}"
      break
    fi
  done
fi
if [ -z "${DEPLOY_USER:-}" ] || [ "${DEPLOY_USER}" = "UNKNOWN" ] || ! id -u "${DEPLOY_USER}" >/dev/null 2>&1; then
  DEPLOY_USER="root"
fi

if [ ! -f "${SOURCE_DIR}/package.json" ]; then
  echo "ERROR: Direktori ${SOURCE_DIR} tidak ditemukan. Pastikan ${MONOREPO_ROOT} sudah pull main terbaru." >&2
  exit 1
fi

echo "[1/6] Memastikan binary Node.js (>=20) tersedia secara global untuk www-data..."
NODE_BIN=""
for candidate in \
  /usr/local/bin/node \
  /usr/bin/node \
  "$(command -v node 2>/dev/null || true)" \
  $(ls -d /root/.nvm/versions/node/*/bin/node /home/*/.nvm/versions/node/*/bin/node 2>/dev/null | sort -V -r || true); do
  if [ -n "$candidate" ] && [ -x "$candidate" ]; then
    major="$("$candidate" -p "process.versions.node.split('.')[0]" 2>/dev/null || echo 0)"
    if [ "${major:-0}" -ge 20 ]; then
      NODE_BIN="$candidate"
      break
    fi
  fi
done

if [ -z "$NODE_BIN" ]; then
  echo "ERROR: Node.js >= 20 tidak ditemukan di VPS. Install Node.js terlebih dahulu." >&2
  exit 1
fi

if [[ "$NODE_BIN" == /root/* || "$NODE_BIN" == /home/* ]]; then
  NODE_PREFIX="$(dirname "$(dirname "$(readlink -f "$NODE_BIN")")")"
  echo "  -> Menyalin Node.js dari ${NODE_PREFIX} ke /usr/local agar dapat diakses www-data..."
  for sub in bin lib include share; do
    if [ -d "${NODE_PREFIX}/${sub}" ]; then
      cp -a "${NODE_PREFIX}/${sub}/." "/usr/local/${sub}/"
    fi
  done
  NODE_BIN="/usr/local/bin/node"
fi

NPM_BIN="$(dirname "$NODE_BIN")/npm"
if [ ! -x "$NPM_BIN" ]; then
  NPM_BIN="$(command -v npm 2>/dev/null || true)"
fi
echo "  -> Node aktif: ${NODE_BIN} ($("$NODE_BIN" -v))"

echo "[2/6] Menyiapkan direktori ${V2_ROOT}, symlink source, & .env runtime..."
mkdir -p "${RELEASES_DIR}"
ln -sfn "${SOURCE_DIR}" "${SOURCE_LINK}"

if [ ! -f "${V2_ROOT}/.env" ]; then
  cat > "${V2_ROOT}/.env" <<EOF
NODE_ENV=production
HOSTNAME=127.0.0.1
PORT=${PORT}
API_BASE_URL=http://127.0.0.1:8000/api
BACKEND_REFRESH_COOKIE_NAME=refresh_token
EOF
  echo "  -> Dibuat ${V2_ROOT}/.env default (loopback API http://127.0.0.1:8000/api)."
fi

chown "${DEPLOY_USER}:www-data" "${V2_ROOT}" "${RELEASES_DIR}"
chmod 2775 "${V2_ROOT}" "${RELEASES_DIR}"
chown "${DEPLOY_USER}:www-data" "${V2_ROOT}/.env"
chmod 0640 "${V2_ROOT}/.env"

echo "[3/6] Menyiapkan release awal & atomic symlink ${APP_LINK}..."
if [ ! -f "${APP_LINK}/server.js" ]; then
  if [ -f "${STAGE_BOOTSTRAP}" ]; then
    NEW_REL="${RELEASES_DIR}/bootstrap_$(date +%Y%m%d%H%M%S)"
    mkdir -p "${NEW_REL}"
    tar --no-same-owner -xzf "${STAGE_BOOTSTRAP}" -C "${NEW_REL}"
    rm -f "${STAGE_BOOTSTRAP}"
    echo "  -> Diekstrak dari bootstrap CI archive ke ${NEW_REL}."
  else
    if [ -z "$NPM_BIN" ] || [ ! -x "$NPM_BIN" ]; then
      echo "ERROR: Binary npm tidak ditemukan dan ${STAGE_BOOTSTRAP} belum tersedia." >&2
      exit 1
    fi
    NEW_REL="${RELEASES_DIR}/initial_$(date +%Y%m%d%H%M%S)"
    mkdir -p "${NEW_REL}"
    echo "  -> Menjalankan build awal Next.js standalone dari ${SOURCE_LINK}..."
    (
      cd "${SOURCE_LINK}"
      export PATH="$(dirname "$NODE_BIN"):$PATH"
      export NEXT_TELEMETRY_DISABLED=1
      export NEXT_PUBLIC_TURNSTILE_SITE_KEY="${NEXT_PUBLIC_TURNSTILE_SITE_KEY:-0x4AAAAAAERm2QqH2DGFxFS_}"
      "$NPM_BIN" ci
      "$NPM_BIN" run build
      test -f .next/standalone/server.js
      cp -a .next/standalone/. "${NEW_REL}/"
      cp -a public "${NEW_REL}/public"
      mkdir -p "${NEW_REL}/.next"
      cp -a .next/static "${NEW_REL}/.next/static"
    )
    echo "  -> Build awal selesai di ${NEW_REL}."
  fi

  ln -sfn "${NEW_REL}" "${V2_ROOT}/app_next"
  mv -Tf "${V2_ROOT}/app_next" "${APP_LINK}"
else
  echo "  -> Release aktif sudah ada di $(readlink -f "${APP_LINK}")."
fi

chown -R "${DEPLOY_USER}:www-data" "${RELEASES_DIR}"
chmod -R g+rX "${RELEASES_DIR}"

echo "[4/6] Membuat helper reload least-privilege & sudoers..."
cat > /usr/local/sbin/reload-kreavana-frontendv2.sh <<EOF
#!/usr/bin/env bash
set -euo pipefail
systemctl restart kreavana-frontendv2.service
for _i in \$(seq 1 15); do
  if curl -fsS -o /dev/null "http://127.0.0.1:${PORT}/"; then
    echo "kreavana-frontendv2 healthy on 127.0.0.1:${PORT}"
    exit 0
  fi
  sleep 1
done
echo "ERROR: kreavana-frontendv2 gagal merespons di 127.0.0.1:${PORT}." >&2
journalctl -u kreavana-frontendv2.service -n 30 --no-pager >&2 || true
exit 1
EOF
chown root:root /usr/local/sbin/reload-kreavana-frontendv2.sh
chmod 0750 /usr/local/sbin/reload-kreavana-frontendv2.sh

if [ "${DEPLOY_USER}" != "root" ]; then
  SUDOERS_FILE="/etc/sudoers.d/kreavana-frontendv2"
  TMP_SUDOERS="$(mktemp)"
  printf '%s ALL=(root) NOPASSWD: /usr/local/sbin/reload-kreavana-frontendv2.sh\n' "${DEPLOY_USER}" > "${TMP_SUDOERS}"
  chmod 0440 "${TMP_SUDOERS}"
  visudo -cf "${TMP_SUDOERS}"
  mv -f "${TMP_SUDOERS}" "${SUDOERS_FILE}"
  chown root:root "${SUDOERS_FILE}"
  chmod 0440 "${SUDOERS_FILE}"
  echo "  -> Aturan sudoers divalidasi untuk user deploy '${DEPLOY_USER}'."
fi

echo "[5/6] Menulis & mengaktifkan systemd service kreavana-frontendv2.service..."
cat > /etc/systemd/system/kreavana-frontendv2.service <<EOF
[Unit]
Description=Kreavana Frontend V2 Next.js Standalone (Loopback 127.0.0.1:${PORT})
After=network.target

[Service]
Type=simple
User=www-data
Group=www-data
WorkingDirectory=${APP_LINK}
EnvironmentFile=${V2_ROOT}/.env
ExecStart=${NODE_BIN} ${APP_LINK}/server.js
Restart=always
RestartSec=2
TimeoutStopSec=15
LimitNOFILE=65535
NoNewPrivileges=true
PrivateTmp=true
ProtectHome=true
ProtectSystem=full
ReadWritePaths=${V2_ROOT}

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable kreavana-frontendv2.service
/usr/local/sbin/reload-kreavana-frontendv2.sh

echo "[6/6] Menyinkronkan dev-v2.kreavana.com di ${BACKEND_DIR}/.env..."
if [ -f "${BACKEND_DIR}/.env" ]; then
  ENV_CHANGED="$(python3 - "${BACKEND_DIR}/.env" <<'PY'
import pathlib, sys

env_path = pathlib.Path(sys.argv[1])
lines = env_path.read_text(encoding="utf-8").splitlines(keepends=True)
changed = False

def append_item(line: str, key: str, item: str, match_domain: str) -> tuple[str, bool]:
    prefix = f"{key}="
    if not line.startswith(prefix):
        return line, False
    eol = "\r\n" if line.endswith("\r\n") else ("\n" if line.endswith("\n") else "")
    body = line[len(prefix):].rstrip("\r\n")
    if match_domain in body:
        return line, False
    new_body = f"{body},{item}" if body.strip() else item
    return f"{prefix}{new_body}{eol}", True

out = []
for raw_line in lines:
    line, c1 = append_item(raw_line, "CORS_ALLOWED_ORIGINS", "https://dev-v2.kreavana.com", "dev-v2.kreavana.com")
    line, c2 = append_item(line, "TURNSTILE_ALLOWED_HOSTNAMES", "dev-v2.kreavana.com", "dev-v2.kreavana.com")
    if c1 or c2:
        changed = True
    out.append(line)

if changed:
    env_path.write_text("".join(out), encoding="utf-8")
print("1" if changed else "0")
PY
)"

  if [ "${ENV_CHANGED}" = "1" ]; then
    echo "  -> CORS_ALLOWED_ORIGINS / TURNSTILE_ALLOWED_HOSTNAMES diperbarui dengan dev-v2.kreavana.com."
    chgrp www-data "${BACKEND_DIR}/.env" || true
    chmod 0640 "${BACKEND_DIR}/.env" || true
    PHP_BIN="/usr/bin/php8.4"
    if [ ! -x "$PHP_BIN" ]; then
      PHP_BIN="$(command -v php || true)"
    fi
    if [ -n "$PHP_BIN" ] && [ -f "${BACKEND_DIR}/artisan" ]; then
      sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" config:cache --no-interaction
      if systemctl is-active --quiet kreavana-octane-backend.service; then
        sudo -u www-data "$PHP_BIN" "${BACKEND_DIR}/artisan" octane:reload --no-interaction || systemctl restart kreavana-octane-backend.service
      fi
    fi
  fi
fi

echo ""
echo "=============================================================================="
echo "SETUP KREAVANA FRONTEND V2 SELESAI!"
echo "  - Service  : kreavana-frontendv2.service (127.0.0.1:${PORT})"
echo "  - Symlink  : ${APP_LINK} -> $(readlink -f "${APP_LINK}")"
echo "  - Source   : ${SOURCE_LINK} -> $(readlink -f "${SOURCE_LINK}")"
echo "  - Deploy   : otomatis dari GitHub Actions tiap push ke main (frontendv2/)"
echo "=============================================================================="
