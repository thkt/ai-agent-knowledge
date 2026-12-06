# Parallel「Search is the new bottleneck」と Turbo / cuVS 記事の考え方と根拠（2026-12）

Parallel Web Systems 自身が書いた 2 本の記事を、公式ドキュメント・ベンチマーク頁・ケーススタディと、手元の scout 測定と照合した。記事はベンダーのマーケティングである。自分たちが採用した判断ではない。考察は末尾の「自分たちへの示唆」に分ける。

## TL;DR

- 中心の主張は、エージェントの精度と費用は検索で決まり、Parallel Search の Fast は公開ベンチ FinSearchComp T3 で OpenAI の組み込み検索より安く、精度も高い、というものである。料金表の 4 モード（Turbo / Fast / Basic / Advanced）は公式ドキュメントと一致した。
- T3 の 53.7%・$15.20/1k 対 48.3%・$204.30/1k（2026-10-22）は公式ベンチマーク頁にある。13 倍・15 倍の算術は再現できる。ただし公式 methods では Fast 側は GPT-6 Luna、比較対象は GPT-6 Sol であり、記事キャプションの「同じエージェント」とは食い違う。公開の自社評価であり、追試はしていない。
- 「トークンが 3.5 倍減る」「検索単価が 7 分の 1」は、比較の相手や生データが公開されておらず、未照合である。Nooks と Modal の数字は同じサイトのケーススタディに再掲されているが、独立監査はなく、Modal は Search Fast ではなく Task の Core Processor の話である。
- Turbo 記事は、NVIDIA cuVS 上の密ベクトル検索で Turbo が 200ms 未満を目指す、と書く。公式モード表の公称（約 200ms、$1/1000）と一致する。記事中の 2.7 倍・p50 60% 減はベクトル検索ステップの社内ベンチであり、Search API のエンドツーエンド遅延そのものではない。Turbo と Fast の品質差は記事にも公式表にも出てこない。
- 手元の測定（2026-12-06、scout v4.0.1 / v4.0.2）は Fast のみである。scout にモードを選ぶフラグはなく、Turbo は未測定。objective と短いキーワードを書いた検索は、6 クエリの上位 5 件で関連 28/30・一次 26/30 だった（WebSearch は 30/30・20/30）。plain では関連が 22/30 に落ち、とくに q4 は 1/5 から 5/5 へ改善した。トークン量と回答精度は測っていない。

