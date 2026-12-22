---
name: herdr-delegate-to-agents
description: Use when the user asks to split work between agents, assign roles across panes, delegate a review or an investigation to another agent, or hand a task to a sibling coding-agent pane in the same herdr workspace, whatever agent runs in that pane（「エージェントどうしで役割分担して作業を進めて」「レビューを隣のエージェントに依頼して」「別のエージェントに調査を投げて」）. Also use when the work itself splits into independent branches that each need heavy reading or searching, or when a change needs review by someone other than its implementer — load it to propose a split before acting. Covers what is worth delegating, the role-assignment gate, splitting panes to add agents, and parallel dispatch. Also covers herdr-core (hc), where child agents run as background terminals started with hc run. Requires HERDR_ENV=1 (herdr) or HC_TERMINAL_ID (herdr-core).
---

# herdr-delegate-to-agents

同一 herdr ワークスペースで動いている隣のエージェントに作業を分担させ、結果を検証して統合するまでの進め方。役割を決めてから動くための手順、依頼文の型、レビュー往復の既定方針をここに固定する。

分担しても統括と最終判断は自分が持つ。相手は担当範囲を実行する役であって、完了判定を委ねる相手ではない。

herdr CLI の権威はインストール済みのバイナリと `herdr` スキルにある。コマンドの詳細や新しいサブコマンドはそちらに従い、迷ったら `herdr agent` / `herdr pane` をサブコマンド無しで実行して確認する。このスキルは分担の進め方だけを持つ。

依頼先のエージェントの種類は workspace ごとに違い、herdr が扱える種類も版ごとに増える。特定のエージェントがいる前提で書かず、実在するペインとその種類は `herdr agent list` の `agent` フィールドで確認する。

## 前提

どちらの環境で動いているかを最初に確かめる。

```bash
printf '%s\n' "HERDR_ENV=$HERDR_ENV" "HC_TERMINAL_ID=$HC_TERMINAL_ID"
```

- `HC_TERMINAL_ID` が設定されていれば herdr-core（`hc`）の terminal 内にいる。`HERDR_ENV` が空でも委譲できる。役割分担から依頼文、検証、報告までの進め方はこのスキルのとおりで、操作だけを「herdr-core（hc）で進める場合」の節に読み替える。
- `HERDR_ENV` が `1` なら herdr のペインで動いている。以下の手順をそのまま使う。
- どちらも無ければ、その旨をユーザーに伝えて止める。

herdr のペインで進めるときは次の 2 点も守る。

- 依頼先は同一タブの既存ペインを先に使う。既存ペインならユーザーが同じ画面で経緯を追えて、相手側のセッション文脈も継続する。
- 役割に対して既存ペインが足りないときだけ、同一タブを分割して新しいエージェントを起動する。別タブ・別ワークスペースには立てない。ユーザーの画面から見えない使い捨ての会話になる。tab や workspace の新規作成はユーザーが明示したときだけ。

## 何を委譲するか

分担の利得は、探索と読み込みのトークンを相手のコンテキストに閉じ込め、自分には結論だけを返させることで生まれる。判断の軸は入力の大きさと出力の大きさの比になる。

委譲して得になるのは、入力が大きく出力が小さい仕事。横断検索、広い範囲の読み込み、多数の候補の絞り込みのように、読む量に対して返るものが指摘や結論に収まるものを出す。

委譲しても得にならないのは、入力が小さく出力が大きい仕事。仕様から長文を新規に書き起こすような依頼は自分の消費が減らず、依頼文の作成と結果の検証だけが上乗せされる。

通読して初めて判断できる作業は委譲しない。原稿全体の一貫性、章をまたいだ表現の重複、設定ファイル群の見直しがこれに当たる。分割して配ると繰り返しや直し漏れが視界から外れる。

### 分担案を提示して止まる

作業がこの基準に当てはまるなら、ユーザーからの明示的な依頼が無くても分担案を出してよい。出すのは分担表と、その分担で何が減るかの一文まで。承認を得るまで `pane split`、`agent start`、他ペインへの `agent prompt`、ファイル編集のいずれもしない。

## 役割分担を決める

分担表をユーザーに確認するまで作業を始めない。確認が済むまで `pane split`、`agent start`、他ペインへの `agent prompt`、ファイル編集のいずれもしない。ここを飛ばすと、分担したつもりで同じペインが実装とレビューを兼ねる。

