#!/usr/bin/env bash
# ТОЛЬКО ЧТЕНИЕ системы. Отчёт сохраняется отдельно и не перезаписывает старые.
# Запуск: bash scripts/audit.sh [путь-к-отчёту]
set -uo pipefail

DEFAULT_OUT="$HOME/audit-report-$(date +%Y%m%d-%H%M%S).txt"
OUT="${1:-$DEFAULT_OUT}"
OUT_DIR="$(dirname -- "$OUT")"
mkdir -p -- "$OUT_DIR"

if [[ -e "$OUT" || -L "$OUT" ]]; then
  printf 'Отчёт уже существует, чтобы не перезаписать данные: %s\n' "$OUT" >&2
  printf 'Укажи другой путь или запусти аудит позже.\n' >&2
  exit 1
fi

TMP="$(mktemp "${OUT}.tmp.XXXXXX")" || exit 1
trap 'rm -f -- "$TMP"' EXIT

sec() { printf '\n===== %s =====\n' "$1"; }
{
  echo "Отчёт: $(date) | $(uname -r) | пользователь: ${USER:-unknown}"
  sec "Где лежат папки AngelOS/Ryoku (поиск до глубины 5)"
  find "$HOME" -maxdepth 5 \
    \( -iname '*angel*' -o -iname '*ryoku*' \) \
    -not -path '*/.cache/*' -not -path '*/node_modules/*' 2>/dev/null | head -60
  sec "Симлинки в ~/.config, ведущие за её пределы"
  find "$HOME/.config" -maxdepth 2 -type l -printf '%p -> %l\n' 2>/dev/null | grep -v " -> $HOME/.config" | head -80
  sec "Упоминания в rc-файлах шелла и окружении"
  grep -nEi 'angel|ryoku' "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile" \
    "$HOME"/.config/fish/config.fish "$HOME"/.config/fish/conf.d/* \
    "$HOME"/.config/environment.d/* 2>/dev/null | head -40
  sec "niri: include и автозапуск"
  grep -nE 'include|spawn-at-startup|spawn-sh-at-startup' "$HOME/.config/niri/config.kdl" 2>/dev/null | head -60
  sec "Автозапуск (XDG)"
  ls -la "$HOME/.config/autostart" 2>/dev/null || true
  sec "systemd --user: включённые юниты"
  systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null || true
  sec "systemd system: включённые юниты"
  systemctl list-unit-files --state=enabled --no-legend 2>/dev/null || true
  sec "Менеджер входа"
  readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || true
  ls /etc/sddm.conf.d /etc/greetd /etc/ly 2>/dev/null || true
  sec "Пакеты: явно установленные (кол-во) и из AUR/вручную"
  if command -v pacman >/dev/null 2>&1; then
    pacman -Qqe | wc -l
    pacman -Qqm
  else
    echo "pacman недоступен"
  fi
  sec "Последние 80 установок из pacman.log"
  if [[ -r /var/log/pacman.log ]]; then
    grep -E '\[ALPM\] installed' /var/log/pacman.log | tail -80
  else
    echo "pacman.log недоступен"
  fi
  sec "Изменённые файлы в /etc за 30 дней"
  find /etc -type f -mtime -30 2>/dev/null | head -80
  sec "Файлы в ~/.local/bin и ~/.local/share (верхний уровень)"
  ls -la "$HOME/.local/bin" 2>/dev/null | head -60 || true
  ls "$HOME/.local/share" 2>/dev/null | head -80 || true
  sec "Файловая система и снапшоты"
  findmnt -no FSTYPE,SOURCE / 2>/dev/null || true
  command -v snapper >/dev/null 2>&1 && snapper list-configs 2>/dev/null || true
  command -v timeshift >/dev/null 2>&1 && echo "timeshift установлен" || true
} > "$TMP" 2>&1

# mv -n не заменяет существующий файл, даже если он появился после стартовой проверки.
mv -n -- "$TMP" "$OUT"
if [[ -e "$TMP" ]]; then
  printf 'Файл отчёта появился параллельно; существующий файл не перезаписан.\n' >&2
  exit 1
fi
trap - EXIT
printf 'Готово: %s\n' "$OUT"
printf 'Перед отправкой просмотри отчёт: он может содержать имена пользователя и личные пути.\n'
