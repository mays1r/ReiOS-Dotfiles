#!/usr/bin/env bash
# Ускорение мыши в niri: on | off | toggle | status.
# niri сам перечитывает config.kdl, поэтому изменение применяется сразу.
set -euo pipefail
CFG="${XDG_CONFIG_HOME:-$HOME/.config-reios}/niri/config.kdl"
NIRI=/usr/bin/niri
[[ -f "$CFG" ]] || { echo "нет конфига: $CFG" >&2; exit 1; }

cur() {
  awk '/^[[:space:]]*mouse[[:space:]]*\{/{m=1;next} m&&/^[[:space:]]*\}/{m=0}
       m&&/^[[:space:]]*accel-profile[[:space:]]+"flat"/{f=1} END{print f?"off":"on"}' "$CFG"
}

set_profile() {   # flat = ускорения нет, adaptive = стандартное
  local tmp; tmp="$(mktemp)"
  cp "$CFG" "$CFG.bak"
  awk -v val="$1" '
    /^[[:space:]]*mouse[[:space:]]*\{/ { inm=1; print; next }
    inm && /^[[:space:]]*accel-profile/ { print "        accel-profile \"" val "\""; set=1; next }
    inm && /^[[:space:]]*\}/ { if (!set) print "        accel-profile \"" val "\""; inm=0; set=1; print; next }
    { print }
  ' "$CFG" > "$tmp"
  cat "$tmp" > "$CFG"; rm -f "$tmp"
  if ! "$NIRI" validate -c "$CFG" >/dev/null 2>&1; then
    cat "$CFG.bak" > "$CFG"; echo "конфиг стал невалидным, откат" >&2; exit 1
  fi
}

case "${1:-status}" in
  status) cur ;;
  on)     set_profile adaptive ;;
  off)    set_profile flat ;;
  toggle) if [[ "$(cur)" == on ]]; then set_profile flat; else set_profile adaptive; fi ;;
  *) echo "использование: $(basename "$0") on|off|toggle|status" >&2; exit 2 ;;
esac