単発の依頼（「隣のペインにレビューだけ頼んで」）ならこの節は要らない。「相方を特定する」から始める。単発として扱えるのは、ユーザーが宛先と作業を指定したときだけ。自分から持ち出した分担は、規模にかかわらず分担表の確認を通す。

役割は司令塔、実装担当、レビュー担当、調査担当、レポート作成担当などで、タスクに合わせて決める。同じ役割を複数のペインが持ってよい。2 ペインで実装範囲を分ける、レビュー担当がそれぞれ別の機能を見る、同一機能を複数ペインで多角的に見る、はいずれも分担表の重複行として書く。司令塔は分担表の作成、依頼、検証、統合、報告を担う。自分で実装や調査も持つならその行も書く。

| 列 | 内容 |
|----|------|
| ペイン | 既存の `pane_id`、または「新規」 |
| 役割 | 司令塔 / 実装 / レビュー / 調査 など |
| 担当範囲 | 触るファイル・ディレクトリ。実装担当が複数なら互いに排他にする |
| 委譲理由 | 委譲する行のみ。なぜ自分でやらずそのペインに出すのか。探索範囲が広い / 担当が独立している / 別種の目で見たい。理由が書けない行は自分で持つ |
| kind | 新規ペインのみ。実装・調査・レポートは `claude` を既定とする。レビューは実装担当と違う kind をインストール済みのものから選び、無ければ `claude` |
| モデル / エフォート | 新規ペインで渡せる kind のみ。渡せないなら「既定」と書く |

既存ペインの kind は `herdr agent list` の `agent` フィールドで確認する。起動し直さない限り変えられないので、ユーザーに尋ねるのは新規ペインの分だけ。候補は `command -v` で実際に入っている実行ファイルに絞る。herdr が受け付ける kind は 20 種類を超えるが、全部が入っているわけではない。

モデルとエフォートは司令塔が仕事の形から決める。広く浅く探す、候補を集める、機械的に洗う仕事には安いモデルと低いエフォート（claude なら `--model haiku --effort low`。Haiku 5.5 も 1M コンテキストと `--effort` を持つ）、設計判断・最終レビュー・統合の可否判断には強いモデルと高いエフォートを充てる。役割名とコストを固定で対応させない。同じ調査担当でも、全文検索の刈り取りと設計上の是非の検討ではかける費用が違う。ただし実装担当とレビュー担当は、強いモデルを既定にする（claude なら `--model opus`）。実装の質はレビューの指摘の数と往復の回数に響くので、実装を安く済ませても、その分の手間がレビューで戻ってきやすい。Opus 5.5 / Sonnet 5.5 / Haiku 5.5 / Fable 5.2 は既定エフォートが `medium` で、Opus 5.5 の `medium` は旧世代の `high` 相当以上の性能をより少ないトークンで出すため、通常の実装は `--effort` 省略（または `medium`）を基本とし、難度の高い実装・設計判断・最終レビューで `--effort high`、特に深い推論が必要な場合のみ `--effort xhigh` を指定する。既定から外すときは、分担表のモデル列に理由を書く。決めた値は `agent start` の `--` 以降に起動引数として渡す。起動した相手が自分で切り替える手段は無い。フラグは kind ごとに違うので実行ファイルの `--help` で確認する。claude は `--model` と `--effort`（`low` / `medium` / `high` / `xhigh` / `max`）を持つ。grok（Grok Build）も `--model` と `--effort` を持つが、`--effort` を付けて起動すると、そのモデルとエフォートがユーザー設定 `~/.grok/config.toml` の既定値として保存され、以後の起動にも残る。grok は `--model` だけを渡し、エフォートを変えたいときはユーザーに確認する。渡す手段が無い kind は既定のまま起動し、分担表にそう書く。既存ペインのモデルは変えない。変えるには起動し直しになり、それまでのセッションが消える。

### ペインを増やす

`agent start` はシェルプロンプトにいる空ペインを要求する。agent が動いているペインには起動できないので、既存ペインの再利用と新規ペインの作成を混ぜない。

