#!/usr/bin/env bash
# Configure tms.codeestack.com and wms.codeestack.com on Contabo/Ubuntu nginx.
#
# Usage (on server as root):
#   bash /var/www/html/deploy/setup-subdomains.sh
#   TMS_SUBDOMAIN_ROOT=/var/www/tms/web WMS_SUBDOMAIN_ROOT=/var/www/wms/web bash setup-subdomains.sh
#   bash setup-subdomains.sh --diagnose   # only show detected paths

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NGINX_AVAILABLE="/etc/nginx/sites-available"
NGINX_ENABLED="/etc/nginx/sites-enabled"
DIAGNOSE_ONLY=false

if [[ "${1:-}" == "--diagnose" ]]; then
  DIAGNOSE_ONLY=true
fi

find_app_root() {
  local app_name="$1"
  local override="${2:-}"
  local candidates=()
  local p dir alias_line

  if [[ -n "$override" && -f "$override/index.html" ]]; then
    echo "$override"
    return 0
  fi

  candidates+=(
    "/var/www/html/${app_name}"
    "/var/www/${app_name}"
    "/var/www/html/${app_name,,}"
    "/usr/share/nginx/html/${app_name}"
  )

  for dir in "${candidates[@]}"; do
    if [[ -f "$dir/index.html" ]]; then
      echo "$dir"
      return 0
    fi
  done

  p=$(find /var/www /opt /home /srv -type f -path "*/${app_name}/index.html" 2>/dev/null | head -1)
  if [[ -n "$p" ]]; then
    dirname "$p"
    return 0
  fi

  alias_line=$(grep -rE "alias\s+.*/${app_name}/?;" /etc/nginx/sites-enabled /etc/nginx/sites-available 2>/dev/null | head -1 || true)
  if [[ -n "$alias_line" ]]; then
    dir=$(echo "$alias_line" | sed -E 's/.*alias\s+([^;]+);.*/\1/' | tr -d ' ' | sed 's/\/$//')
    if [[ -f "$dir/index.html" ]]; then
      echo "$dir"
      return 0
    fi
  fi

  return 1
}

find_tms_subdomain_root() {
  local override="${TMS_SUBDOMAIN_ROOT:-${TMS_ROOT:-}}"
  local dir candidates=()

  if [[ -n "$override" && -f "$override/index.html" ]]; then
    echo "$override"
    return 0
  fi

  candidates+=(
    "/var/www/tms/web"
    "/var/www/tms/frontend"
  )

  for dir in "${candidates[@]}"; do
    if [[ -f "$dir/index.html" ]] && ! grep -q '/TMS/assets' "$dir/index.html"; then
      echo "$dir"
      return 0
    fi
  done

  for dir in "${candidates[@]}"; do
    if [[ -f "$dir/index.html" ]]; then
      echo "$dir"
      return 0
    fi
  done

  find_app_root "TMS" ""
}

find_wms_subdomain_root() {
  local override="${WMS_SUBDOMAIN_ROOT:-${WMS_ROOT:-}}"
  local dir candidates=()

  if [[ -n "$override" && -f "$override/index.html" ]]; then
    echo "$override"
    return 0
  fi

  candidates+=(
    "/var/www/wms/web"
    "/var/www/wms/frontend"
    "/var/www/WMS/web"
  )

  for dir in "${candidates[@]}"; do
    if [[ -f "$dir/index.html" ]] && ! grep -qi '/WMS/assets' "$dir/index.html"; then
      echo "$dir"
      return 0
    fi
  done

  for dir in "${candidates[@]}"; do
    if [[ -f "$dir/index.html" ]]; then
      echo "$dir"
      return 0
    fi
  done

  find_app_root "WMS" ""
}

