# スキルとフックの保守に関する知見

## ネイティブ 1M モデルの既定 auto-compact ウィンドウ

Claude Code v2.1.334 以降、ネイティブ 1M コンテキストを持つモデル（Opus 5 系、Sonnet 5 系、Haiku 5.5、Fable 5 系、Opus 4.7・4.8）の既定 `auto` auto-compact ウィンドウは 1M ではなく 400K（約 367K トークンで compact 実行）になっている。Stop フックで 1M の 70%（700K）を固定閾値にすると、フル 1M を明示設定していない環境では compact が先に走って `/handover` リマインドが届かない。`hooks/stop-handover-reminder.sh` では `CONTEXT_WINDOW_OVERRIDE`、`CLAUDE_CODE_AUTO_COMPACT_WINDOW`、`settings.json` の `modelSettings[<model>].autoCompactWindow` / `autoCompactWindow`、モデル既定値（ネイティブ 1M は 400K、それ以外と `CLAUDE_CODE_DISABLE_1M_CONTEXT=1` は 200K）の順で実効ウィンドウを解決し、環境変数と `settings.json` の値はモデルの最大コンテキストで頭打ちにする。

## SKILL.md の変数展開とフロントマターの効く範囲

`SKILL.md` 本文と `allowed-tools` の `Bash(...)` では `${CLAUDE_SKILL_DIR}` がスキルディレクトリへ展開される。一方で本文中の `$ARGUMENTS` や `$0` も起動時に引数へ置換されるため、地の文で変数名を説明するときは `\$ARGUMENTS` とエスケープし、実引数の受け皿は独立行で置く。

スキルフロントマターの `model` はユーザーが `/name` で明示実行したターンにだけ効き、自然言語で自律呼び出しされたときは無視されてセッションのモデルが使われる。自律発火を主用途とするスキルに `model: sonnet` を書くと、明示実行したときだけ意図せずダウングレードされる。`allowed-tools` の権限付与もスキルを起動したターンの終了時（次のユーザーメッセージ送信時）に解除されるため、複数ターンにまたがる承認ゲート後のコマンド実行までは維持されない。

## Backlog CLI bee のフラグ差異と見出し属性

`bee 1.2.0` では `bee document edit <id> --body-file <file>` で既存ドキュメントの本文を更新できるが、`bee document create`、`bee issue create`、`bee pr create` には `--body-file` や `--description-file` が無い。作成時は `.claude/tmp/` に書き出したファイルを `-b "$(cat ...)"` または `-d "$(cat ...)"` で渡す。

`bee document view <id> --json plain | jq -r .plain` が返す Pandoc Markdown には `{#H-1}` などの見出し属性が含まれる。変更しない見出しからこの属性を落として `bee document edit` に渡すと見出し ID が消えてアンカーリンクが壊れるため、属性を残したまま編集する。
