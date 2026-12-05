# レビューを、判定の基準と手段と対象で分ける（2026-12-06）

レビューを、何を基準に判定するかで 4 種類に分け、どう判定するか（読むか、動かすか）と、何を判定するか（変更か、変更を生んだ仕組みか）の 2 つの軸を足した。種類ごとの決まりはこのリポジトリの既存のページから集めた。そのうえで、tack の `/implement` のレビューがどの種類を持ち、どの決まりを欠くかを、コードで確かめた。分け方は thkt と照合者の整理で、使って確かめてはいない。

## TL;DR

- レビューは判定の基準で 4 種類に分かれる。適合、充足、利用者視点の検証、欠陥探索である。分け目は、基準が有限のリストとして閉じているかどうかである。閉じた基準のレビューは基準の項目を確かめ終えれば終わる。欠陥探索は基準を持たないので、探せば何か見つかる。
- 4 種類のどれも読んで判定するより、動かして判定するほうが強い。既存のページの多くは、人が見る対象を、コードから検証の成果物へ移している。
- 欠陥探索を修正に直結させると、往復が膨らむ。Claude Code チームの記事は、作者が agent だと雑音の費用が上がると書き、一晩で 50 回を超えた往復を例に挙げる。対策は 3 回での打ち切り、再現の要求、失敗の形と指摘の上限を書いた基準である。
- `/implement` のレビューは適合と充足に加えて、範囲を絞った欠陥探索を持つ。修正に回すのは、実証した欠陥か満たしていない要求に限る。持たないのは、利用者視点の検証、巡の回数の上限、変更の前からある欠陥の区別、レビューの規則を変更の外から読むこと、レビュー役の採点である。
- 4 種類で足りるかと、欠けた決まりを足すと結果が変わるかは、確かめていない。

