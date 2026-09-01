#!/usr/bin/env bash
# Deploy marketing website to Contabo /var/www/codeestack (nginx root for www.codeestack.com)
# Production URL: https://www.codeestack.com (Contabo — not Vercel)
#
# Usage on server as root:
#   cd /tmp/codeestack-web && git pull origin main
#   bash /tmp/codeestack-web/deploy/contabo-website.sh
#
# To stop codeestack.vercel.app: delete the project in Vercel Dashboard
# (Settings → Delete Project) and remove the Vercel GitHub app if connected.

set -euo pipefail

SRC="${1:-/tmp/codeestack-web}"
DEST="${DEST:-/var/www/codeestack}"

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
  --exclude 'vercel.json' \
  --exclude '_extract.py' \
  --exclude '_extract.js' \
  "$SRC/" "$DEST/"

BYTES=$(wc -c < "$DEST/index.html" | tr -d ' ')
echo "==> index.html: ${BYTES} bytes"
if grep -q 'clientsCarousel' "$DEST/index.html"; then
  echo "==> OK: latest index.html (Our Clients section)"
else
  echo "==> WARN: index.html may be outdated — check nginx root if site looks old"
fi

echo "==> Done. Site: https://www.codeestack.com"