| 項目 | 内容 |
| --- | --- |
| 出典 | [Search is the new bottleneck for AI Agents](https://parallel.ai/search-is-the-new-bottleneck)、[How NVIDIA cuVS Powers Sub-200ms Web Search](https://parallel.ai/blog/nvidia-cuvs-turbo-mode)（いずれも Parallel Web Systems のサイト） |
| 著者 | Parallel Web Systems（ベンダー自身） |
| 公開日 | bottleneck 記事は、本文・RSS・sitemap に公開日が見当たらない。料金比較の前提は 2026-11-11 のリスト価格、と記事が書く。頁内 HTML の `2026-12-02T22:54:58Z` は別コンポーネントの `updatedAt` であり、記事の公開日とは言えない。Turbo 記事は本文が December 1, 2026。front matter の `date` は `2026-11-30T23:10:43Z`（2026-12-01 08:10 JST）。sitemap の `lastmod` は `2026-12-01T18:23:05Z`（2026-12-02 03:23 JST） |
| 照合日 | 2026-12-06 |
| 照合した範囲 | 上記 2 本の全文。公式の [Search API Modes](https://docs.parallel.ai/search/search-api-modes)、[Pricing](https://docs.parallel.ai/getting-started/pricing)、[Advanced Search Settings](https://docs.parallel.ai/search/advanced-search-settings)、[Advanced Extract Settings](https://docs.parallel.ai/extract/advanced-extract-settings)（`fetch_policy` の最小 600 秒）、[Lookback](https://docs.parallel.ai/search/lookback)、[How to Eval Parallel Search](https://docs.parallel.ai/search/evaluating-search)、[Benchmarks](https://www.parallel.ai/benchmarks) と [FinSearchComp](https://www.parallel.ai/blog/finsearchcomp) の methods。[Nooks](https://www.parallel.ai/customers/nooks)（2026-07-10）と [Modal](https://www.parallel.ai/customers/modal)（2026-03-30）のケーススタディ。2026-12-06 の scout v4.0.1 / v4.0.2 による 6 クエリ比較（Fast）と、そのうち 3 クエリの抜粋文字数対 scout fetch |
| この資料を根拠にした Issue | なし |

## 中心の主張

記事の数字は、まず公式ドキュメントや同じサイトのケーススタディと突き合わせ、次に手元の測定と突き合わせた。再現できないものは未照合と書く。

### 検索がボトルネックになる、という枠組み

bottleneck 記事は、エージェントの失敗の多くはモデルではなく検索にあり、評価は「正しい答えあたりのコスト」で見るべきだ、と書く。公式の [How to Eval Parallel Search](https://docs.parallel.ai/search/evaluating-search) も、生の質問を `objective` と唯一の `search_queries` の両方に入れるのがよくある失敗で、ゴールを書いた `objective` と短いキーワード 1〜3 本に分けるべきだ、と書く。この枠組み自体は、後述の手元測定（とくに q4）と整合する。トークン削減や費用差の大きさは、枠組みとは別に根拠を見る。

### モードと料金

記事本文は Turbo / Fast を $1/1000、Advanced を $5/1000 と書き、表には Basic もある。公式の [Search API Modes](https://docs.parallel.ai/search/search-api-modes) と [Pricing](https://docs.parallel.ai/getting-started/pricing) では、次のとおりである（照合日時点）。

- Turbo：約 200ms、$1/1000。最低遅延。
- Fast：約 700ms、$1/1000。高品質のサブ秒。ほとんどのエージェントの推奨、と公式は書く。
- Basic：約 1s、$5/1000。
- Advanced：約 3s、$5/1000。指定がなければ Advanced、と公式は書く。

記事本文が Advanced だけを $5 と書く点は、表と公式（Basic も $5）より狭い。追加結果（11 件目以降）は $1/1000 件、抜粋の長さは Search の価格に影響しない、という公式の説明は記事の「excerpt を長くしても料金は同じ」と一致する。

### FinSearchComp T3 の 13 倍・15 倍

公式ベンチマーク頁（日付 2026-10-22）は、T3 について Parallel Fast を 53.7%、15.2 CPM、OpenAI native を 48.3%、204.3 CPM と載せる。記事の $15.20 / $204.30 は、この小数 1 桁の表示を金額表記にしたものである。CPM は質問あたりのエンドツーエンド費用（モデルのトークン + search + fetch のリスト価格を 1000 問換算）である。単純な費用比 204.3 ÷ 15.2 ≈ 13.44 で、記事の「13 倍安い」は算術として合う。正しい答えあたりでは (204.3 / 0.483) ÷ (15.2 / 0.537) ≈ 14.94 で、「15 倍効率的」も再現できる。

公式 methods との食い違いは次である。

- Fast 側のモデルは GPT-6 Luna、OpenAI native などの比較対象は GPT-6 Sol である。記事キャプションの「同じエージェント」は、公式のモデル差と合わない。
- OpenAI native は、公開解答を見た答えを不正解にしたあと 48.3 である（調整前は 64.0）。
- Tavily は 1 回、他は 3 回平均である。
- 評価の公開者は Parallel 自身である。こちらでは追試していない。

### 「7 分の 1 の価格」と内部の 3.5 倍トークン

記事は、年 2 億回で検索費 $200K 対 $1.4M、10 億回で $1M 対 $7M、と書く。1000 回あたり $1 対 $7 なら算術は合う（Fast のリスト価格 $1/1000 を安い側に置いた形）。比較対象のプロバイダ名は、記事本文にも料金頁にも出てこない。未照合である。前提のリスト価格日付は 2026-11-11、と記事が書く。

「3.5 倍少ないトークン」（内部のエンタープライズ検索ベンチ、67.1K → 19.1K / 問、同じモデルとワークフローで総コストは約 3 分の 2 減った）は、公開データがなく再現できない。未照合である。67.1 ÷ 19.1 ≈ 3.51 で、入力の数字だけを信じれば倍率の算術は合う。手元でも、回答生成のトークン量は測っていない。

### 鮮度「最短 10 分」

記事は、鮮度を最短 10 分まで指定でき、キャッシュが古ければリアルタイムに fetch する、と書く。公式の Search は、`advanced_settings.fetch_policy` を付けなければライブ取得せず、すでにインデックスした抜粋を返す、と明記する。例は `max_age_seconds: 3600` である。フィールドの詳細は Extract の [Fetch Policy](https://docs.parallel.ai/extract/advanced-extract-settings#fetch-policy) を指し、そこでは `max_age_seconds` の最小が 600（10 分）と書いてある。記事の「10 分」はこの最小値と整合する。Lookback の `as_of` は過去時点の検索であり、鮮度設定とは別である。10 分を指定して新しさを自分たちで確かめたことはない（未照合）。

### Nooks と Modal

Nooks がウェブ検索の費用を 70.5% 減らした、という数字は、[ケーススタディ](https://www.parallel.ai/customers/nooks)（2026-07-10）と同じである。OpenAI の組み込み検索から Search API へ移した、と書く。「time-sensitive facts」の精度が上がった、という記述には第二の数字が無い。独立監査はない。未照合である。

Modal の資金調達カバレッジ 88.9%、最大 31 倍、$7,600 / 10k は、[ケーススタディ](https://www.parallel.ai/customers/modal)（2026-03-30）と同じ数字である。ただしこれは Search Fast ではなく、Task API の Core Processor（$0.025 / record）の話である。$7,600 / 10k は「評価した情報源をすべて使った場合」との対比、とケーススタディが書く。bottleneck 記事の Search 費用の話と混ぜて読むと誤る。独立監査はない。未照合である。

### Turbo と NVIDIA cuVS

Turbo 記事は、Turbo モードのすべてのクエリが、すでに NVIDIA cuVS を使った密ベクトル検索のスタックで動いている、と書く。目標はウェブ結果を 200ms 未満で返すことである。公式モード表の「約 200ms、$1/1000」（Fast と同じ単価、公称遅延は Fast の約 700ms より短い）と一致する。品質や適合率で Fast と比べた表やベンチは、この記事にもモード公式頁にもない。

記事が示す 2.7 倍と p50 60% 減は、cuVS 26.08 とパーティション走査を入れた社内ベンチである。4 基の NVIDIA RTX PRO 6000 で、ピークは 1984 から 5408 query vectors/s（2.7 倍）。32 並列 × 4 ベクトルで p50 は 68ms から 27ms（約 60% 減）。top-10 と top-128 は、以前のベクトル検索スタックと同じだった、と書く。フィルタ付き検索の再現率 1.7 倍、インデックス構築 4.6 倍は、160 コア CPU 上の HNSW との対比である。図の注記自身が、これらはベクトル検索ステップの数字であり、Search API のエンドツーエンド遅延ではない、と書いている。公開の生データはなく、こちらでは再現していない。未照合である。

記事内の顧客引用（ピークで 1 日数十万リクエスト、エラー率 0.002% 未満）も、同じベンダー記事の中の話であり、独立には確認していない。未照合である。

## 手元の測定との照合

測定日は 2026-12-06。対象は scout v4.0.1 と v4.0.2（公式の linux x86_64）。6 クエリは事前にロックした `objective`（ゴールを書いた 1〜2 文）と短いキーワード 2〜3 本である。日本語クエリは `--lang ja`。scout の Search は Fast 固定で、モードを選ぶフラグはない。Turbo は呼んでいない。WebSearch も同日に再実行した。採点は上位 5 件の関連・一次情報・日本語件数・重複・レイテンシである。トークン量と、検索結果から答えを組み立てた精度は測っていない。

関連の定義は、クエリの意図に直接答えるページである。公式トップや Getting Started だけでは関連にしない。一次情報は発表元・公式リポジトリ・公的機関である（教材サイトや非公式ミラーは含めない）。境界の判定は、以前の比較と同じにした。

合計（objective + キーワード、Fast）は、v4.0.1 と v4.0.2 で同じだった。scout は関連 28/30、一次 26/30。WebSearch は関連 30/30、一次 20/30。取りこぼしは、q1 の re:Invent 総覧と q3 の Quint 紹介頁である。v4.0.2 の plain（キーワードだけ、または日本語の生クエリ）は関連 22/30、一次 20/30 だった。q4（fast-check の model-based testing）は plain で関連 1/5、objective ありで 5/5 だった。公式が注意する「生質問をそのまま両方に入れる」失敗と、同じ向きの差である。

観測レイテンシ（クライアント側、秒）は次のとおりである。多くは約 0.5〜0.65 秒、一部は約 2.6〜3 秒だった。公式の Fast 公称 700ms の近傍に収まるものが多いが、長い回は API のモード公称だけでは説明できない（同一性確認などの後処理が混ざる可能性があり、内訳は分離していない）。Turbo の公称 200ms との比較は、未測定なのでしない。

| クエリ | v4.0.1 obj+kw | v4.0.2 obj+kw | v4.0.2 plain |
| --- | ---: | ---: | ---: |
| q1 | 0.649 | 2.790 | 0.568 |
| q2 | 3.014 | 2.602 | 1.914 |
| q3 | 0.600 | 0.643 | 0.546 |
| q4 | 0.593 | 0.516 | 3.430 |
| q5 | 0.579 | 0.579 | 0.873 |
| q6 | 0.496 | 0.593 | 0.786 |

抜粋と全文の大きさだけ、追加の Search は増やさず測った。材料は v4.0.2 の objective 付き検索 JSON（q3 / q4 / q6 の上位 5 件の description）と、同じ URL への scout fetch（Markdown）である。Parallel Extract は使っていない。英語中心の粗いトークン見積もりは文字数 ÷ 4 とし、日本語頁は過大評価になりうる。q6 の 5 件目（第三者の日本語記事）は HTTP 403 で取得できず、比較から外した。

| クエリ | 上位5の抜粋文字数（÷4） | 全文 fetch の文字数（÷4） | 抜粋 / 全文 |
| --- | ---: | ---: | ---: |
| q3（5件とも取得） | 18,489（約 4,622） | 77,594（約 19,399） | 約 24% |
| q4（5件とも取得） | 12,907（約 3,227） | 21,119（約 5,280） | 約 61% |
| q6（取得できた 4 件） | 8,454（約 2,114） | 144,101（約 36,025） | 約 6% |

ページが短い API リファレンスでは抜粋が全文の大部分を占め、長いブログではごく一部だった。これは記事の「3.5 倍少ないトークン」（回答生成まで含む内部ベンチ）を検証するものではない。抜粋だけで足りるかは、クエリとページの長さに依存する、という観察にとどめる。

## 照合手順

1. bottleneck 記事と Turbo 記事の全文を読み、主張を書き出した。
2. 公式のモード・料金・Search / Extract の `fetch_policy`・Lookback・評価ガイド・ベンチマーク methods、Nooks / Modal のケーススタディを公式 URL から取得して突き合わせた。公開日は本文、RSS、sitemap、HTML を見た。
3. 13 倍・15 倍と「7 分の 1」の算術を、公式または記事が示す入力だけから検算した。
4. 2026-12-06 の scout v4.0.1 / v4.0.2 比較（Fast、objective + キーワード、6 クエリ）を、関連・一次・レイテンシで照合した。Turbo は scout がモードを選べないため測定していない。
5. 追加の Search は増やさず、既存 JSON の抜粋と scout fetch で 3 クエリの文字数を数えた。

## 自分たちへの示唆

- 検索の良し悪しは、ヒットの関連だけでなく、正しい答えあたりのコストで見たい。今回は URL の関連と一次情報、レイテンシ、抜粋の大きさまでで、回答精度とトークン量はまだない。次は、同じ 6 クエリで「抜粋だけ」「上位を fetch してから」の二通りをモデルに渡し、正答と消費トークンを並べる実験が先である。
- 呼び方は、モードより先に `objective` と短いキーワードを分ける方が、手元の howto クエリでは効いた。scout を使うときは、その用法を前提にする。
- いまの既定（Fast）は、対話的な検索の公称と観測の両方に近い。Turbo を試すのは、scout がモードを選べるようになってからにする。そのときは公称 200ms だけでなく、同じクエリでの関連・一次の差も見る。
- ベンダーの 13 倍・15 倍やケーススタディは、モデル差と「Search ではなく Task」などの注を外して引用しない。

