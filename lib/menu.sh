# Меню со стрелками. Использование: menu "Заголовок" ПЕРЕМЕННАЯ "вариант 1" "вариант 2" ...
# Стрелки вверх/вниз (или j/k), Enter — выбрать. Без терминала берётся первый вариант.
menu() {
  local title="$1" __var="$2"; shift 2
  local opts=("$@") sel=0 key i n=${#opts[@]}
  if [[ ! -t 0 ]]; then printf -v "$__var" '%s' "${opts[0]}"; return; fi
  tput civis 2>/dev/null || true
  echo "$title"
  while true; do
    for i in "${!opts[@]}"; do
      if ((i == sel)); then printf '  \e[7m> %s\e[0m\n' "${opts[i]}"; else printf '    %s\n' "${opts[i]}"; fi
    done
    IFS= read -rsn1 key || true
    if [[ "$key" == $'\e' ]]; then read -rsn2 -t 0.1 key || key=esc; fi
    case "$key" in
      '[A'|k) sel=$(( (sel - 1 + n) % n ));;
      '[B'|j) sel=$(( (sel + 1) % n ));;
      '')     break;;
    esac
    printf '\e[%dA' "$n"
  done
  tput cnorm 2>/dev/null || true
  printf -v "$__var" '%s' "${opts[sel]}"
}
