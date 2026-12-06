#!/usr/bin/env bash
set -euo pipefail

# === 設定 ===========================================================
# 実効 auto-compact ウィンドウの何%で引き継ぎ（/handover）を促すか。
TRIGGER_PCT=70
# 実効ウィンドウのトークン数を強制固定したい場合のオーバーライド値。
# 空のときは Claude Code の仕様（code.claude.com/docs/en/model-config）に従い、
# 以下の優先順位で実効ウィンドウを決定する:
# 1. CONTEXT_WINDOW_OVERRIDE（Sonnet 4.6 / Opus 4.6 の [1m] 版など transcript の
#    model 名からは判別できない環境で手動固定したい場合）
# 2. CLAUDE_CODE_AUTO_COMPACT_WINDOW 環境変数（数値、または k / M サフィックス）
# 3. settings.json の modelSettings[<model>].autoCompactWindow / autoCompactWindow
# 4. モデル別の既定 auto-compact ウィンドウ:
#    - ネイティブ 1M モデル（Opus 5 系 / Sonnet 5 系 / Haiku 5.5 / Fable 5 系 /
#      Opus 4.7・4.8）は Claude Code v2.1.334 以降の既定 auto が 400K（約367Kで
#      compact 実行）のため 400000。フル 1M で使う場合は /autocompact 1M または
#      CLAUDE_CODE_AUTO_COMPACT_WINDOW=1000000 を設定すれば自動で 1000000 になる
#    - それ以外（Sonnet 4.6 以前、Opus 4.6 以前、Haiku 4.5 以前、未知モデル）と
#      CLAUDE_CODE_DISABLE_1M_CONTEXT=1 指定時は 200000
# なお 2・3 の設定値は Claude Code 本体と同様、モデルの最大コンテキストで頭打ちにする。
CONTEXT_WINDOW_OVERRIDE=""
# ====================================================================

parse_window_tokens() {
  local raw="${1:-}" n=""
  case "$raw" in
    ""|null|auto) return 1 ;;
    *[!0-9kKmM]*) return 1 ;;
  esac
  if [[ "$raw" =~ ^([0-9]+)$ ]]; then
    n="${BASH_REMATCH[1]}"
  elif [[ "$raw" =~ ^([0-9]+)[kK]$ ]]; then
    n=$(( BASH_REMATCH[1] * 1000 ))
  elif [[ "$raw" =~ ^([0-9]+)[mM]$ ]]; then
    n=$(( BASH_REMATCH[1] * 1000000 ))
  else
    return 1
  fi
  if [ "$n" -le 0 ]; then
    return 1
  fi
  if [ "$n" -lt 100000 ]; then
    n=100000
  fi
  printf '%s\n' "$n"
}

read_settings_window() {
  local model="$1" cwd="$2" cfg_dir="$3" file raw parsed
  for file in \
    "${cwd:+$cwd/.claude/settings.local.json}" \
    "${cwd:+$cwd/.claude/settings.json}" \
    "${cfg_dir}/settings.json"
  do
    [ -n "$file" ] && [ -f "$file" ] || continue
    raw=$(jq -r --arg m "$model" '(.modelSettings[$m].autoCompactWindow // .autoCompactWindow // empty)' "$file" 2>/dev/null || true)
    if parsed=$(parse_window_tokens "$raw"); then
      printf '%s\n' "$parsed"
      return 0
    fi
  done
  return 1
}

INPUT=$(cat)

# stop_hook_active=true のときは無限ループを防ぐためスキップ
STOP_HOOK_ACTIVE=$(echo "$INPUT" | jq -r '.stop_hook_active // false')
if [ "$STOP_HOOK_ACTIVE" = "true" ]; then
  exit 0
fi

SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // "unknown"')
TRANSCRIPT=$(echo "$INPUT" | jq -r '.transcript_path // ""')
HOOK_CWD=$(echo "$INPUT" | jq -r '.cwd // ""')
CLAUDE_CFG_DIR="${CLAUDE_CONFIG_DIR:-${HOME}/.claude}"

