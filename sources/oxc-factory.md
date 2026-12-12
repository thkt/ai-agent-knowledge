# oxc-factory の、OSS の日常メンテをエージェントに任せ、マージをパスの許可リストで分ける設計（2026-12）

oxc-project/oxc-factory は、Oxc プロジェクトの「ソフトウェア工場」である。OSS の日常のメンテ（依存の更新、Issue の切り分けと修正、PR のレビュー、承認済みの計画の実装）を AI エージェントが回し、規則が許すときに工場がマージする。Cloudflare（Workers、Workflows、Durable Objects、Containers）の上で動く。承認を検査やエージェントに任せる設計の参照として、README と `docs/agents/` を読み、マージの判定と認証情報の扱いはコードでも確かめた。自分たちが採用した判断ではない。工場は動かしていない。

## TL;DR

- エージェントは 6 つある。bump-deps（依存の更新）、triage（Issue の切り分けと修正）、review（PR のレビューとマージ）、plan（計画の作成とタスクの割り当て）、build（計画のタスクの実装）、rebase（順番に rebase して review に渡す）である。
- 人なしでマージできるのは、review が承認した、リポジトリに push できる人の PR と、triage・build の PR のうち、リポジトリのポリシー（`.agents/policy.json` の `auto_merge`）が変更したパスをすべて許可したものだけである。bump-deps も、同じ許可リストで自分の PR の自動マージを入れる。`.github/`、`.agents/`、`.vite-hooks/` に触る変更は、どれでも自動ではマージしない。
- 許可リストが無い種類は、既定で人がマージする。このリポジトリでは、triage の修正に `README.md` と `docs/**/*.md` だけを許可し、bump-deps と計画のタスク（build）には何も許可していない。
- エージェントは、認証情報の無い sandbox で作業する。GitHub への書き込み（コミット、コメント、ラベル、レビュー、マージ）は、エージェントの手が届かない Workflow のステップが行う。
- plan は、push できる人が `plan: approved` を付けるまで build を始めない。工場はこのリポジトリ自身をメンテしている。[承認を検査に任せるための計測と、確認を規則へ移す流れ](../notes/delegating-merge-approval-to-checks.md) の「変更をリスクで分ける」に、パスの許可リストという形で答えている。ただし、正しいと証明できる変更を分けるのではなく、どのパスに触ったかで分けている。

