#!/usr/bin/env bash
# Configure tms.codeestack.com and wms.codeestack.com on Contabo/Ubuntu nginx.
#
# Usage (on server as root):
#   bash /var/www/html/deploy/setup-subdomains.sh
#   TMS_ROOT=/path/to/TMS WMS_ROOT=/path/to/WMS bash setup-subdomains.sh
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

write_vhost() {
  local domain="$1"
  local app_prefix="$2"   # TMS or WMS
  local app_root="$3"
  local outfile="$NGINX_AVAILABLE/${domain}.conf"
  local ssl_block=""

  if [[ -f /etc/letsencrypt/live/tms.codeestack.com/fullchain.pem ]]; then
    ssl_block=$(cat <<'SSL'

    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    ssl_certificate /etc/letsencrypt/live/tms.codeestack.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/tms.codeestack.com/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;
SSL
)
  fi

  cat >"$outfile" <<EOF
# ${app_prefix} app — ${domain}
server {
    listen 80;
    listen [::]:80;${ssl_block}
    server_name ${domain};

    root ${app_root};
    index index.html;

    access_log /var/log/nginx/${domain}.access.log;
    error_log /var/log/nginx/${domain}.error.log;

    location /${app_prefix}/ {
        rewrite ^/${app_prefix}/(.*)\$ /\$1 last;
    }

    location / {
        try_files \$uri \$uri/ /index.html;
    }

    location ~* \\.(js|css|svg|png|jpg|jpeg|gif|ico|woff2?|ttf|map|webp)\$ {
        try_files \$uri =404;
        expires 7d;
        add_header Cache-Control "public, immutable";
    }
}

server {
    listen 80;
    listen [::]:80;
    server_name www.${domain};
    return 301 http://${domain}\$request_uri;
}
EOF

  if [[ -n "$ssl_block" ]]; then
    cat >>"$outfile" <<EOF

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name www.${domain};
    ssl_certificate /etc/letsencrypt/live/tms.codeestack.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/tms.codeestack.com/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;
    return 301 https://${domain}\$request_uri;
}
EOF
  fi
}

echo "==> Detecting TMS and WMS install paths..."
TMS_ROOT=$(find_app_root "TMS" "${TMS_ROOT:-}") || TMS_ROOT=""
WMS_ROOT=$(find_app_root "WMS" "${WMS_ROOT:-}") || WMS_ROOT=""

echo "    TMS_ROOT: ${TMS_ROOT:-NOT FOUND}"
echo "    WMS_ROOT: ${WMS_ROOT:-NOT FOUND}"

if [[ -z "$TMS_ROOT" || -z "$WMS_ROOT" ]]; then
  echo ""
  echo "Could not auto-detect app folders. Run on server:"
  echo "  find /var/www -name index.html -path '*/TMS/*' 2>/dev/null"
  echo "  find /var/www -name index.html -path '*/WMS/*' 2>/dev/null"
  echo "  grep -r 'TMS' /etc/nginx/sites-enabled/"
  echo ""
  echo "Then re-run with explicit paths:"
  echo "  TMS_ROOT=/your/tms/path WMS_ROOT=/your/wms/path bash $0"
  exit 1
fi

if $DIAGNOSE_ONLY; then
  echo "Diagnose complete."
  exit 0
fi

echo "==> Writing nginx site configs..."
write_vhost "tms.codeestack.com" "TMS" "$TMS_ROOT"
write_vhost "wms.codeestack.com" "WMS" "$WMS_ROOT"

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
curl -sI -H "Host: tms.codeestack.com" http://127.0.0.1/ | head -n 1
curl -sI -H "Host: wms.codeestack.com" http://127.0.0.1/ | head -n 1

echo ""
echo "Done."
echo "  TMS: http://tms.codeestack.com  (files: $TMS_ROOT)"
echo "  WMS: http://wms.codeestack.com  (files: $WMS_ROOT)"
