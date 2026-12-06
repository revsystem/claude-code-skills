#!/usr/bin/env bash
set -eo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="${REPO_DIR}/hooks/stop-handover-reminder.sh"
mkdir -p "${REPO_DIR}/.claude/tmp"
TMPDIR_BASE="$(mktemp -d -p "${REPO_DIR}/.claude/tmp")"
trap 'command rm -rf "${TMPDIR_BASE}"' EXIT

PASS=0
FAIL=0

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# model 名と live トークン数を与えてフックの標準出力を返す。
# セッションIDと一時設定ディレクトリを毎回分離し、開発者本人の環境変数や
# ~/.claude/settings.json の影響を受けないようにする。
run_hook() {
  local model="$1" tokens="$2" disable_1m="${3:-}" auto_compact="${4:-}" cfg_dir="${5:-}"
  local sid="test-${RANDOM}-${RANDOM}"
  local transcript="${TMPDIR_BASE}/${sid}.jsonl"
  local claude_cfg="${cfg_dir:-${TMPDIR_BASE}/cfg-${sid}}"
  mkdir -p "${claude_cfg}"
  printf '{"message":{"model":"%s","usage":{"input_tokens":%s}}}\n' "${model}" "${tokens}" > "${transcript}"
  printf '{"session_id":"%s","transcript_path":"%s","cwd":"%s"}' "${sid}" "${transcript}" "${TMPDIR_BASE}/empty-cwd" \
    | CLAUDE_CONFIG_DIR="${claude_cfg}" \
      CLAUDE_CODE_DISABLE_1M_CONTEXT="${disable_1m}" \
      CLAUDE_CODE_AUTO_COMPACT_WINDOW="${auto_compact}" \
      bash "${HOOK}"
}

# 発火の有無だけでなく reason に載るウィンドウ値も見る。
assert_window() {
  local out="$1" want="$2" desc="$3"
  case "${out}" in
    *"of ${want})"*) pass "${desc}" ;;
    "")              fail "${desc}: 発火しなかった（期待: ${want} で発火）" ;;
    *)               fail "${desc}: 期待ウィンドウ ${want} 以外の出力: ${out}" ;;
  esac
}

assert_silent() {
  [ -z "$1" ] && pass "$2" || fail "$2: 発火した: $1"
}

echo "=== Test 1: ネイティブ 1M モデルは既定（auto=400K）で 250K では発火しない ==="
assert_silent "$(run_hook claude-opus-5-5   250000)" "Opus 5.5 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-opus-5     250000)" "Opus 5 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-sonnet-5-5 250000)" "Sonnet 5.5 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-sonnet-5   250000)" "Sonnet 5 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-haiku-5-5  250000)" "Haiku 5.5 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-fable-5-2  250000)" "Fable 5.2 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-fable-5-1  250000)" "Fable 5.1 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-fable-5    250000)" "Fable 5 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-opus-4-8   250000)" "Opus 4.8 = 400K auto (250K silent)"
assert_silent "$(run_hook claude-opus-4-7   250000)" "Opus 4.7 = 400K auto (250K silent)"

echo "=== Test 2: ネイティブ 1M モデルは既定（auto=400K）の70%（280K）超えで 400000 として発火する ==="
assert_window "$(run_hook claude-opus-5-5   300000)" 400000 "Opus 5.5 = 400K auto 発火"
assert_window "$(run_hook claude-sonnet-5-5 300000)" 400000 "Sonnet 5.5 = 400K auto 発火"
assert_window "$(run_hook claude-haiku-5-5  300000)" 400000 "Haiku 5.5 = 400K auto 発火"
assert_window "$(run_hook claude-fable-5-2  300000)" 400000 "Fable 5.2 = 400K auto 発火"
assert_window "$(run_hook claude-opus-4-8   300000)" 400000 "Opus 4.8 = 400K auto 発火"

echo "=== Test 3: CLAUDE_CODE_AUTO_COMPACT_WINDOW と settings.json の 1M / カスタム指定 ==="
assert_silent "$(run_hook claude-opus-5-5 300000 "" 1000000)" "Opus 5.5 + env 1000000 は 300K で発火しない"
assert_window "$(run_hook claude-opus-5-5 800000 "" 1000000)" 1000000 "Opus 5.5 + env 1000000 は 800K で 1M 発火"
assert_window "$(run_hook claude-haiku-5-5 800000 "" 1M)"     1000000 "Haiku 5.5 + env 1M サフィックス対応"
assert_window "$(run_hook claude-sonnet-5-5 400000 "" 500k)"  500000  "Sonnet 5.5 + env 500k サフィックス対応"
assert_window "$(run_hook claude-opus-5-5 80000 "" 200)"      100000  "env 100k未満の裸数値は 100000 最小値扱い"
assert_window "$(run_hook claude-opus-5-5 300000 "" 0)"       400000  "env 0 は無効値として既定 400K にフォールバック"
assert_window "$(run_hook claude-opus-5-5 300000 "" auto)"    400000  "env auto は既定 400K にフォールバック"

