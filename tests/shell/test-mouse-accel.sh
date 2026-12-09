#!/usr/bin/env bash
# Изолированные regression-тесты для scripts/mouse-accel.sh.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$REPO_DIR/scripts/mouse-accel.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TEST_DIR"' EXIT

mkdir -p "$TEST_DIR/bin" "$TEST_DIR/home"
cat > "$TEST_DIR/bin/niri" <<'MOCK_NIRI'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == validate && "${2:-}" == -c && -f "${3:-}" ]] || exit 2
[[ "${MOCK_NIRI_FAIL:-0}" != 1 ]]
MOCK_NIRI
chmod +x "$TEST_DIR/bin/niri"

export PATH="$TEST_DIR/bin:$PATH"
export HOME="$TEST_DIR/home"
export XDG_CONFIG_HOME="$HOME/.config-reios"
mkdir -p "$XDG_CONFIG_HOME/niri"
CFG="$XDG_CONFIG_HOME/niri/config.kdl"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$1"; }

# Однострочный KDL: статус, off, toggle, no-op.
printf 'input {}\nmouse { accel-profile "adaptive" }\n' > "$CFG"
[[ "$("$SCRIPT" status)" == on ]] || fail 'status для adaptive в одной строке'
"$SCRIPT" off >/dev/null
[[ "$("$SCRIPT" status)" == off ]] || fail 'переключение одной строки в flat'
grep -q 'accel-profile "flat"' "$CFG" || fail 'flat записан в конфиг'
"$SCRIPT" toggle >/dev/null
[[ "$("$SCRIPT" status)" == on ]] || fail 'toggle обратно в adaptive'
before="$(find "$(dirname "$CFG")" -maxdepth 1 -name 'config.kdl.bak.*' | wc -l)"
"$SCRIPT" on >/dev/null
after="$(find "$(dirname "$CFG")" -maxdepth 1 -name 'config.kdl.bak.*' | wc -l)"
[[ "$before" == "$after" ]] || fail 'no-op создал лишний бэкап'
pass 'однострочный mouse block, status, toggle и no-op'

# Многострочный KDL без accel-profile.
cat > "$CFG" <<'MULTILINE'
input {}
mouse {
    accel-speed 0.0
}
MULTILINE
"$SCRIPT" off >/dev/null
grep -q 'accel-profile "flat"' "$CFG" || fail 'профиль не добавлен в многострочный блок'
grep -q 'accel-speed 0.0' "$CFG" || fail 'соседняя настройка была потеряна'
pass 'многострочный mouse block сохраняет соседние настройки'

# Если блока mouse нет, добавить его.
printf 'input {}\n' > "$CFG"
"$SCRIPT" off >/dev/null
grep -q '^mouse {' "$CFG" || fail 'mouse block не создан'
grep -q 'accel-profile "flat"' "$CFG" || fail 'профиль не добавлен в новый блок'
pass 'создание отсутствующего mouse block'

# При неудаче validate исходный файл и бэкапы не меняются.
rm -f -- "$XDG_CONFIG_HOME/niri"/config.kdl.bak.*
printf 'mouse { accel-profile "adaptive" }\n' > "$CFG"
original="$(cat "$CFG")"
if MOCK_NIRI_FAIL=1 "$SCRIPT" off >/dev/null 2>&1; then
  fail 'скрипт принял конфиг при ошибке niri validate'
fi
[[ "$(cat "$CFG")" == "$original" ]] || fail 'исходный файл изменился при ошибке validate'
[[ "$(find "$(dirname "$CFG")" -maxdepth 1 -name 'config.kdl.bak.*' | wc -l)" -eq 0 ]] || fail 'бэкап создался до успешной валидации'
pass 'неудачная валидация не меняет оригинал'

# Симлинк на файл не заменяется и не редактируется.
printf 'mouse { accel-profile "adaptive" }\n' > "$TEST_DIR/real-config.kdl"
rm -rf -- "$XDG_CONFIG_HOME/niri"
mkdir -p "$XDG_CONFIG_HOME/niri"
ln -s "$TEST_DIR/real-config.kdl" "$CFG"
if "$SCRIPT" off >/dev/null 2>&1; then fail 'симлинк config.kdl не был отклонён'; fi
[[ -L "$CFG" ]] || fail 'симлинк config.kdl был заменён'
grep -q adaptive "$TEST_DIR/real-config.kdl" || fail 'цель симлинка была изменена'
pass 'защита от симлинка на config.kdl'

# Симлинк на родительский каталог тоже отклоняется.
rm -rf -- "$XDG_CONFIG_HOME/niri" "$TEST_DIR/target-niri"
mkdir -p "$TEST_DIR/target-niri"
printf 'mouse { accel-profile "adaptive" }\n' > "$TEST_DIR/target-niri/config.kdl"
ln -s "$TEST_DIR/target-niri" "$XDG_CONFIG_HOME/niri"
if "$SCRIPT" off >/dev/null 2>&1; then fail 'симлинк каталога niri не был отклонён'; fi
grep -q adaptive "$TEST_DIR/target-niri/config.kdl" || fail 'файл в каталоге-цели был изменён'
pass 'защита от симлинка на родительский каталог'

# Ротация оставляет не более пяти последних бэкапов.
rm -f -- "$XDG_CONFIG_HOME/niri"
mkdir -p "$XDG_CONFIG_HOME/niri"
printf 'mouse { accel-profile "adaptive" }\n' > "$CFG"
for i in 1 2 3 4 5 6 7; do
  : > "$XDG_CONFIG_HOME/niri/config.kdl.bak.2026010${i}-000000-1"
done
"$SCRIPT" off >/dev/null
count="$(find "$(dirname "$CFG")" -maxdepth 1 -name 'config.kdl.bak.*' | wc -l)"
[[ "$count" -eq 5 ]] || fail "после ротации осталось $count бэкапов вместо 5"
pass 'ротация резервных копий (максимум 5)'
