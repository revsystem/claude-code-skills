# Claude Code Skills - 個人スキル・フック管理リポジトリ

[![Claude Code](https://img.shields.io/badge/Claude%20Code-Skills-blue)](https://docs.claude.com/en/docs/claude-code/overview)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

Claude Code のパーソナルスキル、エージェント、フックスクリプトを Git 管理するリポジトリです。スキルは `gh skill install` でインストールし、`~/.claude/skills/` にファイルがコピーされます。エージェントとフックは `install.sh` でインストールし、`~/.claude/agents/` および `~/.claude/hooks/` にシンボリックリンクが作成されてリポジトリ上の変更が即時反映されます。

## スキル一覧

| スキル | 概要 | 使い方 | 備考 |
|--------|------|--------|------|
| `handover` | セッション終了時に構造化された引き継ぎノートを生成し、次セッションへの文脈継続を支援する | `/handover` または「引き継ぎノートを生成して」 | Stop フックと連携 |
| `research-plan-annotate` | 実装前に「設計 → 調べる → 計画する → 注釈で磨く」を回し、`spec.md` / `research.md` / `plan.md` を成果物とする | `/research-plan-annotate [タスクの説明]` | |
| `implement-verify-record` | plan.md のユニットをリスク別ゲートで区切りながら実装・検証し、`result.md` を記録する | `/implement-verify-record [トピック名]` | research-plan-annotate と連携 |
| `create-issue-pr` | 「Issue先に作成 → PRをIssueに紐付ける」運用を自動化。単独PR作成は行わない | `/create-issue-pr` | Issue・PR作成前に下書きの承認ゲートあり |
| `backlog-create-issue` | Backlog の課題本文の書き方と、親子課題・Phase分割の切り方 | 「Backlog課題を作成して」など自然言語 | `using-bee` 前提。備考欄下記参照 |
| `backlog-git-workflow` | Backlog Git でのブランチ・コミット・プルリクエストの進め方 | 「プルリクエストを作成して」など自然言語 | `using-bee` 前提。備考欄下記参照 |
| `backlog-create-document` | Backlog のドキュメントの書き方。ヘッダで元の課題と前提資料を示し、本文を判断に要る分量に絞る | 「Backlogドキュメントを作成して」など自然言語 | `using-bee` 前提。備考欄下記参照 |
| `herdr-delegate-to-agents` | 同一 herdr ワークスペースの隣のエージェント、または herdr-core（hc）で起動した子のエージェントに調査・レビューを分担させ、結果を検証して統合する | 「エージェントどうしで役割分担して作業を進めて」など自然言語 | herdr 内（`HERDR_ENV=1`）か herdr-core の terminal 内（`HC_TERMINAL_ID` あり）でのみ動作 |

スキルは Claude Code 上でインライン実行されます（自然言語や `/name` で起動）。

`backlog-create-issue`、`backlog-git-workflow`、`backlog-create-document` は、Backlog CLI（`bee`）の一般操作を担う `using-bee` と、Backlog記法の構文を担う `backlog-notation` を前提として使う補助スキルです。この2つは本リポジトリの管理外で、`bee` リポジトリ側から提供されます。導入方法は公式ドキュメント（[AI Agent Integration](https://nulab.github.io/bee/integrations/ai-agent/)）を参照してください。

## エージェント一覧

| エージェント | 概要 | 起動 | モデル |
|--------------|------|------|--------|
| `a11y-reviewer` | フロントエンドのインタラクティブコンポーネントを WAI-ARIA Authoring Practices と照合してレビュー | タブ・ダイアログ等の実装・変更時に「アクセシビリティをレビューして」など自然言語 | sonnet |

`a11y-reviewer` は `model: sonnet` で実行モデルを固定しています（オーケストレーション側のモデルに関わらず、レビューは Sonnet で実行する運用のため）。`~/.claude/agents/` に配置されたエージェントは `description` に基づき自律 spawn され、`settings.json` への追記は不要です。read-only 構成（`Read, Grep, Glob`）で、ファイルの修正適用は行わず分析と改善提案までを担います。

Terraform コードレビュー用の `terraform-code-reviewer` は、Claude Code プラグインとして [revsystem/claude-code-plugins](https://github.com/revsystem/claude-code-plugins) で提供しています。本リポジトリからは削除したため、以前の `install.sh` で作成した `~/.claude/agents/terraform-code-reviewer.md` の symlink は、`./install.sh` を再実行すると削除されます。プラグインのエージェントは `terraform-code-reviewer:terraform-code-reviewer-agent` という名前で呼び出されます。

### 推奨ポリシー（任意）

`~/.claude/CLAUDE.md` に以下を追記すると、各レビューを read-only サブエージェントへ委譲する運用を固定できます。自律 spawn の起動を確実にし、レビュー役がファイルを書き換えないことで客観的な視点を保ちます。

```markdown
## コードレビュー方針

- Terraform（.tf）のレビューは read-only の terraform-code-reviewer:terraform-code-reviewer-agent エージェント（claude-code-plugins の terraform-code-reviewer プラグイン）に委譲する
- インタラクティブUIコンポーネントのアクセシビリティレビューは read-only の a11y-reviewer エージェントに委譲する
- レビュー役はファイルを修正しない。提案の適用は呼び出し元のセッションが行う
```

## フック一覧

| フック | 種別 | 役割 |
|--------|------|------|
| `stop-handover-reminder.sh` | Stop | コンテキスト使用率が閾値（既定 70%）を超えたとき、1 セッション 1 回だけ `/handover` 実行を促す |

## インストール

### 前提条件

- [Claude Code](https://docs.claude.com/en/docs/claude-code/overview) がインストールされていること
- `jq` がインストールされていること（フックスクリプトが使用）
- `bee`（Backlog CLI）と、それが提供する `using-bee` / `backlog-notation` スキルがインストールされていること（`backlog-create-issue` / `backlog-git-workflow` スキルが前提とする。導入方法は [AI Agent Integration](https://nulab.github.io/bee/integrations/ai-agent/) 参照）

### gh skill でインストール（スキルのみ）

[GitHub CLI](https://cli.github.com/) v2.90.0 以降の `gh skill` コマンドでスキルをインストールできます。以下はClaude Codeのスキルとしてインストールする場合の例です。Github CopilotやGemini CLIなどその他のコーディングエージェントのスキルとしてインストールする場合は、`--agent`引数にそのエージェント名を指定してください。プロジェクトスコープにインストールする場合は、`--scope`引数に`project`を指定します。 詳細は公式ドキュメント [gh skill install](https://cli.github.com/manual/gh_skill_install) を参照してください。

すべてのスキルをインストールする場合

```bash
gh skill install revsystem/claude-code-skills --agent claude-code --scope user
```

個別のスキルを指定する場合

```bash
gh skill install revsystem/claude-code-skills handover --agent claude-code --scope user
```

インストール済みスキルを最新化する場合

```bash
gh skill update --all
```

エージェントとフックは `gh skill` の管理対象外です。これらも含めた完全なセットアップには、以下の `install.sh` を使用してください。

### install.sh でインストール（hooks と agents）

1. **リポジトリをクローンする**

```bash
git clone https://github.com/revsystem/claude-code-skills.git
cd claude-code-skills
```

2. **インストールスクリプトを実行する**

```bash
./install.sh
```

以下のシンボリックリンクが作成されます（全件インストール時）。

```text
~/.claude/agents/a11y-reviewer.md  →  {REPO}/agents/a11y-reviewer.md
~/.claude/hooks/stop-handover-reminder.sh  →  {REPO}/hooks/stop-handover-reminder.sh
~/.claude/hooks/claude-resume-osc7577.py  →  {REPO}/hooks/claude-resume-osc7577.py
```

3. **フックを `~/.claude/settings.json` に設定する**

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash ~/.claude/hooks/stop-handover-reminder.sh",
            "timeout": 5
          }
        ]
      }
    ],
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "python3 ~/.claude/hooks/claude-resume-osc7577.py",
            "timeout": 5
          }
        ]
      }
    ],
    "SessionEnd": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "python3 ~/.claude/hooks/claude-resume-osc7577.py",
            "timeout": 5
          }
        ]
      }
    ]
  }
}
```

`claude-resume-osc7577.py` は Program Resume Protocol に対応した端末（herdr-core など）で使う場合だけ登録します。

4. **CLAUDE.md にセッション引き継ぎの指示を追加する**

`~/.claude/CLAUDE.md` に以下を追加します。

```markdown
# セッション引き継ぎ
- セッション開始時にプロジェクトルートの `.claude/handovers/` ディレクトリを確認し、ファイルが存在すれば最新のものを読み込む
- コンテキスト使用率が高くなると Stop フックが `/handover` の実行を促す
- 任意のタイミングで `/handover` を実行すれば手動でも引き継ぎノートを生成できる
```

## 使用方法

### handover

レスポンス終了ごとに Stop フックがコンテキスト使用率（トランスクリプトの usage トークン数から算出）を監視し、既定 70% を超えた時点で `/handover` 実行を促します。手動で生成したい場合は Claude に依頼します。

```
/handover
```

CLAUDE.md の指示により、次のセッション開始時に Claude が自動で最新の引き継ぎノートを確認します。

### 引き継ぎノートの例

```text
.claude/handovers/
├── 2026-03-08_2130.md
├── 2026-03-07_1845.md
└── 2026-03-06_1200.md
```

```markdown
# セッション引き継ぎノート

