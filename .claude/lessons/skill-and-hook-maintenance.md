# スキルとフックの保守に関する知見

## ネイティブ 1M モデルの既定 auto-compact ウィンドウ

Claude Code v2.1.334 以降、ネイティブ 1M コンテキストを持つモデル（Opus 5 系、Sonnet 5 系、Haiku 5.5、Fable 5 系、Opus 4.7・4.8）の既定 `auto` auto-compact ウィンドウは 1M ではなく 400K（約 367K トークンで compact 実行）になっている。Stop フックで 1M の 70%（700K）を固定閾値にすると、フル 1M を明示設定していない環境では compact が先に走って `/handover` リマインドが届かない。`hooks/stop-handover-reminder.sh` では `CONTEXT_WINDOW_OVERRIDE`、`CLAUDE_CODE_AUTO_COMPACT_WINDOW`、`settings.json` の `modelSettings[<model>].autoCompactWindow` / `autoCompactWindow`、モデル既定値（ネイティブ 1M は 400K、それ以外と `CLAUDE_CODE_DISABLE_1M_CONTEXT=1` は 200K）の順で実効ウィンドウを解決し、環境変数と `settings.json` の値はモデルの最大コンテキストで頭打ちにする。

## SKILL.md の変数展開とフロントマターの効く範囲

`SKILL.md` 本文と `allowed-tools` の `Bash(...)` では `${CLAUDE_SKILL_DIR}` がスキルディレクトリへ展開される。一方で本文中の `$ARGUMENTS` や `$0` も起動時に引数へ置換されるため、地の文で変数名を説明するときは `\$ARGUMENTS` とエスケープし、実引数の受け皿は独立行で置く。

スキルフロントマターの `model` はユーザーが `/name` で明示実行したターンにだけ効き、自然言語で自律呼び出しされたときは無視されてセッションのモデルが使われる。自律発火を主用途とするスキルに `model: sonnet` を書くと、明示実行したときだけ意図せずダウングレードされる。`allowed-tools` の権限付与もスキルを起動したターンの終了時（次のユーザーメッセージ送信時）に解除されるため、複数ターンにまたがる承認ゲート後のコマンド実行までは維持されない。

## Backlog CLI bee のフラグ差異と見出し属性

`bee 1.2.0` では `bee document edit <id> --body-file <file>` で既存ドキュメントの本文を更新できるが、`bee document create`、`bee issue create`、`bee pr create` には `--body-file` や `--description-file` が無い。作成時は `.claude/tmp/` に書き出したファイルを `-b "$(cat ...)"` または `-d "$(cat ...)"` で渡す。

`bee document view <id> --json plain | jq -r .plain` が返す Pandoc Markdown には `{#H-1}` などの見出し属性が含まれる。変更しない見出しからこの属性を落として `bee document edit` に渡すと見出し ID が消えてアンカーリンクが壊れるため、属性を残したまま編集する。

## 複数の手順にまたがるスキルのコマンド記述

Claude Code の Bash ツールは呼び出しごとにシェルが変わり、シェル変数が引き継がれない。手順4で `issue_number=...` と代入し、手順7で `"$issue_number"` を参照するような書き方は、手順7で空の値になる。手順をまたぐ値は、その場で出力させてから、後続のコマンドに直接書くよう指示する（#130）。

本文全体を置き換えるコマンド（`gh issue edit --body-file` など）に、前の手順で書き出した一時ファイルを再利用させない。既存の Issue を使う経路ではファイルが無いか、別の Issue の本文が残っている。書き戻す直前にリモートから現在の本文を取り直す。取得に失敗するとリダイレクト先に空のファイルが残るので、失敗か空なら書き戻さずに止まるよう書く。

`git fetch` は `origin/<branch>` を更新するだけで、ローカルの既定ブランチも、すでにある `refs/remotes/origin/HEAD` も更新しない。作業ブランチは `git switch -c <name> --no-track origin/<default>` で切るよう書き（`--no-track` が無いと upstream が既定ブランチになり、素の `git push` が失敗するか既定ブランチへ向かう）、既定ブランチ名は `gh repo view --json defaultBranchRef` か `git remote show origin` で問い合わせる。

## hc で codex をレビュー役にするとき

`hc run` で起動した codex は、初めてのフォルダでは信頼確認のダイアログで止まる。答えは保存されるので、ユーザーに確認してから進める。読み取り専用のサンドボックスで動くと `hc send` が失敗し、報告が届かない。`hc wait` で終了を待ち、`hc read --lines 0 <名前>` で画面から結果を読む（2026-12-23、codex-cli 0.177.4）。