CFG_MODEL_1M="${TMPDIR_BASE}/cfg-model-1m"
mkdir -p "${CFG_MODEL_1M}"
printf '{"modelSettings":{"claude-opus-5-5":{"autoCompactWindow":1000000}}}\n' > "${CFG_MODEL_1M}/settings.json"
assert_silent "$(run_hook claude-opus-5-5   300000 "" "" "${CFG_MODEL_1M}")" "modelSettings 1M 指定モデルは 300K で発火しない"
assert_window "$(run_hook claude-opus-5-5   800000 "" "" "${CFG_MODEL_1M}")" 1000000 "modelSettings 1M 指定モデルは 800K で 1M 発火"
assert_window "$(run_hook claude-sonnet-5-5 300000 "" "" "${CFG_MODEL_1M}")" 400000  "別モデルは既定 400K のまま"

CFG_TOP_600K="${TMPDIR_BASE}/cfg-top-600k"
mkdir -p "${CFG_TOP_600K}"
printf '{"autoCompactWindow":600000}\n' > "${CFG_TOP_600K}/settings.json"
assert_window "$(run_hook claude-sonnet-5-5 450000 "" "" "${CFG_TOP_600K}")" 600000 "トップレベル autoCompactWindow 600000 対応"

echo "=== Test 4: 200K 既定のモデルは 200K として発火し、上限 200K で頭打ちになる ==="
assert_window "$(run_hook claude-sonnet-4-6          300000)" 200000 "Sonnet 4.6 = 200K"
assert_window "$(run_hook claude-haiku-4-5           300000)" 200000 "Haiku 4.5 = 200K"
assert_window "$(run_hook claude-haiku-4-5-20251001  300000)" 200000 "日付付き旧 Haiku も 200K"
assert_window "$(run_hook unknown                    300000)" 200000 "未知モデルは 200K に倒す"
assert_window "$(run_hook claude-sonnet-4-5          300000)" 200000 "Sonnet 4.5 は 1M 分岐に当たらない"
assert_window "$(run_hook claude-sonnet-4-5-20250929 300000)" 200000 "日付付き旧 Sonnet も 200K"
assert_window "$(run_hook claude-opus-4-6            300000)" 200000 "Opus 4.6 = 既定200K"
assert_window "$(run_hook claude-opus-4-5            300000)" 200000 "Opus 4.5 = 200K"
assert_window "$(run_hook claude-opus-4-5-20251101   300000)" 200000 "日付付き旧 Opus も 200K"
assert_window "$(run_hook claude-sonnet-4-6 300000 "" 1M)"    200000 "200K モデルは env 1M でも 200K 上限"

echo "=== Test 5: CLAUDE_CODE_DISABLE_1M_CONTEXT=1 は全モデルを 200K に倒す ==="
assert_window "$(run_hook claude-opus-5-5   300000 1)"    200000 "Opus 5.5 + 1M無効化"
assert_window "$(run_hook claude-sonnet-5-5 300000 1)"    200000 "Sonnet 5.5 + 1M無効化"
assert_window "$(run_hook claude-haiku-5-5  300000 1)"    200000 "Haiku 5.5 + 1M無効化"
assert_window "$(run_hook claude-fable-5-2  300000 1)"    200000 "Fable 5.2 + 1M無効化"
assert_window "$(run_hook claude-opus-4-8   300000 1)"    200000 "Opus 4.8 + 1M無効化"
assert_window "$(run_hook claude-opus-5-5   300000 1 1M)" 200000 "1M無効化は env 1M より優先して 200K 上限"

echo "=== Test 6: 同一セッション2回目は抑制され、判定不能な入力ではスキップする ==="
SAME_CFG="${TMPDIR_BASE}/cfg-same"
mkdir -p "${SAME_CFG}"
SAME_TRANSCRIPT="${TMPDIR_BASE}/same.jsonl"
printf '{"message":{"model":"claude-opus-5-5","usage":{"input_tokens":300000}}}\n' > "${SAME_TRANSCRIPT}"
FIRST_OUT=$(printf '{"session_id":"same-sid","transcript_path":"%s"}' "${SAME_TRANSCRIPT}" | CLAUDE_CONFIG_DIR="${SAME_CFG}" bash "${HOOK}")
SECOND_OUT=$(printf '{"session_id":"same-sid","transcript_path":"%s"}' "${SAME_TRANSCRIPT}" | CLAUDE_CONFIG_DIR="${SAME_CFG}" bash "${HOOK}")
assert_window "${FIRST_OUT}"  400000 "同一セッション1回目は発火"
assert_silent "${SECOND_OUT}"        "同一セッション2回目はフラグファイルでスキップ"

assert_silent "$(printf '{"session_id":"x","transcript_path":"/nonexistent.jsonl"}' | CLAUDE_CONFIG_DIR="${TMPDIR_BASE}/cfg-x" bash "${HOOK}")" \
  "transcript が無ければスキップ"
assert_silent "$(printf '{"session_id":"x","stop_hook_active":true,"transcript_path":"/nonexistent.jsonl"}' | CLAUDE_CONFIG_DIR="${TMPDIR_BASE}/cfg-y" bash "${HOOK}")" \
  "stop_hook_active=true ならスキップ"

echo
echo "PASS: ${PASS}, FAIL: ${FAIL}"
[ "${FAIL}" -eq 0 ]