日時: 2026-03-08 21:30

## 今回やったこと
- handover スキルをプラグインリポジトリで管理する方式を設計・実装

## 決定事項
- スキルはリポジトリで管理し、symlink で ~/.claude/skills/ に配置する方式を採用

## 捨てた選択肢と理由
- Plugin Agent 方式: sub-agent は親の会話履歴にアクセスできず、context handoff が必要になるため質が落ちる

## 次にやること
- GitHub にリモートリポジトリを作成して push する

## 関連ファイル
- ~/.claude/skills/handover/SKILL.md
- ~/.claude/hooks/stop-handover-reminder.sh
- ~/.claude/settings.json
```

### claude-resume-osc7577

herdr-core の keep 端末が WSL の停止などで失われたとき、`claude --resume <session_id>` でセッションへ戻れるようにするフックです。SessionStart で再開用のコマンドと作業ディレクトリを OSC 7577（[Program Resume Protocol](https://www.superlogical.com/rex/docs/build/program-resume)）で端末へ報告し、ユーザーが `/exit` などで終了した SessionEnd（reason が `prompt_input_exit` か `logout`）で記録を消します。端末が `OSC7577_TOKEN` を設定していない環境、サブエージェント、パイプ出力の `claude -p` では何もしません。

### research-plan-annotate

コードを書く前に「調べる → 計画する → 注釈で磨く」を回すワークフロースキルです。

```
/research-plan-annotate <タスクの説明>
```

成果物は `.claude/docs/` 配下に用途別・トピック別で保存されます。

```text
.claude/docs/
├── specs/      YYYY-MM-DD-<topic>-spec.md      # 設計仕様（Phase 0）
├── research/   YYYY-MM-DD-<topic>-research.md  # 調査レポート（Phase 1）
└── plans/      YYYY-MM-DD-<topic>-plan.md      # 実装計画＋タスクリスト（Phase 2–4）
```

`<topic>` がそのまま implement-verify-record の引数になります。例えば `plans/2026-03-27-handover-template-improvement-plan.md` のトピックは `handover-template-improvement` で、`/implement-verify-record handover-template-improvement …` と指定できます。実装後は implement-verify-record が `reports/YYYY-MM-DD-<topic>-result.md` を残します。

### implement-verify-record

research-plan-annotate が作った plan.md を、ユニットごとにリスク別のゲートで区切りながら実装するワークフロースキルです。中・高リスクのユニットは承認なしに次へ進まず、低リスクのユニットは検証結果と進捗を報告して次のユニットへ進みます。全ユニット完了後に `result.md` を記録します。

引数なしで起動すると、`.claude/docs/plans/` の未完了 plan.md を新しい順に一覧提示し、どれを実装するか選ばせます（最新を自動選択しません）。

```
/implement-verify-record
```

引数に plan.md のトピック名やキーワードを渡すと、その plan.md に解決して実装に入ります。トピックは自然文に混ぜてかまいません。

```
/implement-verify-record handover-template-improvement の実装を開始して
```

引数はファイル名・トピックslug に照合されます。一意に決まれば対象を提示して着手し、複数候補に当たれば一覧から選ばせます。完了マークの付いた plan.md は中断セッションとみなし、未完了ユニットからの再開を確認します。

### create-issue-pr

「PRを作る前に対応するIssueを先に作成し、PRをIssueに紐付ける」運用を自動化するスキルです。単独でPRだけを作る操作は行いません。

```
/create-issue-pr
```

前提確認（作業ブランチ・コミット状態） → 既存Issueの確認 → Issue・PR下書きの提示と承認 → Issue作成 → ブランチpush → `Closes #<N>` を含むPR作成 → テスト結果のIssue反映、の順に進みます。Issue・PRの作成前に必ず下書きの承認を取り、承認なしにリモートへ書き込みません。本文の雛形は `assets/issue-template.md` / `assets/pr-template.md` にあります。