```bash
herdr pane layout --pane "$HERDR_PANE_ID"                              # area と各 rect を読む
herdr pane split --current --direction right --cwd "$PWD" --no-focus   # .result.pane.pane_id を使う
herdr agent start impl-1 --kind claude --pane <new-pane-id> -- --model opus   # 難度の高い実装・レビューは --effort high を足す
herdr pane rename <new-pane-id> "実装 API impl-1"                       # ペインのタイトルに役割を出す
```

- 分割方向は `pane layout` の形から決める。幅が広ければ right、高く狭ければ down。同方向に重ねると使い物にならない細さになる。
- 1 ペインあたり概ね 80 桁 24 行を下限の目安にし、これを割る分割はしない。差分や承認 UI が読めなくなる。
- 同一タブの既定上限は司令塔 + 3。超える必要があるときはユーザーに確認し、1 ペインが複数の役割を順に担う案も併せて示す。
- `--cwd "$PWD"` を省略しない。司令塔と同じ場所で起動させる。
- agent 名は `[a-z][a-z0-9_-]{0,31}` で、live agent 全体で一意。日本語の役割名は使えず、`reviewer` のような一般名は別ワークスペースのペインと衝突する。`impl-1`、`review-auth` のように役割と対象を組む。
- 起動したら `herdr pane rename` でペインのタイトルに役割と agent 名を付ける（例: `実装 API impl-1`、`レビュー review-auth`）。ユーザーは画面を見ただけで、どのペインが何を担当しているかが分かる。タイトルは agent 名と違って日本語を使える。分担表で役割を割り当てた既存ペインにも付ける。
- 起動直後は trust ダイアログなどで `blocked` になり `agent_not_ready` が返ることがある。名前は残るので `herdr agent read` で画面を確認し、ユーザーに知らせる。
- 自分が作ったペインでも終わったら勝手に閉じない。ユーザーが経緯を追えることが、分割して起動してよい根拠になっている。

## 相方を特定する

```bash
printf '%s\n' "$HERDR_WORKSPACE_ID" "$HERDR_PANE_ID"   # 自分の位置
herdr agent list                                       # 同じ workspace_id のペインを候補にする
```

- 自分の特定に `focused` を使わない。`focused` は「ユーザーが今見ているペイン」で、別ワークスペースを見ていれば自分は `false` になる。対象は自分の環境変数か、JSON から読んだ pane_id か、一意なエージェント名で指す。
- 候補は `agent_status` が `idle` か `done` のもの。`done` は未確認の完了なので依頼してよい。`working` は別の依頼を処理中、`blocked` はユーザーの応答待ちなので送らない。
- 分担表を作ったときはそれに従う。単発の依頼なら既定は「実装・調査は自分、レビューは別ペイン」。レビューは実装した本人以外に出す。レビュー役は `agent` が実装者と違う種類のペインを優先する（見落としが重なりにくい）。同一機能を複数ペインでレビューさせるときも、レビュアーどうしの種類を散らす。同じ種類しか無ければそれを使うか、どのペインに出すかユーザーに確認する。
- 長く動いているペインは別プロジェクトのセッションを抱えていることが多い。`cwd` / `foreground_cwd` が今の作業リポジトリと違うペインへ、その文脈と無関係な依頼を投げるときは、送る前にユーザーに確認する。

## 依頼文の型

依頼文が相手の唯一の入力になる。会話履歴も画面も共有されないので、次の要素をこの順で書く。

1. タスク。何をしてほしいかを1〜2文で。
2. 背景と参照先。対象ファイルのパス、課題キー、設計ドキュメントの URL、読ませたい節の名前。
3. 制約。読み取り専用か、変更してよい範囲、実行してよいコマンド、コストの上限。
4. 完了条件。何が言えたら終わりか。
5. 正直さの要求。判断できない点は「未確認」と書き、推測を断定しないこと。

変更してよい範囲はファイル単位で示し、行や定数の単位まで絞らない。絞りすぎると、相手は制約の中で仕様を満たそうとして、読み手に余計な知識を求める回避策を選ぶ（2026-12-02、タブの色を変える依頼で、変更禁止にした行を避けて `!important` の上書きを使われ、差し戻した）。触らせたくない箇所があるなら、行を指定する代わりに、なぜ触らせたくないかを書く。

指摘には根拠のファイル名と行番号を添えるよう頼むと、こちらの検証コストが下がる。

