#!/usr/bin/env bash
# Переключение профиля ускорения мыши Niri: on | off | toggle | status.
set -euo pipefail

CFG="${XDG_CONFIG_HOME:-$HOME/.config-reios}/niri/config.kdl"
NIRI="$(command -v niri || true)"
BACKUP_KEEP=5

if [[ ! -f "$CFG" ]]; then
  printf 'Конфиг Niri не найден: %s\n' "$CFG" >&2
  exit 1
fi
if [[ -z "$NIRI" ]]; then
  printf 'niri не найден в PATH.\n' >&2
  exit 1
fi

# Не заменяем симлинк и не редактируем конфиг, доступный через симлинк-каталог.
# Это защищает файл, который может быть частью Git-репозитория с dotfiles.
check_no_symlink_path() {
  local path="$CFG"
  while [[ "$path" != "/" ]]; do
    if [[ -L "$path" ]]; then
      printf 'Отказ: путь конфига содержит симлинк: %s\n' "$path" >&2
      printf 'Переключатель не будет менять цель симлинка или файлы репозитория.\n' >&2
      return 1
    fi
    path="$(dirname -- "$path")"
  done
}

# Возвращает фактическое значение accel-profile. При отсутствии параметра
# используем adaptive — это соответствует дефолтному поведению Niri.
current_profile() {
  awk '
    function inspect(line, clean, value) {
      clean = line
      sub(/[[:space:]]*\/\/.*/, "", clean)
      if (match(clean, /accel-profile[[:space:]]+"[^"]+"/)) {
        value = substr(clean, RSTART, RLENGTH)
        sub(/^accel-profile[[:space:]]+"/, "", value)
        sub(/"$/, "", value)
        result = value
        found = 1
      }
    }
    {
      if (!in_mouse && $0 ~ /^[[:space:]]*mouse[[:space:]]*\{/) {
        line = $0
        sub(/^[^{]*\{/, "", line)
        if (line ~ /\}/) {
          sub(/}.*/, "", line)
          inspect(line)
        } else {
          in_mouse = 1
          inspect(line)
        }
        next
      }
      if (in_mouse) {
        line = $0
        if (line ~ /\}/) {
          sub(/}.*/, "", line)
          inspect(line)
          in_mouse = 0
        } else {
          inspect(line)
        }
      }
    }
    END { print found ? result : "adaptive" }
  ' "$CFG"
}

cur() {
  if [[ "$(current_profile)" == "flat" ]]; then
    printf 'off\n'
  else
    printf 'on\n'
  fi
}

rotate_backups() {
  local dir base
  local -a backups=()
  local LC_COLLATE=C
  dir="$(dirname -- "$CFG")"
  base="$(basename -- "$CFG")"

  # glob в Bash сортируется лексикографически; timestamp в имени начинается с YYYYMMDD.
  shopt -s nullglob
  backups=("$dir/$base".bak.*)
  shopt -u nullglob

  if ((${#backups[@]} > BACKUP_KEEP)); then
    rm -f -- "${backups[@]:0:${#backups[@]}-BACKUP_KEEP}"
  fi
}

set_profile() {
  local profile="$1"
  local current tmp backup

  check_no_symlink_path || return 1

  current="$(current_profile)"
  if [[ "$current" == "$profile" ]]; then
    printf 'Профиль уже установлен: %s. Изменений нет.\n' "$profile"
    return 0
  fi

  tmp="$(mktemp "${CFG}.tmp.XXXXXX")"
  backup="${CFG}.bak.$(date +%Y%m%d-%H%M%S)-$$"

  if ! awk -v profile="$profile" '
    function has_profile(line, clean) {
      clean = line
      sub(/[[:space:]]*\/\/.*/, "", clean)
      return clean ~ /(^|[[:space:]])accel-profile[[:space:]]+"/
    }
    function emit_body(body, indent, final_line, clean) {
      clean = body
      sub(/[[:space:]]*\/\/.*/, "", clean)
      if (has_profile(body)) {
        sub(/accel-profile[[:space:]]+"[^"]*"/, "accel-profile \"" profile "\"", body)
        found_profile = 1
        print body
      } else {
        if (final_line && !found_profile) {
          print indent "accel-profile \"" profile "\""
          found_profile = 1
        }
        if (body ~ /[^[:space:]]/) print body
      }
    }
    {
      if (!in_mouse && $0 ~ /^[[:space:]]*mouse[[:space:]]*\{/) {
        line = $0
        prefix = line
        sub(/\{.*/, "{", prefix)
        rest = line
        sub(/^[^{]*\{/, "", rest)
        found_mouse = 1
        print prefix

        if (rest ~ /\}/) {
          body = rest
          sub(/}.*/, "", body)
          suffix = rest
          sub(/^[^}]*}/, "}", suffix)
          emit_body(body, "    ", 1)
          print suffix
        } else {
          emit_body(rest, "    ", 0)
          in_mouse = 1
        }
        next
      }

      if (in_mouse) {
        if ($0 ~ /\}/) {
          body = $0
          sub(/}.*/, "", body)
          suffix = $0
          sub(/^[^}]*}/, "}", suffix)
          emit_body(body, "    ", 1)
          print suffix
          in_mouse = 0
        } else {
          emit_body($0, "", 0)
        }
        next
      }

      print
    }
    END {
      if (!found_mouse) {
        print ""
        print "mouse {"
        print "    accel-profile \"" profile "\""
        print "}"
      }
    }
  ' "$CFG" > "$tmp"; then
    rm -f -- "$tmp"
    printf 'Не удалось подготовить конфиг; исходный файл не изменён.\n' >&2
    return 1
  fi

  if ! "$NIRI" validate -c "$tmp" >/dev/null 2>&1; then
    rm -f -- "$tmp"
    printf 'Конфиг не прошёл niri validate; исходный файл не изменён.\n' >&2
    return 1
  fi

  if ! cp -p -- "$CFG" "$backup"; then
    rm -f -- "$tmp"
    printf 'Не удалось создать резервную копию; исходный файл не изменён.\n' >&2
    return 1
  fi

  if ! chmod --reference="$CFG" "$tmp" || ! mv -f -- "$tmp" "$CFG"; then
    rm -f -- "$tmp"
    printf 'Не удалось заменить конфиг. Резервная копия: %s\n' "$backup" >&2
    return 1
  fi

  rotate_backups
  printf 'Профиль мыши обновлён: %s. Резервная копия: %s\n' "$profile" "$backup"
}

case "${1:-status}" in
  status)
    cur
    ;;
  on)
    set_profile adaptive
    ;;
  off)
    set_profile flat
    ;;
  toggle)
    if [[ "$(cur)" == "on" ]]; then
      set_profile flat
    else
      set_profile adaptive
    fi
    ;;
  *)
    printf 'Использование: %s on|off|toggle|status\n' "$(basename -- "$0")" >&2
    exit 2
    ;;
esac
