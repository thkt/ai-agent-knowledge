# Amazon Ergo：ソフトウェア開発と agent 向けのオープンウェイト推論モデル、という発表（2026-12）

Publickey の速報をきっかけに、AWS / Amazon の公式発表と、Hugging Face のモデルカードを読んで照合した。Amazon Frontier Model Research（FMR）が、ソフトウェア工学と agent の作業向けだとして公開したオープンウェイトモデルである。手元では動かしていない。ベンチマークも追試していない。自分たちが採用した判断ではない。

## TL;DR

- 公式は、Amazon Ergo を、実作業向けの agentic reasoning モデルで、完全なオープンウェイトだ、と紹介する。Amazon Bedrock では入力 100 万トークンあたり 1 ドル、キャッシュ入力 0.03 ドル、出力 3 ドル、出力は毎秒 400 トークン超（Trainium3）とする。
- 規模は、mixture-of-experts で総パラメータ 1.1 兆、トークンあたり有効 550 億、コンテキスト 100 万トークン、最大出力 12 万 8 千トークン。重みは Amazon Ergo Open-Weights License のもと、Hugging Face から取得でき、SGLang と vLLM は初日対応、と書く。
- Publickey の「オープンウェイトでは最も高い能力」「クローズドとも遜色ない」は、公式の数字より広い。公式は、報告するコーディング用 7 指標では米国のオープンウェイトで首位、全体のオープンウェイトでは 1 位または 2 位、と限定する。Kimi K3.1 Pro の方が高い指標もある。現行のクローズド（Opus 5.5、GPT-6 Astra）には、内部の AI SWE などでまだ差がある。
- Publickey が書く「Kimi K3.1 Pro より 50% 速く、コストは約 10% 低い」は、公式ではトークン単価ではなく、内部指標 AI SWE の 1 タスクあたり時間と費用の比較である。Opus 5.5 より 3.5 倍速く、コストは 10 分の 1、という速報の一文は、読んだ公式頁では確認できなかった。照合日は 2026-12-03。