`disable-model-invocation: true` のため自動発火はせず、起動は `/create-issue-pr` の明示実行のみです。

### backlog-create-issue

Backlog の課題本文の書き方と、親子課題・Phase分割の切り方をまとめたスキルです。「Backlog課題を作成して」のような自然言語で自律的に発火します。

CLI の一般的な使い方は using-bee、Backlog記法の構文は backlog-notation に委譲する設計です（いずれも `bee` リポジトリ提供、本リポジトリの管理対象外）。プルリクエストの本文は backlog-git-workflow を使います。本文の雛形は `assets/issue-template.md` にあります。

### backlog-git-workflow

Backlog Git でのブランチの切り方・コミットメッセージ・フェーズ分割・プルリクエストの作成と本文をまとめたスキルです。「プルリクエストを作成して」のような自然言語で自律的に発火します。Backlog Git のリポジトリでは `gh` コマンドが使えないため、`bee pr` での操作に読み替えます。

CLI の一般的な使い方は using-bee、Backlog記法の構文は backlog-notation に委譲する設計です（いずれも `bee` リポジトリ提供、本リポジトリの管理対象外）。課題の本文は backlog-create-issue を使います。本文の雛形は `assets/pr-template.md` にあります。

### backlog-create-document

Backlog のドキュメントの書き方をまとめたスキルです。「Backlogドキュメントを作成して」のような自然言語で自律的に発火します。冒頭のヘッダに元の課題・前提資料・関連資料をリンクで並べ、範囲を1〜2文で宣言してから、読者の問いごとの節で判断だけを書きます。