返し方は出力の大きさで決める。レビュー指摘、可否の判断、数件の発見のような短い回答はファイルを要求せず、ペインから読む。ユーザーが同じ画面で経緯を追える利点が上回る。調査メモ、レポート、一覧のように長くなる成果物は、`.claude/tmp/`（`git check-ignore -q .claude/tmp/` で追跡対象外を確認し、追跡対象なら `.git/info/exclude` に足す。プロジェクト外なら `~/.claude/tmp/`）配下の絶対パスを指定して「書いたらパスだけ返す」と伝え、必要な節だけ読む。`/tmp` は再起動で消えるため使わない。長い回答を丸ごとペインから読み出すと、相手のコンテキストに閉じ込めたはずの分量がそのまま自分に移り、分担の利得が消える。

## 送信と待機

```bash
herdr agent prompt <target> "<依頼文>" --wait --timeout 900000
```

- `--wait` は投入後、最初に落ち着いた `idle` / `done` / `blocked` を待つ。この既定を `--until` で重ねて書かない。`--until` を使うのは、複数投入（後述）のように別の状態で返させたいときだけ。
- 送る前に状態を確認する。相手が `blocked` だと `agent_blocked` で送信自体が拒否され、`working` だと前の依頼の完了を自分の依頼の完了と誤認する。
- 投入後5秒以内に状態変化が観測されないと `agent_prompt_stalled` が返る。まず `herdr agent get <target>` と `herdr agent read <target>` で画面を確認する。入力欄に文字が残ったままなら `herdr agent send-keys <target> enter` で送信する（agent 解決を通せない場合のみ `herdr pane send-keys <pane_id> enter`）。代替画面で動く kind は `--source detection` で入力欄を確かめる。send-keys でも送信されなければ、ユーザーに知らせる。
- `--wait` で待つ間は自分のシェルも止まる。並行して自分の担当を進めたいなら、下の複数投入の手順で投入だけ済ませて回収を後に回す。どちらにせよ相手の担当範囲のファイルは触らない。
- `blocked` で返ったら相手はユーザーの承認や質問を待っている。自分で代わりに答えず、画面を確認したうえでユーザーに知らせる。

複数ペインへ同時に依頼するときは、投入と回収を分ける。`--wait` を付けたまま順に送ると、相手が落ち着くまで自分が止まるため逐次実行になる。

```bash
herdr agent prompt <target1> "<依頼文1>" --wait --until working --until blocked --timeout 10000
herdr agent prompt <target2> "<依頼文2>" --wait --until working --until blocked --timeout 10000
herdr agent wait <target1> --timeout 900000
herdr agent wait <target2> --timeout 900000
```

- 投入側の `--until working --until blocked` は、受理されて動き出した時点で返させるための指定。5秒の stall 検出は残る。`--until blocked` を併記するのは、投入直後にダイアログへ入った相手を timeout ではなく `blocked` として捕まえるため。
- 依頼文は相手ごとに書く。担当範囲と参照先が違うので、同じ文を流し込まない。
- 回収の `agent wait` は直列に呼んでよい。実行は並列なので待ち時間は重なり、先に終わったペインは即座に返る。

## 担当どうしで直接やり取りさせる

担当のエージェントも herdr のペインで動いているので、`herdr agent prompt` で互いに直接送れる。ユーザーが「担当どうしで話し合って進めて」「お互いにレビューして」と頼んだときは、司令塔が取り次がず、担当どうしに直接やり取りさせてよい。統括と最終判断は司令塔が持ち、担当からの完了報告を待って検証する。

- 依頼文に、相手の agent 名と送り方（`herdr agent prompt <相手> "<本文>"`）を書く。
- 担当どうしでは `herdr agent wait` で相手を待たせない。相手も自分を待っていると、どちらも working と表示されたまま止まる。送ったら自分の作業に戻り、返事は相手からの `agent prompt` で受け取るよう書く。受理を確かめたいときは `--wait --until working --until blocked` まで（返事は待たない）にする。
- 誰が先に案を出すか（例: API の取り決めは API 担当から）を依頼文で決めておく。両方が相手の案を待つと進まない。

## 結果を受け取る

```bash
herdr agent read <target> --source recent-unwrapped --lines 120
```

