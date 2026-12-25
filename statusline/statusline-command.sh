#!/usr/bin/env bash
# Claude Code status line: one colourful line.
#   dir  branch  |  model effort ctx-size  |  ctx 5h 7d meters
# Input: JSON on stdin.

input=$(cat)

# One jq call; unit-separator delimited so empty fields survive `read`.
IFS=$'\x1f' read -r cwd model effort size ctx r5 r7 < <(
  jq -r '[
    (.workspace.current_dir // .cwd // ""),
    (.model.display_name // ""),
    (.effort.level // ""),
    (.context_window.context_window_size // ""),
    (.context_window.used_percentage // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.seven_day.used_percentage // "")
  ] | map(tostring) | join("\u001f")' <<<"$input"
)

R=$'\033[0m'; B=$'\033[1m'; D=$'\033[38;5;243m'
fg() { printf '\033[38;5;%sm' "$1"; }
SEP="${D} │ ${R}"

# Directory, ~-shortened
dir="$cwd"; case "$cwd" in "$HOME"*) dir="~${cwd#"$HOME"}" ;; esac
out="$(fg 81)${B}▸ ${dir}${R}"

# Git branch + dirty marker
if branch=$(GIT_OPTIONAL_LOCKS=0 git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null || GIT_OPTIONAL_LOCKS=0 git -C "$cwd" rev-parse --short HEAD 2>/dev/null); then
  out+="  $(fg 114)⎇ ${branch}${R}"
  [ -n "$(GIT_OPTIONAL_LOCKS=0 git -C "$cwd" status --porcelain -uno 2>/dev/null | head -c1)" ] && out+="$(fg 215)*${R}"
fi

# Model (Opus is highlighted so expensive sessions stand out), effort, window size
if [ -n "$model" ]; then
  case "$model" in
    *Opus*|*opus*) m="$(fg 203)${B}✦ ${model}${R}" ;;
    *) m="$(fg 141)${B}✦ ${model}${R}" ;;
  esac
  [ -n "$effort" ] && m+=" $(fg 212)${effort}${R}"
  if [ -n "$size" ]; then
    if [ "$size" -ge 1000000 ]; then w="$((size / 1000000))M"; else w="$((size / 1000))k"; fi
    m+=" $(fg 109)${w}${R}"
  fi
  out+="${SEP}${m}"
fi

# Meter: 8-cell bar, own hue until 80% (orange) / 95% (red)
meter() { # label percent hue
  local p; p=$(printf '%.0f' "$2")
  local c=$3; [ "$p" -ge 80 ] && c=208; [ "$p" -ge 95 ] && c=196
  local n=$(((p * 8 + 50) / 100)) i bar="" rest=""
  for ((i = 0; i < 8; i++)); do if [ $i -lt $n ]; then bar+="▰"; else rest+="▱"; fi; done
  printf '%s%s %s%s%s%s%s %s%%%s' "$D" "$1" "$(fg "$c")" "$bar" "$D" "$rest" "$R" "$p" "$R"
}
meters=()
[ -n "$ctx" ] && meters+=("$(meter ctx "$ctx" 45)")
[ -n "$r5" ] && meters+=("$(meter 5h "$r5" 177)")
[ -n "$r7" ] && meters+=("$(meter 7d "$r7" 78)")
if [ ${#meters[@]} -gt 0 ]; then
  out+="${SEP}${meters[0]}"
  for m in "${meters[@]:1}"; do out+="  ${m}"; done
fi

printf '%b' "$out"
