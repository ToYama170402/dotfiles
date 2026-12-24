#!/usr/bin/env bash
set -euo pipefail

# -p で選択中の文字列（primary selection）を取得し、前後の空白や改行を除去
raw="$(wl-paste -p --no-newline 2>/dev/null | tr -d '\r\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
[ -z "$raw" ] && exit 0

# 前後の記号を軽く削り、小文字化用の基準語を作る
word="$(printf '%s' "$raw" | sed 's/^[^[:alnum:]]*//;s/[^[:alnum:]]*$//')"
[ -z "$word" ] && exit 0
lower="${word,,}"

# sdcv検索関数（ヒットしたら本文を標準出力に出して0を返す）
lookup() {
  local target="$1"
  local out
  out="$(sdcv -n --exact-search "$target" 2>/dev/null || true)"
  # 見つからない場合は "Nothing similar to ..." が返るため除外
  if [ -n "$out" ] && ! printf '%s' "$out" | grep -q '^Nothing similar to'; then
    printf '%s' "$out" | sed '1,3d' | head -n 10
    return 0
  fi
  return 1
}

# 1. まずはそのまま検索
matched_word="$word"
if ! result="$(lookup "$word")"; then
  # 2. ヒットしない場合、活用形を剥がした候補を順に試す
  candidates=()

  # 小文字化した語自体が未検索なら先に追加
  [ "$lower" != "$word" ] && candidates+=("$lower")

  # -ies -> -y (studies -> study)
  [[ "$lower" =~ ies$ ]] && candidates+=("${lower%ies}y")
  # -es -> "" (boxes -> box, watches -> watch)
  [[ "$lower" =~ es$ ]] && candidates+=("${lower%es}")
  # -s -> "" (books -> book, runs -> run)
  [[ "$lower" =~ s$ && ! "$lower" =~ ss$ ]] && candidates+=("${lower%s}")

  # -ied -> -y (studied -> study)
  [[ "$lower" =~ ied$ ]] && candidates+=("${lower%ied}y")
  # -ed -> "" / -e (played -> play, loved -> love)
  [[ "$lower" =~ ed$ ]] && candidates+=("${lower%ed}" "${lower%ed}e")
  # 子音重ね + -ed (stopped -> stop)
  [[ "$lower" =~ ([^aeiou])\1ed$ ]] && candidates+=("${lower%???}")

  # -ing -> "" / -e (playing -> play, making -> make)
  [[ "$lower" =~ ing$ ]] && candidates+=("${lower%ing}" "${lower%ing}e")
  # 子音重ね + -ing (running -> run)
  [[ "$lower" =~ ([^aeiou])\1ing$ ]] && candidates+=("${lower%????}")

  result=""
  for cand in "${candidates[@]}"; do
    [ -z "$cand" ] && continue
    if result="$(lookup "$cand")"; then
      matched_word="$cand"
      break
    fi
  done
fi

if [ -n "$result" ]; then
  if [ "$matched_word" != "$word" ]; then
    notify-send -u critical -t 0 "$word → $matched_word" "$result"
  else
    notify-send -u critical -t 0 "$word" "$result"
  fi
else
  notify-send -u low -t 3000 "$word" "該当する項目が見つからない"
fi

