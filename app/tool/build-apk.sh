#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ ! -f tool/env.sh ]]; then
  echo "Missing tool/env.sh - copy tool/env.sh.example and fill it in." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source tool/env.sh
set +a

exec flutter build apk --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define=POWERSYNC_URL="$POWERSYNC_URL" \
  "$@"
