#!/usr/bin/env bash
set -eo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="${CLAUDE_CODE_DIR:-${HOME}/.claude}"

# 廃止したフック・エージェント。過去の install.sh が作成した symlink を次回実行時に掃除する。
# settings.json への登録は install.sh の管理外のため、別途ユーザーが削除する必要がある。
OBSOLETE_HOOKS=("precompact-handover.sh")
# terraform-code-reviewer は revsystem/claude-code-plugins のプラグインへ移管した。
OBSOLETE_AGENTS=("terraform-code-reviewer.md")

echo "Installing from: ${REPO_DIR}"

# --- ヘルパー関数 ---

# このリポジトリが作成した廃止 symlink のみを削除する。
# readlink が REPO_DIR 配下を指すものだけ対象にし、ユーザー自作のリンクや
# 実ファイルには触れない。
# 引数: 配置先ディレクトリ, リポジトリ内のサブディレクトリ名, 廃止ファイル名...
cleanup_obsolete() {
  local dst_dir="$1" src_dir="$2" name dst
  shift 2
  for name in "$@"; do
    dst="${dst_dir}/${name}"
    if [ -L "${dst}" ] && [ "$(readlink "${dst}")" = "${REPO_DIR}/${src_dir}/${name}" ]; then
      rm "${dst}"
      echo "removed obsolete symlink: ${dst}"
    fi
  done
}

install_hook() {
  local hook="$1"
  local name
  name=$(basename "${hook}")
  local dst="${HOOKS_DST}/${name}"

  if [ -L "${dst}" ]; then rm "${dst}"
  elif [ -f "${dst}" ]; then echo "WARNING: ${dst} is a real file. Replacing with symlink." >&2; rm "${dst}"; fi

  ln -sf "${hook}" "${dst}"
  chmod +x "${hook}"
  echo "hook: ${name} -> ${dst}"
}

install_agent() {
  local agent_file="$1"
  local name
  name=$(basename "${agent_file}")
  local dst="${AGENTS_DST}/${name}"

  if [ -L "${dst}" ]; then rm "${dst}"
  elif [ -f "${dst}" ]; then echo "WARNING: ${dst} is a real file. Replacing with symlink." >&2; rm "${dst}"; fi

  ln -sf "${agent_file}" "${dst}"
  echo "agent: ${name} -> ${dst}"
}

# --- 引数なし → 全件インストール ---

if [ $# -eq 0 ]; then
  HOOKS_DST="${CLAUDE_DIR}/hooks"
  mkdir -p "${HOOKS_DST}"
  cleanup_obsolete "${HOOKS_DST}" hooks "${OBSOLETE_HOOKS[@]}"
  for hook in "${REPO_DIR}/hooks"/*.sh "${REPO_DIR}/hooks"/*.py; do
    [ -f "${hook}" ] || continue
    install_hook "${hook}"
  done

  AGENTS_DST="${CLAUDE_DIR}/agents"
  mkdir -p "${AGENTS_DST}"
  cleanup_obsolete "${AGENTS_DST}" agents "${OBSOLETE_AGENTS[@]}"
  for agent_file in "${REPO_DIR}/agents"/*.md; do
    [ -f "${agent_file}" ] || continue
    install_agent "${agent_file}"
  done

  echo "Done."
  exit 0
fi

# --- 引数あり → 選択的インストール ---

INSTALL_AGENTS=()
INSTALL_HOOKS=()

for arg in "$@"; do
  if [[ "${arg}" != *:* ]]; then
    echo "WARNING: invalid argument '${arg}' (expected TYPE:NAME format)" >&2
    continue
  fi
  type="${arg%%:*}"
  name="${arg#*:}"
  case "${type}" in
    agents) INSTALL_AGENTS+=("${name}") ;;
    hooks)  INSTALL_HOOKS+=("${name}") ;;
    *)      echo "WARNING: unknown type '${type}' (from '${arg}')" >&2 ;;
  esac
done

# agents
if [ ${#INSTALL_AGENTS[@]} -gt 0 ]; then
  AGENTS_DST="${CLAUDE_DIR}/agents"
  mkdir -p "${AGENTS_DST}"
  for name in "${INSTALL_AGENTS[@]}"; do
    agent_file="${REPO_DIR}/agents/${name}.md"
    if [ ! -f "${agent_file}" ]; then
      echo "WARNING: unknown agent '${name}'" >&2
      continue
    fi
    install_agent "${agent_file}"
  done
fi

# hooks (明示指定 + 依存解決分、重複除去)
if [ ${#INSTALL_HOOKS[@]} -gt 0 ]; then
  HOOKS_DST="${CLAUDE_DIR}/hooks"
  mkdir -p "${HOOKS_DST}"
  INSTALLED_HOOKS=""
  for name in "${INSTALL_HOOKS[@]}"; do
    echo "${INSTALLED_HOOKS}" | grep -qF "${name}" && continue
    hook="${REPO_DIR}/hooks/${name}"
    if [ ! -f "${hook}" ]; then
      echo "WARNING: hook file not found: '${name}'" >&2
      continue
    fi
    install_hook "${hook}"
    INSTALLED_HOOKS="${INSTALLED_HOOKS} ${name}"
  done
fi

echo "Done."
