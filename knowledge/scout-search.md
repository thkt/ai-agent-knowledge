# scout で資料を探すときは Brave から試し、資料の種類を絞るときは Parallel に目的を伝える

## TL;DR

- 既知資料10問で1位に出たのは Brave 10問、Parallel 8問、RustXNG Standard 3問。
- 探索4課題では Brave の単一検索と Parallel の複数検索＋目的指定で全16論点を確認できた。
  本文を読めたのはそれぞれ20件中18件と15件だった。
- 2026-12-13 に gpt-6.3-astra で各条件を1回試した。速度と費用は未比較。

## 結論

検索語が1本なら、まず `--provider brave` で探す。
資料の種類を絞るときは、Parallel に複数の検索語と `--objective` を渡す。
重要な判断では、別の資料でも同じ結論を裏付けられるか確かめる。

## どの問いに使えるか

両方のキーがあるとき、開発中の調査でどちらを指定するかに使える。
[scout #647][1] の別の10問では応答時間の中央値が Parallel fast 0.79秒、Brave 1.07秒だった。
[5.0.0 の選択処理][2] は指定を省くと Parallel を優先する。

今回は検索順位と、上位のページを個別に取得して何が読めたかを調べた。`research` のレポート品質や速報性は測っていない。

## 採用した理由

Flaky Test の対策を探すと、Brave の単一検索では解説記事が中心だった。
Parallel で実践者の報告を優先すると、[Slack のテスト抑制][3]と [Dropbox の自動隔離][4]が上位に入った。
どちらも4論点を満たしたが、他社の運用を調べるなら後者の検索結果が役立つ。

AI 支援の Parallel 複数検索では、上位5件中3件が HTTP 403、1件は本文が空だった。
残る[企業での縦断研究][5]が先行研究も紹介していたため、1本で4論点を満たした。
論点数だけを見ると、別の研究の原文を読めなかったことが隠れる。

## 却下した案

| 案 | 今回見送った理由 |
| --- | --- |
| RustXNG Standard で既知の資料を探す | 10問中7問で上位5件に目的の資料がなかった。Tokio の select! を探すと5件とも MDN だった。Full とローカル索引は未検証。 |
| Brave で毎回3回検索する | 上位5件を交互に選ぶと、AI 支援の課題で実業務の完了件数を扱う資料が外れた。 |
| すぐに Brave を既定にする | 採点条件で順位差が縮まる。既定の変更は検索語の送信先と課金先にも影響する。 |

## 検証

| 項目 | 内容 |
| --- | --- |
| 検証日 | 2026-12-13（日本時間） |
| モデル | gpt-6.3-astra |
| ツール | scout 5.0.0、Parallel fast、Brave、RustXNG v0.40.1 Standard（35検索元、ローカル索引なし） |

### 再現手順

[検索語、正解条件、上位5件、採点根拠](scout-search-results.json)を使う。検索結果は日によって変わる。

1. `known` の各 `query` を両方の検索先に渡す。
   `scout search --provider brave --json "検索語"` を実行し、
   `brave` を `parallel` に替えて繰り返す。
   言語は指定しない。

2. [RustXNG の配布版][6]を次の手順で起動し、同じ検索語を渡す。

   ```sh
   rustxng --profile standard --bind 127.0.0.1 --port 39847
   ```

   別の端末で各問を検索する。

   ```sh
   curl -fsSG http://127.0.0.1:39847/search \
     --data-urlencode "q=検索語" -d format=json -d max_results=5
   ```

3. `target` を満たす最初の順位を記録する。5位以内になければ `rank` を null とする。

4. `explore` の各課題で `queries` の先頭だけを両方に渡す（B1、P1）。
   Brave は3本を別々に検索し、各1位、各2位の順に重複 URL を飛ばして5件選ぶ（B3）。
   Parallel は3本を一度に渡し、`--objective` に `objective` を指定する（P3）。

5. 上位5件ずつ計80枠から重複を除いた60 URL を `scout fetch --json "URL"` で取得する。
   取得エラー、空の本文、無効ページ、ナビゲーションだけのページは読めた件数から外す。

6. 本文で `criteria` の各論点を確認できれば1点とする。
   先行研究の紹介は含め、検索結果の抜粋は除く。
   `evidenceRanks` は論点順に代表資料の順位を示す。
   未確認は null、`sha256` は取得した Markdown 全体のハッシュである。

### 結果

| 既知資料10問 | 1位 | 上位5件 |
| --- | ---: | ---: |
| Brave | 10 | 10 |
| Parallel | 8 | 9 |
| RustXNG Standard | 3 | 3 |

Parallel の Python HOWTO は英語版だったため、日本語版を求めた条件から外した。
SWE-bench は arXiv と OpenReview に限定したので5位だが、1位も [ICLR の原論文][7]だった。
言語を問わず学会掲載版も認めれば、Parallel も10問すべて1位になる。

RustXNG は Python の日本語版が1位だったが、上位5件はすべて同じ文書の旧版だった。
最後の論文2問では Wiby と Wikidata が一時休止していた。

| 探索課題と取得結果 | Brave 1本 | Parallel 1本 | Brave 3回 | Parallel 3本＋目的 |
| --- | ---: | ---: | ---: | ---: |
| AI 支援と生産性 | 4 | 3 | 3 | 4 |
| 不安定なテストの対策 | 4 | 4 | 4 | 4 |
| モノレポのリモートキャッシュ | 4 | 4 | 4 | 4 |
| 日本語 RAG の検索精度 | 4 | 3 | 4 | 4 |
| 確認した論点（全16） | 16 | 14 | 15 | 16 |
| 本文を読めた枠（全20） | 18 | 16 | 16 | 15 |
| 同じ本文を除いた件数 | 18 | 16 | 16 | 14 |

Parallel の単一検索で確認できなかったのは、開発者の自己評価と実測の比較、文書の分割条件による検索精度の差だった。
複数検索ではどちらも見つかったが、検索語を増やした効果と目的指定の効果は分けていない。
リモートキャッシュの課題では Bazel の別 URL が同じ本文を返した。

## 見直す条件

検索先や scout の抽出処理が変わったら、同じ課題を別日にも試す。
Parallel は3本だけの条件を加える。
既定を決める前に、独立した一次資料の件数、応答時間、費用と `research` での取得結果を比較する。

## 採用後の記録

[scout #779][8] に既定の再検証を提案した。実装には未反映。

| 見直し日 | 観測期間と対象件数 | 再発や新たな手戻りとその根拠 | 判断と理由 |
| --- | --- | --- | --- |
| 2026-12-14 | 12月13日の既知資料10問と探索4課題 | 採用後の再測定はまだない | 用途別に明示指定する。既定の変更は追試まで保留する。 |

[1]: https://github.com/thkt/scout/issues/647
[2]: https://github.com/thkt/scout/blob/bb1f1918105cd8976ed70bf46e5c2abd09cdc369/src/tools/query.rs#L44-L63
[3]: https://slack.engineering/handling-flaky-tests-at-scale-auto-detection-suppression
[4]: https://dropbox.tech/infrastructure/athena-our-automated-build-health-management-system
[5]: https://arxiv.org/html/2607.01904v3
[6]: https://github.com/sahenjp/RustXNG/releases/tag/v0.40.1
[7]: https://proceedings.iclr.cc/paper_files/paper/2024/hash/edac78c3e300629acfe6cbe9ca88fb84-Abstract-Conference.html
[8]: https://github.com/thkt/scout/issues/779
