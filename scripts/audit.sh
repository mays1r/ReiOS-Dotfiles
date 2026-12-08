#!/usr/bin/env bash
# ТОЛЬКО ЧТЕНИЕ. Ничего не меняет. Собирает отчёт о том, что оставили AngelOS/RyokuOS.
# Запуск: bash scripts/audit.sh   -> ~/audit-report.txt
OUT="$HOME/audit-report.txt"
sec() { printf '\n===== %s =====\n' "$1"; }
{
echo "Отчёт: $(date) | $(uname -r) | пользователь: $USER"
sec "Где лежат папки AngelOS/Ryoku (поиск до глубины 5)"
find "$HOME" -maxdepth 5 \( -iname '*angel*' -o -iname '*ryoku*' \) -not -path '*/.cache/*' -not -path '*/node_modules/*' 2>/dev/null | head -60
sec "Симлинки в ~/.config, ведущие за её пределы"
find "$HOME/.config" -maxdepth 2 -type l -printf '%p -> %l\n' 2>/dev/null | grep -v " -> $HOME/.config" | head -80
sec "Упоминания в rc-файлах шелла и окружении"
grep -nEi 'angel|ryoku' "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile" "$HOME"/.config/fish/config.fish "$HOME"/.config/fish/conf.d/* "$HOME"/.config/environment.d/* 2>/dev/null | head -40
sec "niri: include и автозапуск"
grep -nE 'include|spawn-at-startup|spawn-sh-at-startup' "$HOME/.config/niri/config.kdl" 2>/dev/null | head -60
sec "Автозапуск (XDG)"
ls -la "$HOME/.config/autostart" 2>/dev/null
sec "systemd --user: включённые юниты"
systemctl --user list-unit-files --state=enabled --no-legend 2>/dev/null
sec "systemd system: включённые юниты"
systemctl list-unit-files --state=enabled --no-legend 2>/dev/null
sec "Менеджер входа"
readlink -f /etc/systemd/system/display-manager.service 2>/dev/null
ls /etc/sddm.conf.d /etc/greetd /etc/ly 2>/dev/null
sec "Пакеты: явно установленные (кол-во) и из AUR/вручную"
pacman -Qqe | wc -l
pacman -Qqm
sec "Последние 80 установок из pacman.log"
grep -E '\[ALPM\] installed' /var/log/pacman.log | tail -80
sec "Изменённые файлы в /etc за 30 дней"
find /etc -type f -mtime -30 2>/dev/null | head -80
sec "Файлы в ~/.local/bin и ~/.local/share (верхний уровень)"
ls -la "$HOME/.local/bin" 2>/dev/null | head -60
ls "$HOME/.local/share" 2>/dev/null | head -80
sec "Файловая система и снапшоты"
findmnt -no FSTYPE,SOURCE /
command -v snapper >/dev/null && snapper list-configs 2>/dev/null
command -v timeshift >/dev/null && echo "timeshift установлен"
} > "$OUT" 2>&1
echo "Готово: $OUT (просмотри глазами перед отправкой, там пути и имена пользователя)"
