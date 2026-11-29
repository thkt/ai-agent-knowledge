# プロダクトで使う関数の性質を Lean で証明する

## TL;DR

- 定理には、本番で呼ぶ関数、対象にする入力、その結果が満たす条件を書く。呼び出し元の言語が変わっても、この三つは同じ観点でレビューできる。
- リトライの待ち時間を例に、すべての自然数入力で計算結果が上限以下になることを Lean で証明した。値と証明を組にした関数からも待ち時間を取り出せた。
- 検証は Lean 内の計算まで。別言語から渡す数値の範囲、時間の単位、実際にタイマーを設定する処理は別に確かめる。

## 教材から読み取れること

『はじめての Lean』第2章は、単射の合成を例に証明を関数として読む。仮定が `g (f x) = g (f y)` なら、まず `g` の単射性から `f x = f y` を得て、次に `f` の単射性から `x = y` を得る。各段の結論が次の段の引数になるので、型をたどれば結論に使った仮定が分かる。[第2章「ならばと全称量化」](https://unaoya.github.io/lean-intro/02_forall.html)

第5章では、条件を満たす値の存在を証明する場合と、その値を計算に使う場合の違いを学べる。値と証明を組にした型を「部分型」という。呼び出し元が値だけを使うなら、普通の関数を定義し、その関数について定理を別に書ける。Lean 内の次の処理でも条件を使いたいときは、部分型で返すと、受け手は値と一緒に証明も取り出せる。[第5章「数学を記述する道具」](https://unaoya.github.io/lean-intro/05_mathematicaltools.html)

## Lean を使うときに引く公式教材

『Theorem Proving in Lean 4』は、型と命題の書き方から、証明の組み立て方、定義した関数と計算の関係までを扱う。手元のコードで知りたいことに応じて、次の章から読める。[公式教材の目次](https://leanprover.github.io/theorem_proving_in_lean4/)

| 知りたいこと | 参照先 |
| --- | --- |
| 証明を作る過程で、人と Lean はそれぞれ何をするか | [第1章 Introduction](https://leanprover.github.io/theorem_proving_in_lean4/Introduction/) |
| 関数の型をどう読むか。ベクトルの長さのような値を型に含めるにはどう書くか | [第2章 Dependent Type Theory](https://leanprover.github.io/theorem_proving_in_lean4/Dependent-Type-Theory/) |
| 仮定から結論を導くにはどう書くか。「かつ」「または」の証明をどう使うか | [第3章 Propositions and Proofs](https://leanprover.github.io/theorem_proving_in_lean4/Propositions-and-Proofs/) |
| 「すべての入力」や「ある値が存在する」をどう表すか。等式を `calc` で順につなぐにはどうするか | [第4章 Quantifiers and Equality](https://leanprover.github.io/theorem_proving_in_lean4/Quantifiers-and-Equality/) |
| 証明の途中で何を示せばよいか。`apply`、`cases`、`rw`、`simp` をどう使い分けるか | [第5章 Tactics](https://leanprover.github.io/theorem_proving_in_lean4/Tactics/) |
| 型や定義を表示したい。警告の意味、暗黙の引数、名前空間、ライブラリの調べ方を確認したい | [第6章 Interacting with Lean](https://leanprover.github.io/theorem_proving_in_lean4/Interacting-with-Lean/) |
| 新しいデータ型や関係を `inductive` で定義し、コンストラクタごとに場合分けしたい | [第7章 Inductive Types](https://leanprover.github.io/theorem_proving_in_lean4/Inductive-Types/) |
| パターンマッチや再帰関数を書きたい。再帰が停止する理由を示したり、帰納法で関数の性質を証明したりしたい | [第8章 Induction and Recursion](https://leanprover.github.io/theorem_proving_in_lean4/Induction-and-Recursion/) |
| 名前付きフィールドを持つ値を `structure` で定義し、既存の構造体を拡張したい | [第9章 Structures and Records](https://leanprover.github.io/theorem_proving_in_lean4/Structures-and-Records/) |
| Lean が型に合う演算をどう選ぶか知りたい。命題を `if` の条件に使うときの `Decidable` を調べたい | [第10章 Type Classes](https://leanprover.github.io/theorem_proving_in_lean4/Type-Classes/) |
| `rw` で意図した箇所を書き換えられない。等式の片側や入れ子の式を `conv` で指定したい | [第11章 The Conversion Tactic Mode](https://leanprover.github.io/theorem_proving_in_lean4/The-Conversion-Tactic-Mode/) |
| 定理がどの公理に依存するか調べたい。値の存在を証明することと、その値を計算することの違いを知りたい | [第12章 Axioms and Computation](https://leanprover.github.io/theorem_proving_in_lean4/Axioms-and-Computation/) |

## 検証例と再現手順

2026-11-28 に Lean 4.36.0 で検証した（モデルは `gpt-6.2-astra`）。次のコードを `Retry.lean` に保存し、`lean +leanprover/lean4:v4.36.0 Retry.lean` で再現できる。試行回数は 0 から数え、待ち時間と上限はミリ秒とする。

```lean
def retryDelay (attempt cap : Nat) : Nat := min (100 * (attempt + 1)) cap

theorem delay_le_cap (attempt cap : Nat) : retryDelay attempt cap ≤ cap :=
  Nat.min_le_right ..

def boundedDelay (attempt cap : Nat) : { ms : Nat // ms ≤ cap } :=
  ⟨retryDelay attempt cap, delay_le_cap attempt cap⟩

#eval (boundedDelay 2 250).val
#print axioms delay_le_cap
```

Lean は定理を受理し、評価結果は `250`、定理が依存する公理は `[propext]` だった。上限以下の値が存在するだけなら、どの上限でも 0 を選べば証明できる。ここでは定理に `retryDelay attempt cap` と書くことで、実際の戻り値に上限を課した。それでも、常に 0 を返す実装はこの定理を満たす。「上限に達するまで待ち時間を増やす」ことも要件なら、それを表す性質がもう一つ要る。

## 証明の途中結果を次の人に引き継ぐ

Cogentic は複数のエージェントに異なる証明方針を試させ、別のエージェントが各案の誤りを探す。検査を通った途中結果を記録しておくと、ある方針で最終定理に届かなくても、別の方針で同じ補題を使える。どの検査を通ったのかも引き継ぎたい。たとえば整数分解の論文では、著者は Lean 4 で証明全体を形式化したと報告している。指定コミットで公開したのは README と論文 PDF で、Lean ソースは別途公開予定とされている。この版からは Lean の証明を再実行できない。[Cogentic の原論文](https://arxiv.org/abs/2609.40324)・[整数分解論文の公開ファイル](https://github.com/google-research/google-research/tree/4a7bc8ab0bc7/cogentic_research_papers/integer_factorization)

プロダクトでも、途中結果を残すときは、次の人が何を前提にでき、何を確かめる必要があるかを書く。上の待ち時間の例なら、次の3行で引き継げる。

| 根拠 | 引き継ぐ内容 |
| --- | --- |
| 具体的な入力での評価 | `#eval (boundedDelay 2 250).val` の結果は `250`。この入力での計算を再現できる。 |
| Lean が受理した定理 | `delay_le_cap` により、任意の自然数 `attempt` と `cap` で `retryDelay attempt cap ≤ cap` が成り立つ。次の証明でこの補題を使える。 |
| 製品側に残る確認 | タイマーが受け取る値と単位は定理の範囲外である。次の担当者は、製品が計算結果をミリ秒で渡すかを呼び出し箇所で確かめる。 |

## 別のプロダクトでのレビュー

1. **定理を要件として読む。** 入力、仮定、結論を読み、利用者が困る挙動でも定理が成立しないか考える。AI がタクティクを書いた場合も、Lean のカーネルが検査するのは、できあがった証明項がその定理の型を持つかどうかである。[第6章のタクティクの解説](https://unaoya.github.io/lean-intro/06_topology.html)

   契約の強さを確かめるには、別の実装を一つ当ててみる。上の例で待ち時間を常に 0 ミリ秒にしても、「待ち時間は上限以下」という条件は満たせる。上限だけを保証したいなら、この定理で足りる。再試行のたびに上限まで待ち時間を延ばすことも約束するなら、その性質も定理に書く。[誤実装を反例で確かめる例](https://www.m3tech.blog/entry/contract-programming-in-lean)

2. **本番の呼び出し先をたどる。** Lean で定義した関数を組み込んだ実行ファイルを製品から呼べば、計算規則を一か所に置ける。製品側に別実装を持つ場合、Lean の定理が直接扱うのは Lean 側だけである。共通の入力で結果を照合すれば、試した範囲の食い違いを検出できる。[TypeScript から証明済みの判定関数を呼んだ検証](lean-function-from-typescript.md)
3. **製品の入口と出口を確かめる。** 例の型は自然数を受け取るため、呼び出し元が負数を渡したときの扱いは定理に含まれない。また、受け手が 250 ミリ秒を 250 秒としてタイマーに渡しても定理は成立する。入力変換と、結果を使う箇所は、実際の呼び出し経路でテストする。

## エージェントが書き込む前に、業務ルールに照らして証明を検査する

freee Developers Hub の金融窓口の実験では、業務ルールをあらかじめ Lean で定義し、顧客の依頼を受けるたびに、エージェントが達成すべき状態を命題にして証明を組み立てる。Lean は、与えられた事実とルールからその結論を導けるかを検査する。実際の DB 更新はエージェント側が担い、根拠がそろった書き込みだけを実行する。[freee Developers Hub の記事（第4〜6節）](https://developers.freee.co.jp/entry/lean-formal-verification-ai-agent-guardrails)

保証の範囲は、何を命題にしたかで変わる。たとえば緊急時の応対では、返答が顧客に配慮できているかを LLM が判断する。その確認を済ませるまで手続きが先に進まないようにできる。一方、確認の質や、顧客の意図を正しく命題に写せたかは、証明が通っても分からない。

**事実が足りなければ観測し、規則が足りなければ人に判断を戻す。** たとえば feedback-loop で時間切れとキャンセルが重なったとき、現行実装がどちらを通知するかは TypeScript を動かせば確かめられる。どちらを優先すべきかが仕様に書かれていなければ、人が決める必要がある。観測した挙動をそのまま期待値にすると、証明が通っても、その挙動が利用者にとって正しいかという問いは残る。[#207 を使った判断実験](../notes/mape-k-lint-rules.md)

記事でも、規則を形式化する過程で、文書だけでは答えが決まらない課題や、文書と模範解答が食い違う課題が見つかった。開発用 74 課題のうち、公式採点で満点かつ証明が完了したのは 45 件。各課題の最良の実行を数えた途中結果で、繰り返したときの成功率や評価専用 23 課題での成績は記事時点では未測定だった。[実験結果と評価条件（第7・8節）](https://developers.freee.co.jp/entry/lean-formal-verification-ai-agent-guardrails)
