---
name: create-issue-pr
description: >
  Create a GitHub Issue, push the branch, and open a PR linked to the
  Issue (Closes #N) in one gated workflow, enforcing the issue-first
  convention — never opens a standalone PR. Presents drafts of the
  Issue and PR bodies for user approval before writing anything to the
  remote. The Issue is the single source of truth for test items.
disable-model-invocation: true
argument-hint: "[Issue番号または関連キーワード]"
allowed-tools: Bash(git status *), Bash(git branch *), Bash(git log *), Bash(git fetch *), Bash(git remote *), Bash(git check-ignore *), Bash(gh label list *), Bash(gh issue list *), Bash(gh repo view *), Bash(gh auth status *)
---

# Issue先行PR作成

## 概要

「PRを作る前に対応するIssueを先に作成し、PRをIssueに紐付ける」運用を自動化するスキル。単独でPRだけを作る操作は行わない。

IssueとPRはリモートの共有状態であり、一度作成すると編集しても履歴が残る。このため、実際に `gh issue create` / `gh pr create` を実行する前に、必ずタイトルと本文の下書きを提示してユーザーの承認を取る。承認なしにリモートへ書き込まない。この承認ゲートを手順の中心（手順3）に置いている。

## 手順

起動時の引数: $ARGUMENTS

### 1. 前提条件を確認する

リモートを最新化したうえで、作業ブランチ・既定ブランチとの差分・push 先の状態を確かめてから始める。

```bash
git fetch origin
default_branch=$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name)
git branch --show-current
git status --short
git log --oneline "origin/${default_branch}..HEAD"
git log --oneline "HEAD..origin/${default_branch}"
git remote -v
gh auth status
gh repo view --json nameWithOwner,visibility
```

- 既定ブランチ名は `refs/remotes/origin/HEAD` から読まず、GitHub に問い合わせる。`origin/HEAD` は clone 時に作られたまま `git fetch` では更新されないため、既定ブランチの改名後も古い名前を指し続ける。
- 既定ブランチ（`main` / `master` 等）にいる場合はここで停止し、先に作業ブランチを作成する。
- PRに載せるべき変更が未コミットのまま残っている場合、先にコミットするかユーザーに確認する。
- PR対象のコミットが1つも無い場合は、その旨を伝えて停止する。
- `HEAD..origin/${default_branch}` に出力があり既定ブランチから遅れている場合、触っているファイルの競合有無を確認し、必要に応じて rebase / merge で追従してから進める。
- リポジトリが `PUBLIC` の場合は、利用中のアカウント・リモート URL を確認したうえで手順3の承認提示に明記し、非公開リポジトリ名や内部経緯を本文・コミットメッセージに含めない。

### 2. 対応するIssueがまだ無いか確認する

起動時の引数に既存の Issue 番号やキーワードが渡されている場合はそれを優先して確認する。

```bash
gh issue list --search "<関連キーワード>"
```

- 該当する既存Issueが1件に定まる場合は、新規作成せずその番号を使う（手順3ではPR下書きのみ提示し、手順4をスキップする）。
- 複数ヒットして判断が割れる場合は、候補を一覧提示してユーザーに選ばせる。勝手に選ばない。

### 3. IssueとPRの下書きを提示し、承認を取る（ゲート）

リポジトリに存在するラベルを確認する。

```bash
gh label list
```

`${CLAUDE_SKILL_DIR}/assets/issue-template.md` と `${CLAUDE_SKILL_DIR}/assets/pr-template.md` を読み、それぞれの雛形に従ってIssue本文とPR本文の下書きを作成する。Issueのタイトル・ラベル・本文、PRのタイトル・本文（公開リポジトリの場合は push 先とアカウント情報も添える）を揃えて一度に提示し、承認を得てから次へ進む。修正指示があれば反映して再提示する。

テスト項目はIssue側にのみ置く。PR本文はSummaryと `Closes #<N>` を核とし、同じチェックリストをIssueとPRに二重管理しない（実行結果の反映箇所が2つに分かれ、更新漏れの温床になるため）。複数のIssueを閉じる場合は `Closes #38, #39` のようにカンマでつながず、1行ずつ個別に `Closes #38` / `Closes #39` と書く（2件目以降が自動クローズされない事故を防ぐ）。

PR本文の `Closes #<N>` は、新規Issueを作る場合はこの時点で番号が未確定のためプレースホルダのままでよい（手順6で埋める）。

Issue本文・PR本文・コミットメッセージのいずれにも、Claude Code のセッションURL（`https://claude.ai/code/session_...`）や `Co-Authored-By` トレーラを含めない。

### 4. Issueを作成する

本文はコマンドライン引数に直書きせず、一時ファイル経由の `--body-file` で渡す（バッククォートのシェル展開事故やフックの誤反応を防ぐ）。一時ファイル置き場は `.claude/tmp/` とし、`git check-ignore -q .claude/tmp/` で追跡対象外であることを確かめてから `Write` ツールで書き出す（追跡対象なら `.git/info/exclude` に足す）。

承認された内容を `.claude/tmp/issue-body.md` に書き出し、出力URLの末尾からIssue番号を機械的に取得する（目視転記による取り違えを防ぐ）。

```bash
mkdir -p .claude/tmp
git check-ignore -q .claude/tmp/
issue_url=$(gh issue create --title "<タイトル>" --label "<ラベル>" --body-file .claude/tmp/issue-body.md)
echo "${issue_url##*/}"
```

Bash の呼び出しごとにシェルが変わり変数は残らないため、以降の手順では、ここで得た番号（既存Issueを使う場合は手順2で定めた番号）をコマンドに直接書く。

### 5. ブランチをpushする

```bash
git push -u origin "$(git branch --show-current)"
```

pushが拒否された場合（リモートに別の履歴がある等）は、`--force` で押し切らず、状況を報告して指示を仰ぐ。

### 6. Issueに紐付いたPRを作成する

手順3で承認されたPR本文の `Closes #<N>` に手順4のIssue番号を埋めて `.claude/tmp/pr-body.md` に `Write` ツールで書き出し、`--body-file` で作成する。

```bash
gh pr create --title "<PRタイトル>" --body-file .claude/tmp/pr-body.md
```

`Closes #<N>` を本文に含めることで、PRマージ時にIssueが自動クローズされる。

### 7. テスト結果をIssueに反映する

Issueの「テスト項目」にチェックリストを書いた場合、テストを実際に実行してから反映する。`gh issue edit --body-file` は本文全体を置き換えるので、手元に残った一時ファイルは使わず、直前にリモートの現在の本文を取得し、該当項目にだけチェックを付けて書き戻す。既存Issueを使った場合は手順4の一時ファイルが無いか別のIssueのものであり、新規作成した場合も作成後にリモートで本文が編集されている可能性があるため。

```bash
gh issue view <N> --json body -q .body >| .claude/tmp/issue-body.md
```

取得コマンドが失敗したとき、またはファイルが空のときは、書き戻さずに止まって報告する（空の本文で Issue を上書きしてしまうため）。取得できたら、該当項目のチェックボックスだけを `Edit` ツールで `[x]` にしてから書き戻す。

```bash
gh issue edit <N> --body-file .claude/tmp/issue-body.md
```

実行コマンドと結果を `gh issue comment` で残してもよい。この時点で未実施の項目が残る場合は、チェックせずその旨をユーザーに伝えて締める。

## 注意（Gotchas）

- 承認ゲート（手順3）を飛ばしてリモートに書き込まない。実行モードがautoでも、Issue・PRの作成と公開リポジトリへの push は人間の承認を要する操作として扱う。
- `allowed-tools` の事前許可は `/create-issue-pr` を起動したターンの終了時（次のユーザーメッセージ送信時）に解除される。手順3で下書きを提示して承認を受けた後のターンでは、通常の権限設定に従って作成・push コマンドが実行される。
- チェックリストは実行した証拠（コマンドと出力）があるものだけチェックする。未実施のままチェックしない。
- このスキルは `disable-model-invocation: true` のため自動発火せず、起動は `/create-issue-pr` の明示実行のみ。Issue先行の運用自体を常用したいプロジェクトでは、CLAUDE.mdに「PRを作成する際は対応するIssueを先に作成し紐付ける（/create-issue-pr を使う）」と明記しておく。
