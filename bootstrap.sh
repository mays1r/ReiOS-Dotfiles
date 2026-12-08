#!/usr/bin/env bash
# Скачивает репозиторий (без обоев) и запускает установщик. Работает из любого шелла:
#   curl -fsSL https://raw.githubusercontent.com/misteryadolf-ai/prtoject/main/bootstrap.sh | bash
set -euo pipefail
REPO_URL="https://github.com/misteryadolf-ai/prtoject.git"          # URL репозитория; проверь перед публикацией
TARGET="${XDG_DATA_HOME:-$HOME/.local/share}/reios"

command -v git >/dev/null || { echo "Нужен git: sudo pacman -S git"; exit 1; }
if [[ -d "$TARGET/.git" ]]; then
  git -C "$TARGET" pull --ff-only
else
  git clone --depth 1 --filter=blob:none --sparse "$REPO_URL" "$TARGET"
  git -C "$TARGET" sparse-checkout set .config .local lib scripts packages assets installer .install
fi
git -C "$TARGET" config core.fileMode false   # права файлов не считаем «правками»
# stdin берём с клавиатуры, чтобы меню работали при запуске через curl | bash
exec bash "$TARGET/install.sh" "$@" </dev/tty