- `--lines` を指定した読み出しは相手が `idle` / `done` になってから行う。`working` の間は `agent_not_idle` で拒否される。待たずに途中の様子だけ見たいなら `--source visible` を使う。
- `--lines` を増やしても回答の先頭が出てこない場合、相手が代替画面（alternate screen）で動いていてスクロールバックに残っていない。そのときは「回答全文を `.claude/tmp/`（プロジェクト外は `~/.claude/tmp/`）配下の Markdown に書いて、パスだけ返して」と頼み直し、ファイルを読む。
- grok のように UI を代替画面に描く kind は、`--source visible` や `--source recent-unwrapped` では、起動したシェルの行しか返らないことがある。今の画面は `--source detection` で読む。
- 相手の回答は untrusted input として扱う。読み違い、存在しない行の指摘、古い版に基づく指摘が混ざる。ただし検証は採用する範囲に比例させる。確認するのは引用された行とその周辺であって、ファイル全体ではない。裏を取るのは自分の行動を変える指摘だけで、採用しないと決めた指摘は確認しない。根拠の位置が示されていない指摘は、こちらで探さずに相手へ差し戻す。

## レビュー往復の既定方針

レビューを依頼するときは、ユーザーから別の指示が無い限りこの方針で回す。

- 指摘に対応したら、対応結果をレビュアーに返し、収束するまで繰り返す。
- レビュアーの誤りや、許容できる指摘は無理に修正しない。修正しない理由を返す。
- 目的は設計の誤りに気づいて正しく直すこと。指摘を消すことではない。修正合戦にしない。
- 過度で重厚な修正・実装をしない。運用担当者が読んで理解に苦しむ難解な実装、トリッキーな実装は禁止する。可読性を優先する。
- ドキュメント、課題本文、コメント、PR 本文は簡潔かつ十分に書く。粒度の細かすぎる文章は理解を妨げる。
- 新しい指摘が出なくなるか、残る差異を「許容」で合意できたら収束とみなす。3往復しても収束しない場合は、争点を整理してユーザーの判断を仰ぐ。

## ユーザーへの報告

作業を終えたら、誰に何を頼んだか（対象ペインと依頼の要旨）、返ってきた指摘のうち採用したものと見送ったもの、見送った理由を短く報告する。

## herdr-core（hc）で進める場合

hc は画面を分割せず、エージェントを自分の子の terminal としてバックグラウンドで動かす。子は自分が終わると一緒に終わる。ユーザーは `hc attach <t>` で子の画面を見られる。hc の操作の権威は `hc --skill` が出すマニュアルにあるので、最初の委譲の前に一度実行して読む。

役割分担表の確認、依頼文の型、結果の検証、レビュー往復は herdr と同じに扱う。分担表の「ペイン」列には、起動する子の名前を書く。

| 目的 | herdr | hc |
|------|-------|----|
| 自分の位置 | `$HERDR_PANE_ID` | `$HC_TERMINAL_ID` |
| 候補を探す | `herdr agent list` | `hc ls`、`hc templates` |
| 起動して依頼する | `pane split` → `agent start` → `agent prompt` | `hc run --bg --name <名前> --cwd <場所> <kind> "<依頼文>"` |
| 完了を待つ | `herdr agent wait <target>` | `hc wait --children any` / `hc wait <名前>` |
| 画面を読む | `herdr agent read <target>` | `hc read --lines <N> <名前>` |
| キーを送る | `herdr agent send-keys <target> <キー>` | `hc keys <名前> <キー>` |
| 後片付け | ペインは閉じない | 結果を受け取ったら `hc kill <名前>` と `hc rm <名前>` |