# 1セッションにつき1回だけ発火するフラグファイル（/tmp は再起動で消えるため ~/.claude/tmp 配下に置く）
FLAG_DIR="${CLAUDE_CFG_DIR}/tmp"
FLAG_FILE="${FLAG_DIR}/claude-handover-triggered-${SESSION_ID}"
if [ -f "$FLAG_FILE" ]; then
  exit 0
fi

# トランスクリプトファイルが存在しない場合はスキップ
if [ ! -f "$TRANSCRIPT" ]; then
  exit 0
fi

# --- live コンテキストのトークン数を算出 ---------------------------------
# Stop フックの入力には文脈使用率が含まれないため、トランスクリプト末尾の
# assistant メッセージが記録する usage から live コンテキスト相当を求める。
USAGE_TSV=$(jq -s -rc '
  (map(select(.message.usage? != null)) | last) as $m
  | if $m == null then empty
    else [ (($m.message.usage.input_tokens // 0)
            + ($m.message.usage.cache_read_input_tokens // 0)
            + ($m.message.usage.cache_creation_input_tokens // 0)),
           ($m.message.model // "unknown") ] | @tsv
    end
' "$TRANSCRIPT" 2>/dev/null || true)

if [ -z "$USAGE_TSV" ]; then
  exit 0
fi
IFS=$'\t' read -r CTX_TOKENS MODEL <<< "$USAGE_TSV"
if ! [[ "${CTX_TOKENS:-}" =~ ^[0-9]+$ ]] || [ "$CTX_TOKENS" -le 0 ]; then
  exit 0
fi

# --- モデルの最大コンテキストと既定 auto-compact ウィンドウの決定 ---------
if [ "${CLAUDE_CODE_DISABLE_1M_CONTEXT:-}" = "1" ]; then
  MODEL_MAX_WINDOW=200000
  DEFAULT_COMPACT_WINDOW=200000
else
  case "$MODEL" in
    # transcript には [1m] を除いた model 名が記録される
    *opus-5*|*sonnet-5*|*haiku-5*|*fable-5*|*opus-4-7*|*opus-4-8*)
      MODEL_MAX_WINDOW=1000000
      DEFAULT_COMPACT_WINDOW=400000
      ;;
    *)
      MODEL_MAX_WINDOW=200000
      DEFAULT_COMPACT_WINDOW=200000
      ;;
  esac
fi

# --- 実効ウィンドウの決定（OVERRIDE > 環境変数 > settings.json > 既定値） -
if [ -n "$CONTEXT_WINDOW_OVERRIDE" ]; then
  CONTEXT_WINDOW="$CONTEXT_WINDOW_OVERRIDE"
elif PARSED_ENV=$(parse_window_tokens "${CLAUDE_CODE_AUTO_COMPACT_WINDOW:-}"); then
  CONTEXT_WINDOW="$PARSED_ENV"
  if [ "$CONTEXT_WINDOW" -gt "$MODEL_MAX_WINDOW" ]; then
    CONTEXT_WINDOW="$MODEL_MAX_WINDOW"
  fi
elif PARSED_SETTINGS=$(read_settings_window "$MODEL" "$HOOK_CWD" "$CLAUDE_CFG_DIR"); then
  CONTEXT_WINDOW="$PARSED_SETTINGS"
  if [ "$CONTEXT_WINDOW" -gt "$MODEL_MAX_WINDOW" ]; then
    CONTEXT_WINDOW="$MODEL_MAX_WINDOW"
  fi
else
  CONTEXT_WINDOW="$DEFAULT_COMPACT_WINDOW"
fi

THRESHOLD=$(( CONTEXT_WINDOW * TRIGGER_PCT / 100 ))

if [ "$CTX_TOKENS" -gt "$THRESHOLD" ]; then
  mkdir -p "$FLAG_DIR"
  touch "$FLAG_FILE"
  USED_PCT=$(( CTX_TOKENS * 100 / CONTEXT_WINDOW ))
  cat <<EOF
{
  "decision": "block",
  "reason": "Context is getting full (~${CTX_TOKENS} tokens, ~${USED_PCT}% of ${CONTEXT_WINDOW}). Please run the /handover skill now to save the session state before context is compacted. Also consider if any non-obvious findings from this session (gotchas, new model capabilities, workflow improvements) should be added to CLAUDE.md."
}
EOF
fi

exit 0
