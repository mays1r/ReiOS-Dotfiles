#!/usr/bin/env bash
# Замеры: bash scripts/bench.sh [метка]  -> bench/<метка>.txt
set -u
cd "$(dirname "$0")/.."
OUT="bench/${1:-$(date +%Y%m%d-%H%M)}.txt"
{
  echo "== $(date) | uptime: $(uptime -p)"
  echo; echo "== RAM"; free -m
  echo; echo "== Top 15 по RSS (MB)"
  ps -eo rss,comm --sort=-rss | head -16 | awk 'NR==1{print;next}{printf "%7.1f  %s\n",$1/1024,$2}'
  echo; echo "== Процессов: $(ps -e --no-headers | wc -l)"
  echo; echo "== Загрузка"; systemd-analyze 2>/dev/null || true
  systemd-analyze blame 2>/dev/null | head -10 || true
  echo; echo "== Запущенные сервисы (system): $(systemctl list-units --type=service --state=running --no-legend | wc -l)"
  echo "== Запущенные сервисы (user):   $(systemctl --user list-units --type=service --state=running --no-legend | wc -l)"
} | tee "$OUT"
echo "Сохранено: $OUT"
