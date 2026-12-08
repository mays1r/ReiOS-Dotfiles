#!/usr/bin/env bash
# Команда управления: reios update | check | version
set -euo pipefail
SELF="$(readlink -f "${BASH_SOURCE[0]}")"
REPO_DIR="$(cd "$(dirname "$SELF")/.." && pwd)"
source "$REPO_DIR/lib/project.sh"
source "$REPO_DIR/lib/i18n.sh"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/$PROJECT_NAME"
source "$STATE_DIR/choices" 2>/dev/null || L=ru
g() { git -C "$REPO_DIR" "$@"; }

case "${1:-help}" in
  update)
    if ! g diff --quiet || ! g diff --cached --quiet; then t dirty; echo; exit 1; fi
    old="$(g rev-parse --short HEAD)"
    g pull --ff-only
    new="$(g rev-parse --short HEAD)"
    if [[ "$old" == "$new" ]]; then t uptodate; echo
    else g log --oneline "$old..$new" 2>/dev/null || true; fi
    exec bash "$REPO_DIR/install.sh" --update ;;
  check)
    g fetch --quiet
    if [[ "$(g rev-parse @)" == "$(g rev-parse '@{u}')" ]]; then t uptodate; else t update_avail; fi; echo ;;
  version) g describe --tags --always ;;
  *) echo "$PROJECT_NAME update | check | version" ;;
esac