CLI の一般的な使い方は using-bee に委譲する設計です（`bee` リポジトリ提供、本リポジトリの管理対象外）。元の課題の本文は backlog-create-issue、リポジトリ内のファイルへのリンクは backlog-git-workflow を使います。本文の雛形は `assets/document-template.md` にあります。

## アーキテクチャ

```text
claude-code-skills/
├── install.sh                       # hooks・agents セットアップスクリプト
├── skills/
│   ├── handover/
│   │   └── SKILL.md                 # handover スキル定義
│   ├── research-plan-annotate/
│   │   └── SKILL.md                 # 調査・計画・注釈サイクルスキル定義
│   ├── implement-verify-record/
│   │   └── SKILL.md                 # ゲート付き実装サイクルスキル定義
│   ├── create-issue-pr/
│   │   └── SKILL.md                 # Issue先行PR作成スキル定義
│   ├── backlog-create-issue/
│   │   └── SKILL.md                 # Backlog課題作成スキル定義
│   ├── backlog-git-workflow/
│   │   └── SKILL.md                 # Backlog Gitワークフロースキル定義
│   ├── backlog-create-document/
│   │   └── SKILL.md                 # Backlogドキュメント作成スキル定義
│   └── herdr-delegate-to-agents/
│       └── SKILL.md                 # herdr のエージェント分担スキル定義
├── agents/
│   └── a11y-reviewer.md            # a11y-reviewer エージェント定義
└── hooks/
    ├── stop-handover-reminder.sh    # Stop フック（コンテキスト監視）
    └── claude-resume-osc7577.py     # SessionStart/End フック（OSC 7577 で再開コマンドを報告）
```

`agents/{agent-name}.md` を編集すると、シンボリックリンク経由で即時反映されます。新しいエージェントを追加した後は `./install.sh` を再実行してリンクを作成してください。

## ライセンス

このプロジェクトは [MIT License](LICENSE) の下で公開されています。
