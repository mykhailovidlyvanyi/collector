#!/usr/bin/env bash
# Збирає веб-версію у build/web.
#   scripts/build_web.sh               сайт у корені домену
#   scripts/build_web.sh /collector/   сайт у підпапці (GitHub Pages)
set -euo pipefail
cd "$(dirname "$0")/.."

flutter pub get --enforce-lockfile
flutter build web --release --no-pub --no-web-resources-cdn --base-href "${1:-/}"