resolve_nginx_upstream_server() {
  local name="$1"
  local f server

  for f in /etc/nginx/sites-enabled/* /etc/nginx/sites-available/* /etc/nginx/conf.d/*; do
    [[ -f "$f" ]] || continue
    server=$(awk -v n="$name" '
      $1 == "upstream" && $2 == n { found=1; next }
      found && $1 == "server" { gsub(";", "", $2); print $2; exit }
    ' "$f")
    if [[ -n "$server" ]]; then
      echo "$server"
      return 0
    fi
  done
  return 1
}

detect_wms_api_proxy() {
  local override="${WMS_API_PROXY:-}"
  local f pass host port

  if [[ -n "$override" ]]; then
    echo "$override"
    return 0
  fi

  if [[ -n "${WMS_API_PORT:-}" ]]; then
    echo "http://127.0.0.1:${WMS_API_PORT}/api/"
    return 0
  fi

  for f in /etc/nginx/sites-enabled/* /etc/nginx/sites-available/*; do
    [[ -f "$f" ]] || continue
    if grep -qE 'location[[:space:]]+(\^~[[:space:]]+)?/WMS/api/' "$f"; then
      pass=$(awk '
        /location[[:space:]]+(\^~[[:space:]]+)?\/WMS\/api\// { in_wms=1 }
        in_wms && /proxy_pass/ { gsub(";", "", $2); print $2; exit }
      ' "$f")
      if [[ -n "$pass" ]]; then
        if [[ "$pass" =~ ^https?://([^/:]+)(/.*)?$ ]]; then
          host="${BASH_REMATCH[1]}"
          if [[ "$host" == "127.0.0.1" || "$host" == "localhost" ]]; then
            echo "$pass"
            return 0
          fi
          if server=$(resolve_nginx_upstream_server "$host"); then
            echo "http://${server}/api/"
            return 0
          fi
        fi
        echo "$pass"
        return 0
      fi
    fi
    if grep -qE 'location[[:space:]]+/api/' "$f" && grep -q 'wms' "$f"; then
      pass=$(awk '
        /location[[:space:]]+\/api\// { in_api=1 }
        in_api && /proxy_pass/ { gsub(";", "", $2); print $2; exit }
      ' "$f")
      if [[ -n "$pass" ]]; then
        echo "$pass"
        return 0
      fi
    fi
  done

  echo "http://127.0.0.1:8081/api/"
}

curl_local() {
  local host="$1"
  local path="$2"
  local base="http://127.0.0.1"

  if ssl_cert_path "$host" >/dev/null; then
    base="https://127.0.0.1"
  fi

  curl -sS -k -H "Host: ${host}" "${base}${path}"
}

curl_local_status() {
  local host="$1"
  local path="$2"
  local base="http://127.0.0.1"

  if ssl_cert_path "$host" >/dev/null; then
    base="https://127.0.0.1"
  fi

  curl -sS -k -o /dev/null -w '%{http_code}' -H "Host: ${host}" "${base}${path}" || echo "000"
}

ssl_cert_path() {
  local domain="$1"
  if [[ -f "/etc/letsencrypt/live/${domain}/fullchain.pem" ]]; then
    echo "/etc/letsencrypt/live/${domain}"
    return 0
  fi
  if [[ -f /etc/letsencrypt/live/tms.codeestack.com/fullchain.pem ]]; then
    echo "/etc/letsencrypt/live/tms.codeestack.com"
    return 0
  fi
  return 1
}

write_ssl_listen_block() {
  local cert_dir="$1"
  cat <<SSL
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    ssl_certificate ${cert_dir}/fullchain.pem;
    ssl_certificate_key ${cert_dir}/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;
SSL
}

write_tms_vhost() {
  local domain="tms.codeestack.com"
  local app_root="$1"
  local uploads_dir ssl_block="" cert_dir scheme="http"
  local outfile="$NGINX_AVAILABLE/${domain}.conf"
  local api_port="${TMS_API_PORT:-5000}"
  local uploads_block=""

  uploads_dir="${TMS_UPLOADS:-/var/www/tms/api/wwwroot/uploads}"

  if cert_dir=$(ssl_cert_path "$domain"); then
    ssl_block=$(write_ssl_listen_block "$cert_dir")
    scheme="https"
  fi

  if [[ -d "$uploads_dir" ]]; then
    uploads_block=$(cat <<UP

    location /uploads/ {
        alias ${uploads_dir}/;
        expires 7d;
        add_header Cache-Control "public";
    }
UP
)
  fi

  cat >"$outfile" <<EOF
# TMS Pro — ${domain} (served at https://${domain}/)
upstream tms_subdomain_api {
    server 127.0.0.1:${api_port};
    keepalive 32;
}

server {
    listen 80;
    listen [::]:80;
${ssl_block}
    server_name ${domain};

    root ${app_root};
    index index.html;
    client_max_body_size 20M;

    access_log /var/log/nginx/${domain}.access.log;
    error_log /var/log/nginx/${domain}.error.log;

    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml image/svg+xml;

    location /api/ {
        proxy_pass http://tms_subdomain_api;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_read_timeout 120s;
    }
${uploads_block}
    location /assets/ {
        try_files \$uri =404;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    location = /index.html {
        add_header Cache-Control "no-cache, no-store, must-revalidate";
        try_files \$uri =404;
    }

    # Legacy /TMS/* URLs → clean root URLs
    location ~ ^/TMS/?(.*)\$ {
        return 301 \$scheme://\$host/\$1\$is_args\$args;
    }

    location / {
        try_files \$uri \$uri/ /index.html;
    }
}

server {
    listen 80;
    listen [::]:80;
    server_name www.${domain};
    return 301 ${scheme}://${domain}\$request_uri;
}
EOF

  if [[ -n "$ssl_block" ]]; then
    cat >>"$outfile" <<EOF

server {
${ssl_block}
    server_name www.${domain};
    return 301 https://${domain}\$request_uri;
}
EOF
  fi
}

write_wms_vhost() {
  local domain="wms.codeestack.com"
  local app_root="$1"
  local wms_api_proxy="$2"
  local subpath_build="${3:-false}"
  local app_parent="" ssl_block="" cert_dir scheme="http"
  local outfile="$NGINX_AVAILABLE/${domain}.conf"
  local wms_static_block="" wms_legacy_redirect=""

  if [[ "$subpath_build" == "true" ]]; then
    app_parent="$(dirname "$app_root")"
    wms_static_block=$(cat <<WMSSTATIC

    # Current build uses /WMS/ asset paths — do not redirect these
    location ^~ /WMS/ {
        root ${app_parent};
        try_files \$uri \$uri/ /WMS/index.html;
    }

    location /WMS/api/ {
        proxy_pass ${wms_api_proxy};
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_read_timeout 120s;
    }
WMSSTATIC
)
    wms_legacy_redirect=$(cat <<WMSREDIR

    # Legacy page URLs only — never redirect /WMS/api/ or /WMS/assets/
    location ~* ^/WMS/(?!api/|assets/)(.*)\$ {
        return 301 \$scheme://\$host/\$1\$is_args\$args;
    }
WMSREDIR
)
  else
    wms_legacy_redirect=$(cat <<WMSREDIR

    # Legacy /WMS/* URLs → clean root URLs
    location ~* ^/WMS/?(.*)\$ {
        return 301 \$scheme://\$host/\$1\$is_args\$args;
    }
WMSREDIR
)
  fi

  if cert_dir=$(ssl_cert_path "$domain"); then
    ssl_block=$(write_ssl_listen_block "$cert_dir")
    scheme="https"
  fi

  cat >"$outfile" <<EOF
# Warehouse360 — ${domain} (served at https://${domain}/)
server {
    listen 80;
    listen [::]:80;
${ssl_block}
    server_name ${domain};

    root ${app_root};
    index index.html;
    client_max_body_size 20M;

    access_log /var/log/nginx/${domain}.access.log;
    error_log /var/log/nginx/${domain}.error.log;

    gzip on;
    gzip_vary on;
    gzip_min_length 1024;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml image/svg+xml;

    location /api/ {
        proxy_pass ${wms_api_proxy};
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_read_timeout 120s;
    }
${wms_static_block}
    location /assets/ {
        try_files \$uri =404;
        expires 30d;
        add_header Cache-Control "public, immutable";
    }

    location = /index.html {
        add_header Cache-Control "no-cache, no-store, must-revalidate";
        try_files \$uri =404;
    }
${wms_legacy_redirect}
    location / {
        try_files \$uri \$uri/ /index.html;
    }
}

server {
    listen 80;
    listen [::]:80;
    server_name www.${domain};
    return 301 ${scheme}://${domain}\$request_uri;
}
EOF

  if [[ -n "$ssl_block" ]]; then
    cat >>"$outfile" <<EOF

server {
${ssl_block}
    server_name www.${domain};
    return 301 https://${domain}\$request_uri;
}
EOF
  fi
}

verify_subdomain() {
  local host="$1"
  local api_path="$2"
  local asset_hint="$3"
  local api_body asset_status

  echo "    ${host}:"
  api_body=$(curl_local "$host" "$api_path" | head -c 200 || true)
  if echo "$api_body" | grep -qiE '"status":"healthy"|"status":"Healthy"|"ok":true|"service"'; then
    echo "      API OK  ${api_path}"
  else
    echo "      API FAIL ${api_path} -> ${api_body}"
  fi

  if [[ -n "$asset_hint" ]]; then
    asset_status=$(curl_local_status "$host" "$asset_hint")
    echo "      asset ${asset_hint} -> HTTP ${asset_status}"
  fi
}

echo "==> Detecting TMS and WMS install paths..."
TMS_SUBDOMAIN_ROOT=$(find_tms_subdomain_root) || TMS_SUBDOMAIN_ROOT=""
WMS_SUBDOMAIN_ROOT=$(find_wms_subdomain_root) || WMS_SUBDOMAIN_ROOT=""
WMS_API_PROXY=$(detect_wms_api_proxy)

echo "    TMS_SUBDOMAIN_ROOT: ${TMS_SUBDOMAIN_ROOT:-NOT FOUND}"
echo "    WMS_SUBDOMAIN_ROOT: ${WMS_SUBDOMAIN_ROOT:-NOT FOUND}"
echo "    WMS_API_PROXY: ${WMS_API_PROXY}"

if [[ -z "$TMS_SUBDOMAIN_ROOT" || -z "$WMS_SUBDOMAIN_ROOT" ]]; then
  echo ""
  echo "Could not auto-detect app folders. Run on server:"
  echo "  ls -la /var/www/tms/web/index.html"
  echo "  ls -la /var/www/wms/web/index.html"
  echo "  find /var/www -name index.html -path '*/WMS/*' 2>/dev/null"
  echo "  grep -r 'WMS' /etc/nginx/sites-enabled/"
  echo ""
  echo "Then re-run with explicit paths:"
  echo "  TMS_SUBDOMAIN_ROOT=/var/www/tms/web WMS_SUBDOMAIN_ROOT=/var/www/wms/web bash $0"
  exit 1
fi

if grep -q '/TMS/assets' "$TMS_SUBDOMAIN_ROOT/index.html"; then
  echo ""
  echo "WARN: $TMS_SUBDOMAIN_ROOT is built for /TMS/ subpath."
  echo "      For https://tms.codeestack.com rebuild with VITE_BASE_PATH=/ and deploy to /var/www/tms/web"
  echo ""
fi

if grep -qi '/WMS/assets' "$WMS_SUBDOMAIN_ROOT/index.html"; then
  WMS_SUBPATH_BUILD=true
  echo ""
  echo "WARN: $WMS_SUBDOMAIN_ROOT is built for /WMS/ subpath."
  echo "      Login at /WMS/login will work after nginx fix, but https://wms.codeestack.com/"
  echo "      needs a root build: VITE_BASE_PATH=/ deployed to /var/www/wms/web"
  echo ""
else
  WMS_SUBPATH_BUILD=false
fi

if $DIAGNOSE_ONLY; then
  echo "Diagnose complete."
  exit 0
fi

echo "==> Writing nginx site configs..."
write_tms_vhost "$TMS_SUBDOMAIN_ROOT"
write_wms_vhost "$WMS_SUBDOMAIN_ROOT" "$WMS_API_PROXY" "$WMS_SUBPATH_BUILD"

ln -sf "$NGINX_AVAILABLE/tms.codeestack.com.conf" "$NGINX_ENABLED/tms.codeestack.com.conf"
ln -sf "$NGINX_AVAILABLE/wms.codeestack.com.conf" "$NGINX_ENABLED/wms.codeestack.com.conf"

for stale in www.wms.codeestack.com wms.codeestack.com.bak; do
  rm -f "$NGINX_ENABLED/$stale" "$NGINX_AVAILABLE/$stale"
done

echo "==> Testing nginx configuration..."
nginx -t

echo "==> Reloading nginx..."
systemctl reload nginx

if [[ -f /etc/letsencrypt/live/tms.codeestack.com/fullchain.pem ]]; then
  echo "==> Installing existing SSL certificate into nginx..."
  certbot install --cert-name tms.codeestack.com --nginx || true
  nginx -t && systemctl reload nginx
else
  echo "==> Optional HTTPS:"
  echo "    certbot --nginx -d tms.codeestack.com -d wms.codeestack.com"
fi

echo "==> Local checks..."
tms_asset=$(grep -oE '/TMS/assets/[^" ]+' "$TMS_SUBDOMAIN_ROOT/index.html" 2>/dev/null | head -1 || true)
[[ -z "$tms_asset" ]] && tms_asset=$(grep -oE '/assets/[^" ]+' "$TMS_SUBDOMAIN_ROOT/index.html" 2>/dev/null | head -1 || true)
wms_asset=$(grep -oE '/WMS/assets/[^" ]+' "$WMS_SUBDOMAIN_ROOT/index.html" 2>/dev/null | head -1 || true)
[[ -z "$wms_asset" ]] && wms_asset=$(grep -oE '/assets/[^" ]+' "$WMS_SUBDOMAIN_ROOT/index.html" 2>/dev/null | head -1 || true)
verify_subdomain "tms.codeestack.com" "/api/health" "$tms_asset"
wms_api_path="/api/v1/health"
if [[ "$WMS_SUBPATH_BUILD" == "true" ]]; then
  wms_api_path="/WMS/api/v1/health"
fi
verify_subdomain "wms.codeestack.com" "$wms_api_path" "$wms_asset"

echo ""
echo "Done."
echo "  TMS: https://tms.codeestack.com  (files: $TMS_SUBDOMAIN_ROOT)"
echo "  WMS: https://wms.codeestack.com  (files: $WMS_SUBDOMAIN_ROOT)"
echo ""
echo "  TMS rebuild: bash /var/www/tms/deploy/deploy-on-server.sh"
echo "  WMS rebuild: bash /var/www/html/deploy/wms-rebuild-subdomain.sh"
echo "  Hard-refresh browser (Ctrl+Shift+R) after deploy."
