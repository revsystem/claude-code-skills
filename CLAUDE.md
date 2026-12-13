# claude-code-skills

## Project structure

- `skills/` - Skill plugins (slash commands). Installed via `gh skill`.
- `agents/` - Agent definitions (.md files). Symlinked to `~/.claude/agents/` by install.sh.
- `hooks/` - Hook scripts (.sh and .py files). Symlinked to `~/.claude/hooks/` by install.sh.
- `.claude/docs/` - Design specs and implementation plans (committed to git).
- `.claude/handovers/` - Session handover notes (committed to git).
- `.claude/lessons/` - Project-specific lessons on skill, agent, and hook maintenance (committed to git).

## Install

`bash install.sh` creates symlinks from ~/.claude/{agents,hooks} to this repo.
`bash install.sh TYPE:NAME ...` で個別インストール（例: `agents:a11y-reviewer hooks:stop-handover-reminder.sh`）。
`gh skill install revsystem/claude-code-skills --agent claude-code --scope user` でスキルをインストール。

## gh skill の注意点

- `gh skill install` は `~/.claude/skills/` にファイルをコピーする（シンボリックリンクではない）。`installed_plugins.json` には登録されない（プラグイン管理とは別系統）。
- 新バージョンの配布には GitHub Release の作成が必須。`gh skill install` / `gh skill update` は git tag ではなく Release の Latest を解決するため、タグを push しただけでは旧バージョンが配布され続け、新スキルは `skill not found` になる。タグ作成後に `gh release create <tag>` まで実行すること（タグ直指定なら `--pin <tag>` で取得できる）。
- リリースタグは必ずリモート main と同期したローカルから作成する。リモートより遅れたローカルでタグを切ると、リモートにマージ済みの変更を含まない古いコミットを指してしまう。`gh skill update` はタグのツリーSHAで差分を判定するため、古いコミットを指したタグからは新コンテンツが降りてこない。タグ作成前に `git pull`（または `git fetch` 後に最新コミットSHAを確認）すること。
- Claude Code の auto mode では、タグの push と `gh release create` が Create Public Surface、PR のマージが Merge Without Review の理由で拒否される（2026-11-11 に観測）。PR の作成までを Claude が行い、マージ・タグ・Release のコマンドはユーザーが `!` で実行する。その後の `git pull`、`gh skill update` と反映の確認は Claude が行う。
- Claude のシェルは対話できないので、`gh skill update <name>` は更新を一覧するだけで適用しない。`gh skill update --all` で適用する（2026-11-11 確認）。

## Testing

- `bash tests/test_install.sh` — install.sh の回帰テスト（CLAUDE_CODE_DIR 環境変数で出力先をオーバーライド）
- `bash tests/test_handover_hook.sh` — stop-handover-reminder.sh の回帰テスト（model 名・auto-compact 設定 → 実効ウィンドウ判定）
- `uv run --no-project --with pytest pytest tests/test_claude_resume_osc7577.py` — claude-resume-osc7577.py の単体テスト（OSC 7577 報告の組み立てと mac、イベントごとの報告・消去の判定）
- `claude plugin validate skills` / `claude plugin validate agents` — SKILL.md およびエージェント定義のフロントマター・構成検証

## Skill authoring rules

- `~/.claude/skills/` や `.claude/skills/` 配下の `SKILL.md` はファイル監視でセッション中もライブ反映される（未反映時は `/reload-skills`）。ただし本リポジトリのスキルは `gh skill` でコピー配置され、さらに一度呼び出したスキル本文は会話履歴に残るため、更新後の動作確認は `gh skill` で反映したうえで新セッションで行う。
- 付属ファイル（`assets/`、`references/`、`scripts/`）は相対パスではなく `${CLAUDE_SKILL_DIR}/...` で参照する。作業ディレクトリが変わっても解決が壊れない。
- `SKILL.md` 本文中の `$ARGUMENTS` や `$0` は起動時に引数文字列へ置換される。引数を受け取る箇所は `起動時の引数: $ARGUMENTS` のように独立させ、説明文の中で変数名そのものを表記したい場合は `\$ARGUMENTS` とエスケープする。
- 組み込みの `Explore` / `Plan` サブエージェントは `Write` / `Edit` を持たない読み取り専用であり、`CLAUDE.md` も読み込まずに起動する。サブエージェントに成果物ファイルの直接書き込みを指示せず、親セッションで統合執筆する。

## Agent authoring rules

- Agent frontmatter `mcpServers` uses mapping format (key → attributes), NOT list format.
- Setting a `tools` allowlist excludes MCP tools unless listed. `mcpServers` connects the server, but the allowlist gates callable tools — add `mcp__<server-name>` (whole server) or `mcp__<server-name>__<tool>` for each MCP server the agent needs. Omitting `tools` inherits all tools including MCP.
- This repo ships user-level agents (bare server names like `mcp__aws-documentation-mcp-server`). In plugin scope, MCP names are namespaced `mcp__plugin_<plugin-name>_<server-name>__<tool>`, coupling the allowlist to the plugin/marketplace name (breaks on rename). For plugin agents prefer `disallowedTools: Write, Edit` (MCP auto-inherited, read-only preserved) over a `tools` allowlist; for user agents the bare-name allowlist stays cleaner.
- Skills frontmatter does NOT support `mcpServers`. MCP-dependent tools must be agents.
- Agent `description` text determines when Claude autonomously spawns it — wording matters.
- Agents placed in `~/.claude/agents/` need no settings.json changes to be spawn-eligible.

## Working files

- `.claude/docs/`, `.claude/handovers/`, and `.claude/lessons/` are committed to git and tracked in this repository.