| 項目 | 内容 |
| --- | --- |
| 出典 | [oxc-project/oxc-factory](https://github.com/oxc-project/oxc-factory) |
| 著者・発行元 | Oxc project |
| 公開日 | リポジトリの作成は 2026-11-27 |
| 照合した版 | `main` の `61b0fc3`（2026-12-09） |
| 照合日 | 2026-12-09 |
| 照合した範囲 | README、`docs/agents/` の全頁（README、bump-deps、triage、review、plan、build、rebase、policy）、`.agents/policy.json` とその変更履歴、`apps/factory/src/review/report.ts` の `mergeDecision()`、`review/pr.ts` の `eligibility()`、`protected.ts`、`sandbox-agent.ts`、bump-deps の `workflow.ts`。マージ済み PR 81 件の作者とマージした者。テストは実行していない。Cloudflare 上の動き（Workers Logs、実行画面）は見ていない |
| この資料を根拠にした Issue | なし |

| 略称 | 資料 | 種別 |
| --- | --- | --- |
| README | [README.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/README.md) | 全体の説明と、どのリポジトリでも守る 4 つの規則 |
| agents | [docs/agents/README.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/README.md) | エージェントごとの文書の目次 |
| review | [docs/agents/review.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/review.md) | レビューとマージの条件 |
| policy | [docs/agents/policy.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/policy.md) | リポジトリごとのパスの決まり |
| bump-deps | [docs/agents/bump-deps.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/bump-deps.md) | 依存の更新と、その自動マージ |
| build | [docs/agents/build.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/build.md) | 計画のタスクの実装 |
| plan | [docs/agents/plan.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/plan.md) | 計画の作成と承認 |
| rebase | [docs/agents/rebase.md](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/docs/agents/rebase.md) | rebase の順番待ちとマージの指示 |
| policy.json | [.agents/policy.json](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/.agents/policy.json) | このリポジトリ自身のポリシー |
| mergeDecision | [apps/factory/src/review/report.ts](https://github.com/oxc-project/oxc-factory/blob/61b0fc3fcdc41400fd6102b2578ea23bbdd44c88/apps/factory/src/review/report.ts) | マージの判定 |

## 中心の主張

**エージェントには作業だけをさせ、何をマージするかは、エージェントの外にある工場が、変更したパスの決まりで決める。** README は、どのリポジトリでも守る規則を 4 つ挙げる。エージェントは認証情報を持たない。信頼できない文章はデータとして扱う。工場がエージェントの成果を確かめる（PR を開く前に `vp run ready` を自分で回す）。マージを決めるのは工場である。

## エージェントの役割

| エージェント | 動くとき | すること |
| --- | --- | --- |
| bump-deps | 毎週月曜 02:00 UTC、または手動 | 依存とツールチェーンの版を上げ、壊れたところを直し、PR を出す |
| triage | Issue が開かれた、または再開された | バグを再現して原因を見つけ、修正 PR を出す。機能要望は評価し、コードオーナーに振る |
| review | PR が開かれた、push された、など | 変更をレビューし、条件を満たすものをマージする |
| plan | push できる人が `plan: run` を付けた | 方向を書いた Issue を、タスクの一覧（ボード）に分ける。承認されたら、依存順にタスクを build に流す |
| build | plan がタスクを割り当てた | 承認済みのボードのタスクを 1 つ実装し、PR を出す。レビューの指摘やコンフリクトがあれば直す |
| rebase | push できる人が `merge: run` を付けるか `/merge` と書いた | PR を既定ブランチの先頭に rebase し、review に渡す |

各エージェントは、リポジトリにコミットされた skill（`.agents/skills/<agent>/SKILL.md`）に従う。review の skill は、PR ではなく base のコミットから読む。PR がレビューの指示を書き換えられないようにするためである（review）。

## マージの規則

マージするかを決めるのは、エージェントではなく工場である。review エージェントは判定（承認、変更の要求、コメント）を返すだけで、マージの判定は `mergeDecision()` が行う（review、mergeDecision）。

### 人なしでマージできる PR

| PR の種類 | 人なしでマージする条件 | 照合の結果 |
| --- | --- | --- |
| リポジトリに push できる人が書いた PR | review が承認し、GitHub が変更ファイルをすべて列挙し、`.github/`、`.agents/`、`.vite-hooks/` に触らない。ポリシーの `auto_merge` は見ない | review の記述と `mergeDecision()` が一致した。`eligibility()` は、作者が push できるかを実行時に確かめる |
| triage の修正 PR（`factory/triage-<number>`） | 上の条件に加え、工場以外のコミットが無く、CI やデプロイで動くファイル（`package.json`、ロックファイル、各設定ファイルなど）に触らず、ポリシーの `auto_merge["triage-fix"]` が変更したパスをすべて許可し、シンボリックリンクが無い | review、policy の記述と `mergeDecision()` が一致した |
| build の計画タスクの PR（`factory/build-<number>-<task id>`） | triage の修正と同じ条件を `auto_merge["planned-task"]` で見る。さらに、タスクが承認済みのボードに残っていて、変更がすべてそのタスクのファイル範囲に収まる | review、build の記述と一致した |
| bump-deps の PR（`factory/bump-deps`） | review を通らず、必要な `ci` が通れば GitHub の自動マージで入る。ポリシーの `auto_merge["bump-deps"]` が変更したパスをすべて許可するときだけ、自動マージを入れる | bump-deps の記述と `bump-deps/workflow.ts` が一致した。README の「マージを決めるのは工場」の箇条書きは、bump-deps を挙げていない |

ほかに、次の決まりがある。

- **保護されたパス：** `.github/`、`.agents/`、`.vite-hooks/` に触る変更は、どの種類でも工場はマージしない。理由として、workflow はマージ後にデプロイの秘密で動き、skill はエージェントを動かし、hooks はメンテナの手元で動く、と mergeDecision のコメントが書く。bump-deps だけは、`.github/` でアクションの SHA の固定を更新できる。ただし、このリポジトリの `auto_merge["bump-deps"]` は空なので、今はその PR も人がマージする。
- **既定は人がマージする：** `auto_merge` に種類が無いか、空なら、その種類はすべて人がマージする（policy）。
- **このリポジトリのポリシー：** `auto_merge` は、triage の修正に `README.md` と `docs/**/*.md`、bump-deps と計画のタスクには何も無い（policy.json）。build の文書も、このリポジトリでは計画のタスクをすべて人がマージする、と書く。
- **外の貢献者の PR：** review はレビューするが、工場はマージしない（review）。
- **チェックの待ち：** マージしてよいと決めたら、必要なチェックを最大 30 分待つ。必要なチェックが無いブランチでは、そのコミットのすべてのチェックが通るのを待つ。GitHub の merge queue が要るブランチでは、そこに入れる（review）。
- **rebase した PR：** rebase は作者が書いていないコンフリクトの解消を含むので、push できる人による `merge: run` ラベルか `/merge` のコメントなどの指示があるときだけマージする（rebase）。

### マージの履歴

マージ済み PR 81 件の、作者とマージした者を見た。工場の GitHub App（oxc-captain。2026-12-01 の #9 は oxc-guard）がマージしたものは 8 件あった。

| PR | ブランチ | マージ日 | 中身 |
| --- | --- | --- | --- |
| #15、#20 | 人の作業ブランチ | 2026-12-03 | 人が書いた PR。review が承認している |
| #17、#21、#22 | `factory/triage-*` | 2026-12-03 | triage の修正。`apps/factory/src/` に触る |
| #9 | `factory/bump-deps` | 2026-12-01 | 依存の更新（oxc-guard） |
| #48 | `factory/bump-deps` | 2026-12-06 | 依存の更新 |
| #93 | `test/rebase-live-43` | 2026-12-08 | 人が書いた、`docs/agents/README.md` だけの変更 |

今の許可リストの形（App の PR は、`auto_merge` が許可したパスだけ自動マージする）は、2026-12-07 の #42 で入った。#9、#17、#21、#22、#48 はそれより前なので、今のポリシーの動きを示すものではない。#93 は、push できる人が書いた PR として、今の規則でも工場がマージできる。App がマージした 8 件のそれぞれについて、当時のマージの判定の記録は見ていない。

## 認証情報を持たせない設計

- README は、エージェントはリポジトリのクローンだけを持つ Linux の sandbox で作業し、トークンを持たない、と書く。GitHub への書き込みは、どれも Workflow のステップが行う。GitHub の認証情報は Workflow のステップの中だけで使い、sandbox やエージェントのツールには届かない、とも書く。
- コードでは、sandbox を起動する箇所に「環境変数も秘密も渡さない」というコメントがあり、起動の呼び出しに環境変数は無い（`sandbox-agent.ts`）。
- 信頼できない文章への対策も、エージェントへの注意書きに頼らない。エージェントの文章のメンションは誰にも通知せず、ラベルと担当者は、エージェントではなくリポジトリの側から取る（README）。
- ポリシーは、sandbox や PR からではなく、GitHub API で既定ブランチのコミットから読む。ポリシーのファイルは `.agents/` の下にあるので、エージェントは変えられない（policy）。

sandbox の中で実際にトークンが見えないことは、動かして確かめていない。

## 計画の承認

- push できる人が `plan: run` を付けると、plan がタスクの一覧を作り、`plan: ready` を付ける。このとき、前の `plan: approved` は外す（plan）。
- push できる人が `plan: approved` を付けると、そのラベルより前に最後にコミットされたボードを承認し、build を始める。ラベルより後にボードが新しくなっている、計画の実行中だった、付けた人が push できない、などのときは、承認を拒んでラベルを外す（plan）。
- 範囲の決まった Issue には、`implement: run` で計画なしに 1 タスクとして作らせられる。このラベルは `plan: approved` に置き換わる（plan）。

## 自分で自分をメンテする

README は、工場がこのリポジトリをメンテし、担当のエージェントが無い作業があれば作る、と書く。`docs/design/` には、工場を自分で開発する計画（self-development M1、M2）がある。マージ済み PR 81 件のうち、工場の App が作者のものは 15 件（oxc-captain が 14 件、oxc-guard が 1 件）あり、そのうち App 自身がマージしたのは 5 件だった。計画のタスクとして build が作った PR が、マージ済みのものにあるかは確かめていない。

## 「承認を検査に任せる」考察との関係

ここから先は資料の照合ではなく、手元の考察との照らし合わせである。検証した判断ではない。

[承認を検査に任せるための計測と、確認を規則へ移す流れ](../notes/delegating-merge-approval-to-checks.md) は、承認とマージを毎回人が行っている手元の形から、変更をリスクで分けるところまで進める案を書いた。たとえば、文書や設定だけの変更で CI が全部グリーンなら、即マージの候補にする、という分け方である。oxc-factory は、この分け方を次のように作っている。

- **分ける軸はパスである：** どのパスに触ったかを `auto_merge` の許可リストで見る。テストや設定ファイルのように、CI やデプロイで動くファイルは、エージェントの PR では別に禁じる。挙動が変わるか、見た目が変わるか、という中身の軸では分けていない。
- **既定は人である：** 許可リストに無いものは人がマージする。任せられる範囲を、リポジトリのポリシーで少しずつ広げる形になる。考察の「確認を規則へ移し、任せられる範囲を広げる」流れと同じ向きである。
- **任せる相手は、レビューのエージェントと CI である：** エージェントのレビューの承認と、CI の通過の両方が要る。マージの可否そのものは、エージェントの外のコード（`mergeDecision()`）が決める。
- **build の PR は人が見る：** 計画のタスクは、このリポジトリでは人がマージする。大きな変更や設計の判断を含む変更を、人の側に残している。
- **規則を変える場所も守る：** `.github/`、`.agents/`、`.vite-hooks/` を自動マージから外すのは、マージの規則やエージェントの指示を、エージェント自身が書き換えられないようにするためである。
- **認証情報の分離：** エージェントに書き込みの権限を渡さないので、エージェントが指示の注入を受けても、GitHub への書き込みは工場の判定を通る。

手元に取り入れるなら、最初の候補は、`sources/` や `notes/` の頁だけを変える PR をパスで許可することだと思う。これは考察の「文書や設定だけの変更」に当たる。ただし、oxc-factory の許可リストが、どれだけ不具合を逃したか、どれだけ人の手間を減らしたかは、分からない。

## 照合の結果

- **文書とコードが一致したもの：** 人なしでマージする PR の種類と条件、保護された 3 つのパス、許可リストが無ければ人がマージすること、このリポジトリのポリシーの中身、エージェントに認証情報を渡さないこと（コードのコメントまで）、`plan: approved` の承認。
- **記述のずれ：** README の「マージを決めるのは工場」の箇条書きは、人なしでマージするものとして、メンテナの承認済み PR と、triage・build の PR だけを挙げる。bump-deps は、同じ README の表と bump-deps の文書では、ポリシーが許可すれば自動マージすると書く。
- **未照合：** sandbox の中からトークンが見えないこと。Cloudflare 上での実際の動き。App がマージした 8 件それぞれの、当時の判定の記録。build が作った PR の有無。効果（逃した不具合、人の手間）。

## 照合の手順

1. 版を固定する：`gh api repos/oxc-project/oxc-factory/commits/main --jq .sha`。`61b0fc3fcdc41400fd6102b2578ea23bbdd44c88` であることを確かめる。
2. リポジトリの作成日と最終 push を読む：`gh api repos/oxc-project/oxc-factory --jq '.created_at+" "+.pushed_at'`
3. README の「What it does」の表と、4 つの規則の箇条書きを読む。
4. `docs/agents/review.md` の「The factory, not the agent, decides whether to merge」からの箇条書きと、`docs/agents/policy.md`、`docs/agents/build.md` の「Merging」、`docs/agents/bump-deps.md` の手順 5 を読む。
5. マージの判定を読む：`apps/factory/src/review/report.ts` の `mergeDecision()` と、`apps/factory/src/review/pr.ts` の `eligibility()`。
6. 保護されたパスを読む：`apps/factory/src/protected.ts` の `TRIAGE_FORBIDDEN_PREFIXES`。
7. ポリシーの履歴を読む：`git log -- .agents/policy.json`
8. sandbox の起動を読む：`apps/factory/src/sandbox-agent.ts` の `container.start(` の周り。
9. マージの履歴を読む：`gh pr list -R oxc-project/oxc-factory --state merged --limit 200 --json number,author,mergedBy,headRefName,mergedAt`

## 関連する頁

| 頁 | 関係 |
| --- | --- |
| [承認を検査に任せるための計測と、確認を規則へ移す流れ](../notes/delegating-merge-approval-to-checks.md) | 変更をリスクで分け、低リスクの種類から自動マージを始める案。oxc-factory は、その分け方をパスの許可リストで作った例である |
| [人のレビューをどこに残すか](../notes/where-to-keep-human-review.md) | どの変更に人のレビューを残すかの整理。保護されたパスと、計画のタスクを人がマージする決まりが、人を残す場所の例になる |

## 見直す条件

- `.agents/policy.json` の `auto_merge` に、bump-deps か計画のタスクのパスが足されたとき。
- マージの判定や、保護されたパスが変わったとき。
- 工場の効果が、数字で公開されたとき。
