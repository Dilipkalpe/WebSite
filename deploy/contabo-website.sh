#!/usr/bin/env bash
# Deploy marketing website to Contabo /var/www/html
# Run on server as root after git pull in /tmp/codeestack-web:
#   bash /var/www/html/deploy/contabo-website.sh
# Or: bash deploy/contabo-website.sh /tmp/codeestack-web

set -euo pipefail

SRC="${1:-/tmp/codeestack-web}"
DEST="${DEST:-/var/www/html}"

if [[ ! -f "$SRC/index.html" ]]; then
  echo "ERROR: $SRC/index.html not found. Run: cd /tmp/codeestack-web && git pull origin main"
  exit 1
fi

echo "==> Deploy $SRC -> $DEST"
rsync -av \
  --exclude '.git' \
  --exclude '*.docx' \
  --exclude '*.pptx' \
  --exclude 'UI.pptx' \
  "$SRC/" "$DEST/"

echo "==> Done. Site: https://www.codeestack.com"