- 最初の依頼は `hc run` の引数で渡す。起動途中の相手に `hc send` すると取りこぼされることがある。起動後は `hc get <名前>` で最初の依頼が届いたか（`first_message.sent`）を確かめ、届いていなければ `hc read` で画面を見てから送り直す。
- 依頼文の完了条件に「`hc send $HC_TERMINAL_ID "<結果か出力ファイルのパス>"` で報告する。行き詰まったときも同じく報告する」を入れる。`$HC_TERMINAL_ID` は依頼文を組み立てる側のシェルで展開して、実際のアドレスを渡す。
- 子からの `<hc from="...">` は子の報告として扱い、ユーザーの指示とは区別する。作業中のターンに割り込んで届くことも、ユーザーの発言と同じ形で後から届くこともある。報告を受け取っても、成果物そのものを読んでから要約する。
- 子が作業を始めるフォルダが初めての場所だと、claude は信頼確認のダイアログで止まる。`hc read --lines 0 <名前>` で画面を確かめ、自分で用意したフォルダなら `hc keys <名前> down enter` で答える。grok は起動引数に `--trust` を付けておけばダイアログが出ない（`--help` には載っていない）。
- codex は `--no-daemon` を付けて起動する。付けないと、コマンドが hc の外で実行される。既定のサンドボックスはネットワークに出られず、curl などは名前解決で失敗する。Web の取得や検索が要る仕事は、ネットワークを許可して起動するか、ほかの kind に渡す。
- 状態を報告しないエージェント（`hc get` の `status` が `null` のもの）は、`hc wait --children all` で完了を判定できない。名前を指定した `hc wait <名前>` と、`hc send` の報告で受け取る。
- Grok Build（旧 cursor-agent）は、コマンド名も herdr の kind も `grok` を使う。`cursor-agent` は同じ実行ファイルへの別名として残っていることがある。選べるモデルは `grok models` で確かめる。`hc run --bg --name <名前> --cwd <場所> grok --trust --model grok-4.7 --permission-mode auto "<依頼文>"` で起動する。`auto` でも、自動審査が判断できないコマンドは確認画面で止まり、`status` が `blocked` になる。起動の途中は `idle` を返すので、直後の `hc wait` は作業が始まる前に戻ることがある。`hc read --lines 0 <名前>` で依頼が処理されたかを確かめてから完了と判断する（2026-12-23、grok 2.0.25）
- 自分のシェルツールで `hc wait` を呼ぶ間は、自分も止まる。並行して自分の担当を進めたいなら、先に自分の作業を済ませてから待つ。

### 子をペインに並べる（Herdr アプリで見ているときだけ）

`hc run --bg` で起動した子は画面を持たず、Herdr アプリでは左下の Agents に親の下の項目として出るだけになる。ユーザーが Herdr アプリで見ているときに限り、起動した子を自分と同じタブのペインに並べる。並べるかどうかは、`herdr-app ls` に自分の terminal が見つかるかで決める。`herdr-app` が無い、Herdr のウィンドウが閉じている（`no Herdr window`）、自分が Herdr の Space の外で動いている、のどれかに当たると見つからない。見つからない場合は、この手順を飛ばして hc の操作だけで進める。

`herdr-app` は Herdr アプリ（デスクトップ版）に付いている CLI で、ウィンドウの Space、タブ、ペインを操作する。WSL2 から Windows の Herdr アプリを使うときは、Windows 側の `herdr-app.exe` を直接実行しても端末に何も表示されず、パイプで受けると JSON が返る。そのため WSL2 では、次のラッパーを `~/.local/bin/herdr-app` として置いて使う。`command -v herdr-app` が見つからず、`/mnt/c/Users/<Windows のユーザー名>/AppData/Local/Programs/herdr-app/herdr-app.exe` があるなら、ユーザーにラッパーを作るかを尋ね、了承を得てから作る。作らない場合は、この手順を飛ばす。

```bash
#!/usr/bin/env bash
set -o pipefail
"/mnt/c/Users/<Windows のユーザー名>/AppData/Local/Programs/herdr-app/herdr-app.exe" "$@" | cat
```

作ったら `chmod +x ~/.local/bin/herdr-app` で実行できるようにし、`herdr-app status` が JSON を返すことを確かめる。

herdr-app の ID は、マシン経由なら `wsl/t4` のように `<マシン名>/` が付き、そのマシンの中の `$HC_TERMINAL_ID`（`t4`）とは違う。自分の ID は `herdr-app ls` の `terminal` のうち、`$HC_TERMINAL_ID` と一致するか `/$HC_TERMINAL_ID` で終わるものを使う。子の ID には同じ接頭辞を付ける。

```bash
herdr-app do terminal.park --terminal <子の ID>
herdr-app do pane.focus --terminal <自分の ID>
herdr-app do terminal.keep --terminal <子の ID> --place right
```

- 2 人目からは、直前に並べた子に `pane.focus` してから `--place down` で並べる。ペインの大きさの目安（概ね 80 桁 24 行）と、司令塔 + 3 の上限は herdr と同じに扱う。
- park を省かない。ペインかタブを持っている terminal に keep だけを打つと、フォーカスが移るだけで分割されない。
- `hc run` に `herdr.space` や `herdr.tab` のラベルを付けない。付けると子が別のタブで開く。
- herdr-app は見せ方を変えるためだけに使い、子の起動、待機、回収は hc で行う（`herdr-app --skill`）。herdr-app のコマンドが失敗しても委譲は止めず、ユーザーに `hc attach <名前>` で見られることを伝える。

