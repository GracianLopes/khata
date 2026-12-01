#!/usr/bin/env bash
# Loads tool/env.sh and runs the app with cloud config injected.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -f tool/env.sh ]]; then
  echo "Missing tool/env.sh — copy tool/env.sh.example and fill it in." >&2
  exit 1
fi
set -a; source tool/env.sh; set +a
exec flutter run \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define=POWERSYNC_URL="$POWERSYNC_URL" \
  "$@"
