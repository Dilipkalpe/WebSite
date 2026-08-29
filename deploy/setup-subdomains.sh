#!/usr/bin/env bash
# Configure tms.codeestack.com and wms.codeestack.com on Contabo/Ubuntu nginx.
# Run on the server as root: bash /var/www/html/deploy/setup-subdomains.sh

set -euo pipefail

WEB_ROOT="${WEB_ROOT:-/var/www/html}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NGINX_AVAILABLE="/etc/nginx/sites-available"
NGINX_ENABLED="/etc/nginx/sites-enabled"

echo "==> Checking application folders..."
test -f "$WEB_ROOT/TMS/index.html" || { echo "Missing $WEB_ROOT/TMS/index.html"; exit 1; }
test -f "$WEB_ROOT/WMS/index.html" || { echo "Missing $WEB_ROOT/WMS/index.html"; exit 1; }

echo "==> Installing nginx site configs..."
install -m 644 "$SCRIPT_DIR/nginx/tms.codeestack.com.conf" "$NGINX_AVAILABLE/tms.codeestack.com.conf"
install -m 644 "$SCRIPT_DIR/nginx/wms.codeestack.com.conf" "$NGINX_AVAILABLE/wms.codeestack.com.conf"

ln -sf "$NGINX_AVAILABLE/tms.codeestack.com.conf" "$NGINX_ENABLED/tms.codeestack.com.conf"
ln -sf "$NGINX_AVAILABLE/wms.codeestack.com.conf" "$NGINX_ENABLED/wms.codeestack.com.conf"

# Remove broken redirect configs if they exist (common mistake)
for stale in wms.codeestack.com.bak www.wms.codeestack.com; do
  rm -f "$NGINX_ENABLED/$stale" "$NGINX_AVAILABLE/$stale"
done

echo "==> Testing nginx configuration..."
nginx -t

echo "==> Reloading nginx..."
systemctl reload nginx

echo "==> DNS should point both subdomains to this server IP:"
echo "    tms.codeestack.com  -> A  $(curl -s -4 ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')"
echo "    wms.codeestack.com  -> A  (same IP)"

echo "==> Quick local checks..."
curl -sI -H "Host: tms.codeestack.com" http://127.0.0.1/ | head -n 1
curl -sI -H "Host: wms.codeestack.com" http://127.0.0.1/ | head -n 1

echo ""
echo "Done. Open http://tms.codeestack.com and http://wms.codeestack.com"
echo "Optional HTTPS: certbot --nginx -d tms.codeestack.com -d wms.codeestack.com"
