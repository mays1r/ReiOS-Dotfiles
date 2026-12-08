#!/usr/bin/env bash
set -euo pipefail
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$REPO_DIR/lib/project.sh"
source "$REPO_DIR/lib/i18n.sh"
source "$REPO_DIR/lib/menu.sh"

# загрузка через сайт GitHub теряет права на запуск — чиним сами
chmod +x "$REPO_DIR/install.sh" "$REPO_DIR"/scripts/*.sh 2>/dev/null || true
git -C "$REPO_DIR" config core.fileMode false 2>/dev/null || true

DRY=0; UPDATE=0; FORCE=0
for a in "$@"; do case "$a" in --dry-run) DRY=1;; --update) UPDATE=1;; --force) FORCE=1;; esac; done
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/$PROJECT_NAME"
# у каждой системы своя папка конфигов (как у AngelOS: ~/.config-angelos), чтобы не драться за ~/.config
KCFG="$HOME/.config-$PROJECT_NAME"
run() { if ((DRY)); then echo "[dry-run] $*"; else "$@"; fi; }
yn() { local a; read -rp "$1 [y/N] " a; [[ "$a" =~ ^[YyДд] ]]; }

[[ $EUID -eq 0 ]] && { L=ru t no_root; echo; exit 1; }
command -v pacman >/dev/null || { L=ru t need_pacman; echo; exit 1; }

if ((UPDATE)); then
  # тихий режим: без вопросов, язык и выбор берём из сохранённого
  source "$STATE_DIR/choices" 2>/dev/null || L=ru
  KEEP="$(t keep)"; SHELL_PICK="$KEEP"; TERM_PICK="$KEEP"
else
  menu "$(L=en t choose_lang)" LANG_PICK "Русский" "English"
  [[ "$LANG_PICK" == English ]] && L=en || L=ru
  KEEP="$(t keep)"
  menu "$(t choose_shell)" SHELL_PICK "fish" "zsh" "bash" "$KEEP"
  menu "$(t choose_term)"  TERM_PICK  "kitty" "foot" "alacritty" "$KEEP"
  yn "$(t confirm_install)" || { t abort; echo; exit 0; }
  run mkdir -p "$STATE_DIR"
  ((DRY)) || echo "L=$L" > "$STATE_DIR/choices"
fi

# --- пакеты ---
t pkgs; echo
EXTRA=()
[[ "$SHELL_PICK" != "$KEEP" ]] && EXTRA+=("$SHELL_PICK")
[[ "$TERM_PICK"  != "$KEEP" ]] && EXTRA+=("$TERM_PICK")
((${#EXTRA[@]})) && run sudo pacman -S --needed --noconfirm "${EXTRA[@]}"
for f in "$REPO_DIR"/packages/*.txt; do
  [[ -e "$f" ]] || continue
  mapfile -t P < <(sed 's/#.*//' "$f" | tr -s ' \n' '\n' | grep -v '^$' || true)
  ((${#P[@]})) && run sudo pacman -S --needed --noconfirm "${P[@]}"
done

command -v quickshell >/dev/null || run sudo pacman -S --needed --noconfirm quickshell

# --- шелл по умолчанию ---
if [[ "$SHELL_PICK" != "$KEEP" ]] && command -v "$SHELL_PICK" >/dev/null; then
  SP="$(command -v "$SHELL_PICK")"
  if [[ "$SHELL" != "$SP" ]]; then echo "$(t chsh) $SP"; run chsh -s "$SP"; fi
fi

# --- симлинки конфигов ---
t linking; echo
BK="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
link() {
  local src="$1" dst="$2"
  if [[ -e "$dst" || -L "$dst" ]]; then
    [[ "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]] && return 0
    if ((FORCE)); then   # только с явным --force: старое переносится в бэкап, не удаляется
      run mkdir -p "$BK"; run mv "$dst" "$BK/"; echo "$(t backup) $dst"
    else
      echo "$(t skip) $dst"; SKIPPED=1; return 0
    fi
  fi
  run mkdir -p "$(dirname "$dst")"; run ln -s "$src" "$dst"
}
SKIPPED=0
for d in "$REPO_DIR"/.config/*/; do
  [[ -d "$d" ]] || continue
  # Пустые каталоги с одним README не подключаем: например, niri получает
  # стартовый config.kdl из системного шаблона в пользовательском профиле.
  if ! find "$d" -type f ! -name 'README.md' -print -quit | grep -q .; then
    continue
  fi
  link "${d%/}" "$KCFG/$(basename "$d")"
done
# команда управления: NAME update / check / version
link "$REPO_DIR/scripts/cli.sh" "$HOME/.local/bin/$PROJECT_NAME"
link "$REPO_DIR/scripts/mouse-accel.sh" "$HOME/.local/bin/$PROJECT_NAME-mouse-accel"

# --- стартовый конфиг niri: если своего ещё нет, берём стандартный для установленной версии ---
if [[ ! -e "$KCFG/niri/config.kdl" && -f /usr/share/doc/niri/default-config.kdl ]]; then
  run mkdir -p "$KCFG/niri"
  run cp /usr/share/doc/niri/default-config.kdl "$KCFG/niri/config.kdl"
  t seed_niri; echo
fi

# --- патчи стартового конфига niri (один раз, с проверкой и откатом при ошибке) ---
PATCH_MARK="$STATE_DIR/niri-patch-1"
NCFG="$KCFG/niri/config.kdl"
if ((!DRY)) && [[ -f "$NCFG" && ! -e "$PATCH_MARK" && ! -L "$KCFG/niri" ]]; then
  cp "$NCFG" "$NCFG.pre-patch"
  grep -q 'layout "us,ru,ua"' "$NCFG" || sed -i -E '0,/^[[:space:]]*xkb[[:space:]]*\{/s//&\n            layout "us,ru,ua"\n            options "grp:alt_shift_toggle"/' "$NCFG"
  if [[ "$TERM_PICK" != "$KEEP" ]]; then sed -i "s/alacritty/$TERM_PICK/g" "$NCFG"; fi
  sed -i -E 's|^([[:space:]]*)spawn-at-startup "waybar"|\1// spawn-at-startup "waybar"|' "$NCFG"
  grep -q 'spawn-at-startup "quickshell"' "$NCFG" || printf '\nspawn-at-startup "quickshell"\n' >> "$NCFG"
  if /usr/bin/niri validate -c "$NCFG" >/dev/null 2>&1; then
    mkdir -p "$STATE_DIR"; : > "$PATCH_MARK"; t patched; echo
  else
    cp "$NCFG.pre-patch" "$NCFG"; t patch_failed; echo
  fi
fi

# --- скрипт запуска сессии (как start-angelos, но со своей папкой конфигов) ---
START="$HOME/.local/bin/start-$PROJECT_NAME"
if [[ ! -e "$START" ]]; then
  run mkdir -p "$HOME/.local/bin"
  if ((DRY)); then echo "[dry-run] create $START"; else
    cat > "$START" <<EOS
#!/bin/sh
export XDG_CONFIG_HOME="\$HOME/.config-$PROJECT_NAME"
systemctl --user import-environment XDG_CONFIG_HOME
exec niri-session
EOS
    chmod +x "$START"
  fi
fi

# --- запись в меню входа (нужен sudo, спрашиваем) ---
SESSION_FILE="/usr/share/wayland-sessions/niri-$PROJECT_NAME.desktop"
if ((!UPDATE)) && [[ ! -e "$SESSION_FILE" ]] && yn "$(t session_ask)"; then
  if ((DRY)); then echo "[dry-run] sudo tee $SESSION_FILE"; else
    sudo tee "$SESSION_FILE" >/dev/null <<EOS
[Desktop Entry]
Name=Niri ($PROJECT_NAME)
Comment=$PROJECT_NAME desktop on Niri
Exec=$START
Type=Application
DesktopNames=niri
EOS
    t session_done; echo
  fi
fi

# --- обои (опционально, только при первой установке) ---
if ((!UPDATE)) && [[ -d "$REPO_DIR/wallpapers" ]] && yn "$(t ask_wall)"; then
  if [[ -d "$REPO_DIR/.git" ]]; then run git -C "$REPO_DIR" sparse-checkout add wallpapers; fi
  W="$HOME/Pictures/Wallpapers"; run mkdir -p "$W"
  run cp -rn "$REPO_DIR"/wallpapers/. "$W"/ || true
  echo "$(t wall_done) $W"
fi

((SKIPPED)) && { t skipped_hint; echo; }
t done; echo