| 項目 | 内容 |
| --- | --- |
| 出典 | 照合の主対象は、[Introducing Amazon Ergo](https://www.aboutamazon.com/amazon-ergo)（Amazon News、Amazon Frontier Model Research、掲載日 2026-12-01）、[製品頁](https://aws.amazon.com/products/ergo/)、[Hugging Face のモデルカード Amazon-FMR/Ergo](https://huggingface.co/Amazon-FMR/Ergo)。きっかけは [Publickey の速報](https://www.publickey1.jp/blog/26/awsamazon_ergoai.html)（掲載日 2026-12-02） |
| 著者・発行元 | 公式は Amazon FMR / AWS。速報は Publickey |
| 公開日 | Amazon News とモデルカードは 2026-12-01。Publickey は 2026-12-02（CEO キーノートは日本時間 12 月 2 日未明、と書く） |
| 照合日 | 2026-12-03 |
| 照合した範囲 | Amazon News の本文（ベンチマーク表と価格・速度の節を含む）、製品頁の本文、Hugging Face のモデルカード（Model details、Bias, Risks and Limitations、License）、Publickey の本文全部。ライセンス本文と Acceptable Use Policy の全文、Bedrock 上の実測、重みのダウンロードはしていない |
| この資料を根拠にした変更 | なし |

## 中心の主張

**ソフトウェア開発と企業の agent 作業に強く、速く安く、重みを自分で置けるモデルを出す。** Amazon News は、自社ハードウェアでも、自分のデータで変えられてもよい、という要望に応える、と書く。続けて、より大きく能力の高いモデルを訓練する、とする。

## 考え方と根拠

| 考え方 | 資料の記述 | 照合の結果 |
| --- | --- | --- |
| 用途は、ソフトウェア工学と agent のワークフローである | Amazon News の副題と本文、製品頁、モデルカードが一致する。Publickey も、ソフトウェア開発や AI エージェント向けの推論モデル、と書く | 公式と速報で確認した |
| オープンウェイトで、商用利用や再配布ができる | Amazon News は、Amazon Ergo Open-Weights License のもと無償で、実行、ファインチューン、改変、再配布、商用製品への組み込みができる。ただし acceptable use policy に従う、と書く。製品頁は、年商が連続 12 か月で 2,000 万ドルを超える事業者が、API やホストで Model-as-a-Service を提供する場合に限り、別契約が要る、と書く | 公式で確認した。ライセンス条文そのものは未読（未照合） |
| Bedrock の価格と速度 | Amazon News と製品頁は、入力 100 万トークンあたり 1 ドル、キャッシュ入力 0.03 ドル、出力 3 ドル、Bedrock（Trainium3）で出力毎秒 400 トークン超、同等のモデルより 2 倍以上速い、とする。Publickey は 400 トークンと 1 ドル / 3 ドルを書くが、キャッシュ入力は書いていない | 単価と「400 超」は公式で確認した。Publickey の「毎秒 400」は「over 400 / 400+」の省略である。「同等より 2 倍以上」の比較対象の定義は、公式に表が無い（未照合） |
| Turbo mode は、Trainium3SR で毎秒 2,200 トークン | Amazon News は、Trainium3 に、トークン生成段階を助ける SRAM 搭載チップを組み合わせ、毎秒 2,200、標準速度のほぼ 5 倍、limited preview、価格は後日、と書く。Publickey は「4 倍以上」「毎秒 2200」、見出しに「Tubo Mode」という誤記がある。Trainium3SR の役割の説明は向きが合う | 2,200 と limited preview は公式で確認した。「ほぼ 5 倍」と「4 倍以上」は、400 を基準にすれば両立しうる。価格は公式どおり未発表である |
| モデル規模 | Amazon News とモデルカードは、MoE トランスフォーマ、総パラメータ 1.1 兆、トークンあたり有効 550 億、コンテキスト 100 万、最大出力 12 万 8 千、と書く。モデルカードは、層あたり routed expert 256（トークンあたり 8 が有効）と共有 1、既定精度 MXFP4、知識のカットオフは 2026 年 6 月、と書く | 1.1T / 55B / 1M / 128K は公式で確認した。expert 数とカットオフはモデルカードで確認した。Publickey はこの規模を書いていない |
| コーディング指標では、米国のオープンウェイトで首位、全体では 1 位または 2 位 | Amazon News の本文である。例として、DeepSWE pass@1 は Ergo 74.2、Kimi K3.1 Pro 77.9、Opus 5.5 71.3、GPT-6 Astra 71.2（公式の run、Ergo は 2 位）。AutomationBench-AA は Ergo 70.0、Kimi K3.1 Pro 73.3（独立 leaderboard、Ergo は 2 位）。Terminal-Bench Science 0.1 は Ergo 21.3、Kimi K3.1 Pro 35.7、GPT-6 Astra 67.9、Opus 5.5 61.2（Ergo は 4 位）。内部の FMR-Bench AI SWE pass@1 は、オープンウェイトでは Ergo 65.4 が首位、Kimi K3.1 Pro は 58.6。現行クローズドの Opus 5.5 は 85.3、GPT-6 Astra は 80.8。前世代の GPT-5.5 は 55.3、Opus 4.8 は 40.8 | 数字は Amazon News の表で確認した。一部は「independently run public leaderboard」、ほかは「our runs」と注がある。Publickey の「オープンウェイトでは最も高い」「クローズドとも遜色ない」は、指標を選ばないと成り立たない。Science 指標や内部 AI SWE では、現行クローズドとの差が大きい |
| Kimi K3.1 Pro より 50% 速く、約 10% 安い | Publickey は、トークン生成や単価の文脈でこう書く。Amazon News は、内部の AI SWE で 1 タスクあたり平均 14.3 分・1.41 ドル、Kimi K3.1 Pro は 21.7 分・1.58 ドル、だから 50% 速くコストは約 10% 低い、と書く | 公式にあるのは、この内部タスク指標の比較である。トークン単価や毎秒トークン数での比較ではない。Publickey は比較の分母を書いていない |
| Opus 5.5 より 3.5 倍速く、コストは 10 分の 1 | Publickey だけが書く | 読んだ Amazon News、製品頁、モデルカードには、この比較は無い（未照合）。キーノートのスライドは見ていない |
| 使える場所 | Amazon News は、Bedrock（zero data retention、Nitro、operator access なし）、自分のハードウェア（SGLang / vLLM が初日対応）、Claude Code / Codex / OpenCode / Kiro、SageMaker AI でのファインチューンとホスト、と書く。Kiro では当日使える、とも書く。モデルカードは、Transformers で推論やファインチューンするなら BF16 チェックポイント `Amazon-FMR/Ergo-bf16` を使う、とし、MXFP4 は 626 GB、MXFP8 は 1.17 TB、BF16 は 2.22 TB、と書く | 公式とモデルカードで確認した。実際の接続や容量は未確認（未照合） |
| 制限 | モデルカードの Bias, Risks and Limitations は、この版は画像・スクリーンショット・図を読めない（text only）、reasoning の強さは固定で簡単な課題でも出力トークンが増える、first-attempt の正確さは最強のクローズドに及ばないので、長い agent 作業では自分でテストして確かめることを勧める、と書く | モデルカードで確認した。Amazon News の本文には、この 3 つの制限は無い |

## 限界

- **ベンチマークの多くは、提供元の run である。** 独立 leaderboard と注がある行と、公式の run が混在する。手元では追試していない。
- **「50% 速い」は、内部の 1 指標のタスク時間である。** トークン速度や、ほかのベンチマークの費用には、そのまま使えない。
- **Opus 5.5 との速度・費用比は、公式文章では確認できなかった。**
- **ライセンス条文と AUP は未読である。** 商用利用ができる、という要約だけを公式頁で確認した。
- **モデルは動かしていない。** Bedrock の実測、自前ホスト、コーディングツールへの接続は未照合である。

## 照合の結果

- **照合した主張：** 用途、オープンウェイトとライセンスの要約、Bedrock の単価と 400+ tok/s、Turbo の 2,200 tok/s と limited preview、1.1T / 55B / 1M、主要ベンチマークの数字と公式の順位の言い方、AI SWE タスクあたりの 50% / 10% の分母、対応ツール、モデルカードの制限は、公式またはモデルカードで確認した。
- **速報が広めに書いているもの：** オープンウェイトで常に最高、クローズドと遜色ない、という総評。50% / 10% を、トークン単価の話として読める書き方。
- **公式文章では確認できなかったもの：** Opus 5.5 より 3.5 倍速くコストは 10 分の 1、という一文。
- **確かめていないもの：** ライセンス全文、重みの実体、Bedrock や自前ホストでの速度、ベンチマークの再現。

## 照合の手順

1. Publickey の本文を取得する：https://www.publickey1.jp/blog/26/awsamazon_ergoai.html
2. Amazon News を取得する：https://www.aboutamazon.com/amazon-ergo
3. 製品頁を取得する：https://aws.amazon.com/products/ergo/
4. モデルカードを取得する：https://huggingface.co/Amazon-FMR/Ergo
5. 速報の能力・速度・費用の言い方を、公式の表と注（our runs / independently run、タスクあたり時間と費用）と突き合わせる。

## 見直す条件

- 独立 leaderboard や第三者の追試が、公式の表と食い違ったとき。
- Turbo mode の価格や一般提供の条件が出たとき。
- ライセンスや AUP の条件を、実際の利用のために読むとき。条文を根拠に書き足す。
- マルチモーダル対応や、reasoning の強さを変える設定が公式に出たとき。モデルカードの制限を更新する。
