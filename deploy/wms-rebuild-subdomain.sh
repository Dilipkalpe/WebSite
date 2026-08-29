#!/usr/bin/env bash
# Build Warehouse360 for https://wms.codeestack.com (root URL, VITE_BASE_PATH=/).
# Run on the Contabo server as root, or set WMS_REPO to your WMS source path.
#
# Usage:
#   bash /var/www/html/deploy/wms-rebuild-subdomain.sh
#   WMS_REPO=/path/to/wms-source bash wms-rebuild-subdomain.sh

set -euo pipefail

WEB_OUT="${WMS_SUBDOMAIN_ROOT:-/var/www/wms/web}"
SETUP_SCRIPT="${SETUP_SCRIPT:-/var/www/html/deploy/setup-subdomains.sh}"

find_wms_repo() {
  local override="${WMS_REPO:-}"
  local dir p

  if [[ -n "$override" && -f "$override/package.json" ]]; then
    echo "$override"
    return 0
  fi

  for dir in /var/www/wms /var/www/WMS /opt/wms /opt/WMS /srv/wms; do
    if [[ -f "$dir/package.json" ]]; then
      echo "$dir"
      return 0
    fi
  done

  while IFS= read -r p; do
    dir=$(dirname "$p")
    if grep -qiE 'warehouse|wms|w360' "$p" 2>/dev/null || [[ "$dir" =~ WMS|wms ]]; then
      echo "$dir"
      return 0
    fi
  done < <(find /var/www /opt /home /srv -maxdepth 4 -name package.json 2>/dev/null)

  return 1
}

echo "==> Looking for WMS source (package.json)..."
WMS_REPO=$(find_wms_repo) || WMS_REPO=""

if [[ -z "$WMS_REPO" ]]; then
  echo "ERROR: No WMS source repo found on this server."
  echo ""
  echo "Search manually:"
  echo "  find /var/www /opt /home -name package.json 2>/dev/null | grep -i wms"
  echo "  ls -la /var/www/WMS/"
  echo ""
  echo "If /var/www/WMS only has built files (index.html + assets), build on your PC:"
  echo "  cd /path/to/WMS-project"
  echo "  export VITE_BASE_PATH=/"
  echo "  npm install && npm run build"
  echo "  rsync -av dist/ root@144.91.98.218:/var/www/wms/web/"
  echo "  ssh root@144.91.98.218 'WMS_SUBDOMAIN_ROOT=/var/www/wms/web bash /var/www/html/deploy/setup-subdomains.sh'"
  exit 1
fi

echo "    WMS_REPO: $WMS_REPO"
echo "    WEB_OUT:  $WEB_OUT"

cd "$WMS_REPO"

if [[ -f package-lock.json ]]; then
  npm ci
else
  echo "==> No package-lock.json — using npm install"
  npm install
fi

echo "==> Building with VITE_BASE_PATH=/"
export VITE_BASE_PATH=/
npm run build

mkdir -p "$WEB_OUT"
rm -rf "${WEB_OUT:?}/"*
cp -a dist/. "$WEB_OUT/"
chown -R www-data:www-data "$WEB_OUT" 2>/dev/null || true

echo "==> Updating nginx subdomain config..."
WMS_SUBDOMAIN_ROOT="$WEB_OUT" bash "$SETUP_SCRIPT"

echo ""
echo "Done. Open https://wms.codeestack.com/login (Ctrl+Shift+R)."