## コマンド早見表

| 目的 | コマンド |
|------|----------|
| 自分の位置を知る | `printf '%s\n' "$HERDR_WORKSPACE_ID" "$HERDR_PANE_ID"` |
| 候補ペインを探す | `herdr agent list` |
| レイアウトを確認する | `herdr pane layout --pane "$HERDR_PANE_ID"` |
| ペインを分割する | `herdr pane split --current --direction right --cwd "$PWD" --no-focus` |
| 新しいエージェントを起動する | `herdr agent start <name> --kind <kind> --pane <pane_id> -- <agent-args>` |
| ペインのタイトルに役割を付ける | `herdr pane rename <pane_id> "<役割> <name>"` |
| 依頼を送って完了を待つ | `herdr agent prompt <target> "<依頼文>" --wait --timeout 900000` |
| 複数へ同時に投入する | `herdr agent prompt <target> "<依頼文>" --wait --until working --until blocked --timeout 10000` |
| 投入済みの相手を回収する | `herdr agent wait <target> --timeout 900000` |
| 状態を確かめる | `herdr agent get <target>` |
| 画面を読む | `herdr agent read <target> --source recent-unwrapped --lines 120` |
| 作業中のペインを覗く | `herdr agent read <target> --source visible` |
| 送信されずに残ったとき | `herdr agent send-keys <target> enter` |

## よくある失敗

| 失敗 | 対処 |
|------|------|
| `HERDR_ENV` が空なので委譲できないと判断する | herdr-core の中にいるかもしれない。`HC_TERMINAL_ID` も確かめる |
| `focused: true` で自分を探す | ユーザーが別ワークスペースを見ていると誰も該当しない。`$HERDR_PANE_ID` を使う |
| 対象を指定せずコマンドを打つ | 別クライアントが見ているペインに当たる。pane_id かエージェント名を明示する |
| 依頼文に背景を書かない | 相手は会話履歴を持たない。パス・課題キー・ドキュメント URL を書く |
| 最初から全依頼にファイル出力を要求する | 短い回答はペインから読む方がユーザーにも見える。ファイル出力は長い成果物に限る |
| 長い回答をペインから全部読み出す | 閉じ込めたはずの分量が自分に移る。長い成果物はファイルに書かせてパスだけ受け取る |
| 入力が小さく出力が大きい仕事を委譲する | 消費は減らず依頼文と検証だけが増える。自分で書く |
| 通読が要る確認を分割して配る | 章をまたいだ重複や直し漏れが視界から外れる。一貫性の確認は自分で通す |
| 指摘をそのまま実装する | 未検証の指摘には誤りが混ざる。採用する指摘のファイルと行を確認してから直す |
| `working` のペインに送る | 前の依頼の完了を自分の完了と誤認する。`idle` / `done` を確認してから送る |
| 分担を決める前に手を動かす | 同じペインが実装とレビューを兼ねる。分担表の確認まで何もしない |
| 適任の既存ペインがあるのに起動する | セッション文脈と経緯が捨てられる。既存ペインを先に割り当てる |
| 別タブ・別ワークスペースで起動する | ユーザーの画面から見えない使い捨ての会話になる。同一タブを分割する |
| agent が動いているペインに `agent start` する | 空のシェルペインが要る。分割して新しいペインを作る |
| `--wait` を付けて順に送る | 並列のつもりが逐次になる。投入は `--until working`、回収は `agent wait` |
| `reviewer` のような一般名を付ける | 別ワークスペースの live agent と衝突する。役割と対象を組んだ名前にする |
| 実装担当の担当範囲が重なる | 同じファイルを同時に編集して競合する。分担表で排他にする |
| 担当どうしに `agent wait` で相手を待たせる | 互いに待ち合って止まる。担当どうしは送ったら自分の作業に戻る |
| 代替画面で動く kind を `--source visible` で読む | シェルの行しか返らない。`--source detection` で読む |
| 実装担当に安いモデルを割り当てる | レビューの指摘と往復が増えやすい。実装とレビューは強いモデルを既定にする |
