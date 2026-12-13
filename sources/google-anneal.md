# Google の Anneal は Rust のどの実装に対して何を証明したかをどう残すか

Anneal は Rust の実装、意図した振る舞いを表す仕様、その仕様を満たすことの証明を照合する。実装と仕様が食い違う例を一つ選び、どこまで機械で確かめられるかを調べた。

## TL;DR

- Rust コンパイラが作る中間表現（MIR）を取り込み、Lean 4 で記述した MIR の実行規則に基づいて証明を検査する。検証した範囲、コンパイル条件、入力のハッシュ、仮定を検証記録（receipt）に残す。
- 公式の失敗例では、入力が 0 のときだけ実装と仕様の答えが違う。どちらを直すべきかは、利用者が求める振る舞いを知らないと決められない。
- 開発元はアルファ版と明記している。この失敗例で実行したのは Rust の関数だけで、Anneal による証明の検査と検証記録の生成は未実施。

| 項目 | 内容 |
| --- | --- |
| 出典 | [google/anneal](https://github.com/google/anneal/tree/1bbb58efb06178df3c90ba2d18126cbae2e75089) の [README](https://github.com/google/anneal/blob/1bbb58efb06178df3c90ba2d18126cbae2e75089/README.md) と[アルファ版の説明](https://github.com/google/anneal/blob/1bbb58efb06178df3c90ba2d18126cbae2e75089/docs/alpha.md) |
| 公開日 | 参照コミットは 2026-12-13（UTC）。プロジェクトの初回公開日は未照合 |
| 照合日 | 2026-12-13 |
| 照合した範囲 | `1bbb58efb061` の文書、MIR を取り込む処理、証明失敗の例、検証記録を出力するテスト。CI の実行結果と検証器自体の正しさは未照合 |

## 実装と仕様が食い違う一例

[clamp_no_precondition_fails](https://github.com/google/anneal/tree/1bbb58efb06178df3c90ba2d18126cbae2e75089/tests/corpora/scalar_specs/clamp_no_precondition_fails) の 3 ファイルを順に読む。

| ファイル | 読み取れること |
| --- | --- |
| `lib.rs` | `clamp_nonzero` は 0 を 1 に置き換え、ほかの値はそのまま返す。テストの注記は証明段階での失敗を期待している |
| `Spec.lean` | 指定の幅で表せる入力について、入力と同じ値を返すことを求める。0 を除外していない |
| `Proof.lean` | 0 を渡して 0 が返る計算を `rfl` で示そうとする。実装は 1 を返すため、この計算が合わない |

証明を完成できない理由は、証明の書き方だけからは分からない。この例では [Rust で反例を再現した](../knowledge/anneal-clamp-counterexample.md)。要求が「0 を 1 にする」なら、0 を対象外にすると最も確かめたい分岐を失う。

## 成功したときに残る仮定

README は、証明を探す処理と、得られた証明を検査する処理を分けている。Lean のカーネルが証明を受理しても、コンパイラからの取り込みや MIR の実行規則が実際の Rust と対応することは別に確かめる必要がある。開発元は参照モデルとの対応の証明と、実行結果を rustc や Miri と突き合わせるテストを併用していると説明する。

README の脚注 4 は、参照モデル lean-miri との一般的な対応を証明した範囲を、ポインタを使わない Profile v1 に限っている。スライスや生ポインタを扱う実験段階の Profile v2 には同じ範囲の証明がなく、ポインタの別名参照の規則もモデル化していない。仕様自体の妥当性、検証器が正しく動くために信頼する部分（TCB）、ビルド環境も人が確認する対象に残る。

## 前回の成功を今回の結果と取り違えないために

アルファ版の説明によると、検証記録の形式は v3 で、対象範囲や入力を特定する情報を含む。[古い検証記録を扱うテスト](https://github.com/google/anneal/blob/1bbb58efb06178df3c90ba2d18126cbae2e75089/tests/cargo-anneal/tests/cli/receipt_out/stale_receipt.rs)は、以前の成功記録を残した状態で、MIR の取り込みや記録の書き込みに失敗する場合を扱う。ファイルが存在するだけでは今回の検証が成功したとは言えない。テストの実行結果は未照合。

## 対応範囲の説明が一致しない箇所

アルファ版の説明の冒頭では、対象を呼び出し元に戻る関数呼び出しを含まない範囲に限っている。一方、同じ文書の Profile v1 の対応表は、同一クレート内の直接呼び出しなどを条件付きで認める。[取り込み処理](https://github.com/google/anneal/blob/1bbb58efb06178df3c90ba2d18126cbae2e75089/trusted/rustc-capture/src/extract/calls.rs#L469-L485)にも、戻り先のある `LocalCall` を作る分岐がある。冒頭の説明は対応表や実装より狭い。特定の関数が証明まで通るかは、対象のビルド条件で検証し、選ばれた Profile と検証範囲を確認する必要がある。

## scout の関数で試したこと

[受信上限の判定を取り込んだ実験](../knowledge/scout-chunk-fits-anneal.md)では、配布版 0.2.0-alpha.18 を使った。元の関数はクロージャを渡す箇所で止まり、同じ判定を返す別の書き方 2 通りは取り込めた。上で文書と実装を読んだコミットでの実行結果ではない。

## 照合手順

1. 出典のコミットで README の脚注 2〜6 と、アルファ版の説明の冒頭、Profile v1 の表の「Terminators & operands」、Profile v2 の制約を読む。
2. 上の取り込み処理で `RawTerminator::LocalCall` の `target` を確認する。検証記録のテストでは、前回の記録を用意する箇所と失敗後の検査を照合する。
3. 失敗例の仕様で入力の制限と返り値を確認し、証明が使う 0 を Rust の関数に渡す。実行手順は[手元の記録](../knowledge/anneal-clamp-counterexample.md)にある。
