#!/usr/bin/env bash
# Снимает системный baseline: bash scripts/bench.sh [метка] -> bench/<метка>.txt
set -euo pipefail

# Keep Bash/awk numeric formatting stable on locales with decimal commas.
export LC_NUMERIC=C

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BENCH_DIR="$REPO_DIR/bench"
LABEL="${1:-$(date +%Y%m%d-%H%M%S)}"

if [[ ! "$LABEL" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$ || "$LABEL" == *..* ]]; then
  printf 'Недопустимая метка. Используй латиницу, цифры, точку, дефис или подчёркивание (до 64 символов).\n' >&2
  exit 2
fi

mkdir -p -- "$BENCH_DIR"
OUT="$BENCH_DIR/$LABEL.txt"
if [[ -e "$OUT" || -L "$OUT" ]]; then
  printf 'Отчёт уже существует, чтобы не перезаписать данные: %s\n' "$OUT" >&2
  printf 'Используй другую метку.\n' >&2
  exit 1
fi

# Создаём файл без перезаписи даже при одновременном запуске двух копий.
umask 077
if ! (set -o noclobber; : > "$OUT") 2>/dev/null; then
  printf 'Не удалось безопасно создать отчёт: %s\n' "$OUT" >&2
  exit 1
fi

read_smaps_kb() {
  local pid="$1" field="$2"
  local file="/proc/$pid/smaps_rollup"
  if [[ -r "$file" ]]; then
    awk -v key="$field:" '$1 == key { print $2; found=1; exit } END { if (!found) print "n/a" }' "$file"
  else
    printf 'n/a\n'
  fi
}

{
  printf 'ReiOS benchmark: %s\n' "$LABEL"
  printf 'Date: %s\n' "$(date --iso-8601=seconds 2>/dev/null || date)"
  printf 'Host: %s\n' "$(hostname 2>/dev/null || printf unknown)"
  printf 'Kernel: %s\n' "$(uname -r)"
  printf 'Uptime: %s\n' "$(uptime -p 2>/dev/null || uptime)"

  printf '\n== Memory ==\n'
  free -h 2>&1 || true

  printf '\n== Top 15 processes by RSS (MiB) ==\n'
  ps -eo rss,comm --sort=-rss 2>&1 | head -16 | LC_ALL=C awk 'NR == 1 { print; next } { printf "%7.1f  %s\n", $1 / 1024, $2 }' || true

  printf '\n== ReiOS-related processes (niri / qs / quickshell) ==\n'
  printf 'PID       COMMAND       RSS(MiB)  PSS(MiB)  CPU(%%)\n'
  found_target=0
  while read -r pid comm rss cpu; do
    [[ -n "${pid:-}" ]] || continue
    found_target=1
    pss_kb="$(read_smaps_kb "$pid" Pss)"
    if [[ "$pss_kb" =~ ^[0-9]+$ ]]; then
      pss_mib="$(LC_ALL=C awk -v n="$pss_kb" 'BEGIN { printf "%.1f", n / 1024 }')"
    else
      pss_mib='n/a'
    fi
    rss_mib="$(LC_ALL=C awk -v n="$rss" 'BEGIN { printf "%.1f", n / 1024 }')"
    # Keep formatted values as strings: Bash printf %f follows the user's
    # decimal locale and can reject dot decimals on ru_RU/de_DE systems.
    printf '%-9s %-13s %-9s %-9s %s\n' "$pid" "$comm" "$rss_mib" "$pss_mib" "$cpu"
  done < <(LC_ALL=C ps -eo pid=,comm=,rss=,pcpu= | awk '$2 == "niri" || $2 == "qs" || $2 == "quickshell"')
  if (( ! found_target )); then
    printf 'Процессы niri/qs не найдены. Снимай baseline после входа в сессию ReiOS.\n'
  fi

  printf '\n== Process count ==\n'
  printf 'Processes: '
  ps -e --no-headers 2>/dev/null | wc -l

  printf '\n== systemd startup ==\n'
  if command -v systemd-analyze >/dev/null 2>&1; then
    systemd-analyze time 2>&1 || true
    printf '\nTop 10 services by startup time:\n'
    systemd-analyze blame 2>/dev/null | head -10 || true
  else
    printf 'systemd-analyze недоступен.\n'
  fi

  printf '\n== Running services ==\n'
  if command -v systemctl >/dev/null 2>&1; then
    printf 'System services: '
    systemctl list-units --type=service --state=running --no-legend --no-pager 2>/dev/null | wc -l || true
    printf 'User services: '
    systemctl --user list-units --type=service --state=running --no-legend --no-pager 2>/dev/null | wc -l || true
  else
    printf 'systemctl недоступен.\n'
  fi
} | tee -a "$OUT"

printf '\nСохранено: %s\n' "$OUT"