| 項目 | 内容 |
| --- | --- |
| 出典 | [Joey Chilson の X の投稿](https://x.com/joeychilson/status/2129129546599309597)と、それが引用する @xjaxax の投稿 |
| 考察日 | 2026-12-06 |
| 考察の材料 | 上の投稿 2 件、thkt の発言 2 件、tack の `/implement` のコード（commit `e645f5f`）、このリポジトリのページ 12 件 |
| 検証 | `/implement` のレビューの観点、出力の項目、停止の条件を、コードで確かめた。4 種類の分け方で運用したことは無い |

thkt は 2026-12-06 に、レビューにはコードベースのルールに沿っているかを見るものと、Issue が求める課題を解決できているかを見るものがあり、どちらもバグを見つけるために隅々まで見ることとは異なる、と述べた。同じ日に、既存のページの知見を加えて、この考え方を精緻にしたい、と述べた。

[where-to-keep-human-review.md](where-to-keep-human-review.md) は、人のレビューを残すかどうかを扱う。このページは、レビューが何を基準に、どう判定するかを扱う。

## 投稿の主張

どちらの投稿も主張の根拠として測定を示していない。

| 投稿 | 主張 | 根拠 |
| --- | --- | --- |
| Joey Chilson（2026-12-05） | エージェントにコードをレビューさせるのをやめる。エージェントはバグを必ず見つけ、コードベースが劣化するからである | エージェントは訓練でバグを見つけることに報酬を得ている、という投稿者の見立て。出典は示されない |
| 同上 | 代わりに、1 体のエージェントに、想定する利用者としてアプリを使わせて問題を記録させる。別の 1 体にその問題を再現させ、再現できたものだけを直す | 示されない |
| @xjaxax | レビューが指摘し、書いた側のエージェントが全部直し、またレビューする。この流れの中で「直すべきか」を誰も問わないので、PR が膨らむ | 他人の例として、400 行の変更が 5,000 行になった話を挙げる。伝聞で、照合していない |
| 同上 | レビューは指摘するが決めない。範囲は人が決め、往復は 1〜2 回までにし、再現もテストもできないものは直さない | 投稿者の運用として述べる |

@xjaxax は、@poteto が前の月に同じ問題を指摘したと書く。[all-code-is-slop-poteto-talk.md](../sources/all-code-is-slop-poteto-talk.md) の講演がその指摘にあたるかは、照合していない。

## 判定の基準で 4 種類に分ける

この節は thkt の発言と照合者の整理による。投稿はこの分け方を述べていない。

| 種類 | 問い | 判定の基準 | 終わるか |
| --- | --- | --- | --- |
| 適合 | 変更が、コードベースのルールに沿っているか | `AGENTS.md`、rules、lint | 終わる。ルールの数だけ確かめれば済む |
| 充足 | 変更が、Issue の要求と完了条件を満たし、対象外に手を出していないか | Issue の本文 | 終わる。完了条件の数だけ確かめれば済む |
| 利用者視点の検証 | 想定する利用者が使ったとき、目的を果たせるか | 利用者の目的 | 使う場面を決めれば終わる |
| 欠陥探索 | 変更のどこかに、壊れる入力や状態が無いか | 無い。探す側が想像した入力と状態 | 終わらない。探せば何か見つかる |

Joey Chilson の提案は、欠陥探索を利用者視点の検証に置き換え、再現を修正の条件にする形にあたる。@xjaxax の対策は欠陥探索を残したまま、修正に回す指摘を絞る形にあたる。

## 判定の手段：読むか、動かすか

4 種類のどれも、コードを読んで判定することも、動かして判定することもできる。既存のページは動かして判定するほうを強いとする。

| 種類 | 読んで判定する | 動かして判定する |
| --- | --- | --- |
| 適合 | agent か人が、規則と差分を読み比べる | lint、型、検査のコマンドが判定する |
| 充足 | 完了条件と差分を読み比べる | 完了条件ごとのテストを走らせ、実装を壊して落ちることを確かめる |
| 利用者視点の検証 | 画面の画像や操作の記録を読む | 利用者の操作を、ブラウザで再現する |
| 欠陥探索 | 差分を読み、壊れる入力を想像する | 想像した入力で動かし、再現できたものだけを残す |

右の列へ寄せる根拠は次のページにある。

- [measure-tests-before-adding-practices.md](../knowledge/measure-tests-before-adding-practices.md) は、agent や reviewer の「確かめた」が、実行した結果か読んだ結果かを区別して読むと書く。手元で、壊した実装を既存のテストが拾うかを測った。
- [magpie-agent-development.md](../sources/magpie-agent-development.md) の Magpie は、レビューで修正を戻すか、守っているコードを何通りかに壊し、新しいテストが拾うかを見る。
- [claude-code-team-verification.md](../sources/claude-code-team-verification.md) の記事は、検証を「変更を実際に動かすこと」と書く。
- [all-code-is-slop-poteto-talk.md](../sources/all-code-is-slop-poteto-talk.md) の講演は、コードレビューが検証の成果物（動画、スクリーンショット、図、形式検証の結果）を見る作業に縮んだと述べる。[rethinking-claude-code-best-practices-hallie.md](../sources/rethinking-claude-code-best-practices-hallie.md) の講演も、合否で返る検証点を途中に置き、人はその検証点をレビューすると述べる。

## 種類ごとに、既存のページが足す決まり

### 適合

- **繰り返す指摘は検査に移す。** poteto の講演は、agent を訂正するたびに、rules の行ではなく検査にすると述べる。Matt Pocock の `retro` は、機械で決められる違反を検査にすると本文で定める（[pocock-skills-session-retro.md](../sources/pocock-skills-session-retro.md)）。移す条件は、Claude Code チームの記事が「2 件以上の PR に出て、差分から判別できる」、Magpie が「別々の 3 日で見つかった」と書く。適合のレビューは、検査になる前の規則を確かめる段にあたる。
- **レビューの規則を、判定される変更から読まない。** Claude Code の Code Review は、`REVIEW.md` を PR の変更ではなく base のブランチから読む（[claude-code-team-verification.md](../sources/claude-code-team-verification.md)）。変更が自分を判定する規則を書き換えられないようにするためである。

### 充足

- **書いた文脈を持たない読み手に判定させる。** Elephant-Goldfish Model は、設計文書を、会話の履歴を持たない新しいセッションが文書だけで説明できるまで直す（[elephant-goldfish-model.md](../sources/elephant-goldfish-model.md)）。shadcn の improve skill も、自分で書いた計画を文脈の無い subagent に読ませる（[improve-skill-shadcn.md](../sources/improve-skill-shadcn.md)）。
- **実行役の報告を信じない。** improve skill のレビュー役は、完了の条件をすべて走らせ直し、範囲の外のファイルが 1 つでも変わっていれば不合格にする。
- **削除にも証拠を求める。** openclaw の test-audit は、テストの削除候補ごとに、消しても残る証明を名指しする（[test-audit-openclaw.md](../sources/test-audit-openclaw.md)）。

### 利用者視点の検証

利用者として目的を果たせるかを判定する決まりを、既存のページから見つけられなかった。Joey Chilson の提案が手元の材料で唯一の例である。

### 欠陥探索

- **基準をその repo の失敗の形で閉じる。** Claude Code チームの `REVIEW.md` は短く、その repo での失敗の形を述べ、細かい指摘の数に上限を置き、飛ばすパスを挙げ、名前からの推測ではなくファイルと行を証拠に求める。
- **直すかを、頻度と深刻度で決める。** [codebase-sweep-prompts.md](../sources/codebase-sweep-prompts.md) の @Voxyz_ai は、レビュー役に各バグを頻度と深刻度で 1 から 10 に採点させ、積が 5 未満なら Issue にするだけでコードを触らせない。
- **指摘を別の組に確かめさせる。** Claude Code の Code Review は、複数の agent がバグを探し、別の組が指摘ごとに投票し、十分な数が同意した指摘だけを投稿する。
- **変更の前からある欠陥を分ける。** Code Review は指摘に Important、Nit、Pre-existing を付ける。Pre-existing は変更の前からあるバグで、変更の作者に責任を問わない。
- **レビュー役を過去の事故で採点する。** 同じ記事は事故を起こした PR を集めてレビュー役の再現率を測り、merge されて安定した変更を対照にして指摘のしすぎを数える。

## 往復が膨らむ仕組み

@xjaxax の「PR が膨らむ」は、Claude Code チームの記事に同じ形の例がある（[claude-code-team-verification.md](../sources/claude-code-team-verification.md)）。数字は記事の自己申告である。

- 作者が agent だと、雑音の費用が上がる。人は細かい指摘を数秒で退けるが、agent は直すので、commit とレビューの回が 1 つ増える。
- 1 つの PR が一晩で 50 回を超えるレビューと修正を重ねた。繰り返し指摘された箇所の約 59% は、最初の回からあったコードだった。
- 記事は収束させる対策を 4 つ挙げる。3 回で打ち切って作者に方針の見直しを求める。数回目からは差分だけを見る。バグの型を示し、作者に同じ型をすべて直させる。投稿済みの指摘を繰り返さない。

約 59% の例は、変更の前からある欠陥を区別しないと、欠陥探索が変更の外へ広がることを示す。

## 判定の対象：変更か、変更を生んだ仕組みか

4 種類はどれも、変更を判定する。Matt Pocock の実演の人のレビューは、変更を生んだ仕組みを判定する（[pocock-skills-session-retro.md](../sources/pocock-skills-session-retro.md)）。12 件のコメントはどれも merge を止める理由にせず、`retro` がその原因を agent の環境の直し方にまとめた。12 件の原因は 1 つで、守らせたい書き方が基準に無く、main に反対の例が数千あった。このレビューの出力は、次の変更のための規則か検査で、上の適合の決まりの入口にあたる。

## `/implement` のレビューに当てる

`/implement` は、実装の session とは別に、自己レビューと独立レビューの 2 つを走らせる。どちらのレビューも同じ 4 つの観点で判定する（[prompts.ts#L204-L208](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/prompts.ts#L204-L208)）。

| 観点 | 中身 | 種類と手段 |
| --- | --- | --- |
| 1. Code | 入力の境界での正しさ、ディスクに書く状態、失敗したときの動作、同じファイルの読み込みや同じ判定の重複 | 欠陥探索。範囲を 4 つに絞っている。読んで判定する |
| 2. Requirements and scope | Issue が範囲に入れた項目が揃い、対象外の項目が変わっていない | 充足。読んで判定する |
| 3. Tests | 完了条件ごとに、振る舞いを消すと落ちるテストがある。2 件以上で、コードを壊して落ちることを示す | 充足。動かして判定する |
| 4. Documentation and repository rules | 変更したファイルに当たる `CLAUDE.md`、`AGENTS.md`、rules | 適合。読んで判定する |

画面を撮影したときは、レビューが画像を開き、Issue が求める画面と操作に合うかを確かめる（[prompts.ts#L257](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/prompts.ts#L257)）。基準は Issue なので、この確認は充足にあたる。

`/implement` が持つ決まりは次の 3 つである。

| 決まり | `/implement` の動作 | 根拠 |
| --- | --- | --- |
| レビューは指摘するが決めない | `required` を true にできるのは、実証した欠陥か、満たしていない Issue の要求だけである。修理の session に渡すのは、`required` が true の指摘だけである。それ以外の指摘は、PR の本文に載る | [prompts.ts#L212-L214](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/prompts.ts#L212-L214)、[rounds.ts#L466](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/rounds.ts#L466)、[rounds.ts#L668](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/rounds.ts#L668) |
| 再現できないものは直さない | 修理の session は、指摘ごとに問題を再現し、成り立つ指摘だけを直す | [prompts.ts#L69](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/prompts.ts#L69) |
| 進まない往復を人に返す | 修理が何も変えず、次のレビューが同じ指摘を開いたままにすると、`disagreement` で止まる。同じ指摘が 3 巡続けて `required` に残ると、`not-converging` で止まる | [rounds.ts#L819-L833](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/rounds.ts#L819-L833) |

独立レビューは実装の session の文脈を持たない（[prompts.ts#L231](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/prompts.ts#L231)）。充足の「書いた文脈を持たない読み手」にあたる。

`/implement` が持たない決まりは次の 5 つである。

| 欠けている決まり | `/implement` の今の動作 | 起きうること |
| --- | --- | --- |
| 利用者視点の検証 | 撮影した画面の確認は、Issue との照合にとどまる | 利用者が目的を果たせない変更が、Issue の文面どおりなら通る |
| 巡の回数の上限 | 止まるのは、同じ指摘が残り続けたときだけである | 巡ごとに新しい `required` の指摘が出る限り、修理とレビューは続く。観点 1 の欠陥探索が、その新しい指摘の出どころになりうる |
| 変更の前からある欠陥の区別 | 指摘の項目は `required`、`location`、`condition`、`problem`、`action` で、変更の前からあるかを示す項目は無い（[prompts.ts#L171-L180](https://github.com/thkt/tack/blob/e645f5f0da6ccb84460eb4833b09f1504ee84144/skills/implement/scripts/prompts.ts#L171-L180)） | 変更の前からある欠陥が `required` になると、修理が変更の外へ広がる。[claude-code-team-verification.md](../sources/claude-code-team-verification.md) も、手元の出力にこの区別が無いと記録している |
| レビューの規則を変更の外から読む | 観点 4 は、規則を worktree の中の instruction files から読む | 変更が `AGENTS.md` や rules を書き換えると、その変更を判定する規則も変わる。起きた例は確かめていない（照合者の推測） |
| レビュー役の採点 | 過去の事故でレビュー役の再現率を測る eval は無い | 観点を絞ったり足したりしたとき、見逃しが増えたかを判定できない。[fold-subagents-into-main-loop.md](../sources/fold-subagents-into-main-loop.md) は、reviewer の agent を消して `/implement` にまとめた DR-0129 が、同じ「分からない」を書いていると記録している |

## 分かっていないこと

- 4 種類で足りるか。性能やセキュリティのレビューは、基準が閉じているか開いているかで、適合か欠陥探索のどちらかに入ると見ているが、当てて確かめていない。
- `/implement` で、巡ごとに新しい `required` の指摘が出て PR が膨らんだ例があるか。`launch_file` の記録を数えていない。
- 利用者視点の検証を足したとき、観点 1 で拾っていた欠陥を拾えるか。
- エージェントのレビューがバグを必ず見つける理由が、訓練の報酬にあるか。投稿は根拠を示していない。
- Claude Code チームの 3 回での打ち切りと、@xjaxax の 1〜2 回のどちらが、手元の変更の大きさに合うか。

## 検証したら

- `/implement` の `launch_file` を集め、巡ごとの `required` の数、変更の前からあった箇所への指摘の割合、修理で増えた行数を数えたとき。巡の上限と、変更の前からある欠陥の区別を足すかを決め、結果を `knowledge/` に書く。
- 利用者視点の検証を、1 件の Issue で試したとき。観点 1 の指摘と、利用者として使って見つかった問題を並べ、重なりを `knowledge/` に書く。
- 過去に revert した変更で、`/implement` のレビューが欠陥を拾うかを測ったとき。レビュー役の採点の行を、数字で書き直す。
