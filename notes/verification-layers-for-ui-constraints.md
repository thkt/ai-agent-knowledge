# 画面の制約を、md の指示・静的 lint・HTML 検査・軽量ブラウザ・実ブラウザのどの層で守らせるか（2026-12）

「1 画面の `main` 内にボタンは 2 つまで」のような画面の制約を、どの層の検査で守らせるかを整理した。5 つの層を、公式の README・文書・ソースで確かめた範囲で比べ、実画面の検証の優位性と落とし穴を書く。比較の結論は考察であり、手元では何も動かしていない。2026-12-13 に、軽量なブラウザの層に Kitesurf、実ブラウザの層に Flashwright を追記した。

## TL;DR

- 制約を守らせる確かさは、md の指示 < コードの静的 lint < ビルド後の HTML の検査 < 実ブラウザの検証、の順に上がる、というのが考察の中心である（推測）。件数や構造は HTML の検査で足りる。実際の寸法、横はみ出し、可視判定は、レイアウトを計算するブラウザが要る。
- 実画面の検証の強みは、複数のコンポーネント・条件分岐・ループが合成された最終の描画結果に対して、決定的に判定できることである。`.astro` のようなテンプレートの形式には依存しない。
- 軽量なブラウザは「軽い実ブラウザ」とは限らない。Lightpanda は、`getBoundingClientRect` が近似の配置（faux layout）から値を返し、文字幅も一律の係数で測る（ソースで確認）。e2e の文書は、Lightpanda を「レイアウトエンジンが無い」と書く。寸法の検査には使わず、構造と状態の検査に使うのが筋である。Moli は `--layout` で実際のレイアウトを持つが、公開されたのは 2026-08 で新しい。同じ独自エンジンの Kitesurf は、CSS のレイアウトとペイントまで行い、スクリーンショットと PDF を出せる（README）。ただし実験的で、実ブラウザとの一致は保証されていない。
- ブラウザ不要の道具には限界がある。happy-dom の `getBoundingClientRect` は、中身が未実装（TODO）で空の矩形を返す。axe-core は、`color-contrast` が JSDOM で動かないと明記する。
- 速度、メモリ、誤検知率、軽量ブラウザでの寸法の精度は、すべて未検証である。数字はどれも、各プロジェクトの自己申告か、別の資料の引用である。

| 項目 | 内容 |
| --- | --- |
| 出典 | 本文の「出典」の表を参照 |
| 考察日 | 2026-12-13 |
| 考察の材料 | 各リポジトリの README・文書・ソース（GitHub の API で、記載の版とコミットを読んだ）、このリポジトリの既存の頁 |
| 検証 | なし。どの道具も手元では動かしていない。文書とソースを読んだだけである |

## 出典

| 略称 | 資料 | 版・日付（確認日 2026-12-13） |
| --- | --- | --- |
| Lightpanda | [lightpanda-io/browser](https://github.com/lightpanda-io/browser)（AGPL-3.0）の README、`src/browser/layout.zig`、`src/browser/text_measure.zig`、`src/browser/webapi/Element.zig`、`scripts/layout_boxes.js` | 最新のリリース 1.0.8（2026-12-11 20:32 JST）。`main` は `1b418a4`（2026-12-13 11:56 JST） |
| e2e | [e2e-inc/e2e](https://github.com/e2e-inc/e2e)（Apache-2.0）の `docs/cache.mdx`、`docs/agent-steps.mdx`、`docs/integrations/lightpanda.mdx`、`docs/integrations/moli.mdx`、`docs/telemetry.mdx`、`packages/web`、`packages/lightpanda`、`packages/moli`、`examples/with-astro`。公式サイトは [e2e.com](https://e2e.com) | `@e2e-dev/core` 0.26.1（2026-12-02 22:37 JST）。`main` は `de99d5a`（2026-12-13 07:39 JST）。リポジトリの作成は 2026-07-22 |
| Moli | [lexmount/moli](https://github.com/lexmount/moli)（Apache-2.0）の README | 最新のリリース v1.1.31（2026-12-08 03:33 JST）。リポジトリの作成は 2026-08-10 |
| happy-dom | [capricorn86/happy-dom](https://github.com/capricorn86/happy-dom)（MIT）の README と `Element.ts` | v21.0.4（2026-10-21 02:57 JST）。`master` を読んだ |
| linkedom | [WebReflection/linkedom](https://github.com/WebReflection/linkedom)（ISC）の README | GitHub のリリースは無い。最後の push は 2026-11-01 |
| html-validate | [html-validate/html-validate](https://github.com/html-validate/html-validate)（MIT）の README。GitHub は GitLab の複製である | 版は未確認 |
| axe-core | [dequelabs/axe-core](https://github.com/dequelabs/axe-core)（MPL-2.0）の README、`doc/API.md`、`lib/rules/target-size.json` | v4.14.1（2026-11-16 20:52 JST） |
| Playwright | [microsoft/playwright](https://github.com/microsoft/playwright) の `docs/src/browsers.md` | v1.66.0（2026-12-11 05:33 JST） |
| Kitesurf | [kitesurf.dev](https://kitesurf.dev/)、[cloudflare/kitesurf](https://github.com/cloudflare/kitesurf)（Apache-2.0）の README、[Cloudflare の changelog](https://developers.cloudflare.com/changelog/post/2026-11-12-kitesurf-open-source) | changelog の日付は 2026-11-12（オープンソース化）。`main` は `7041854`（2026-12-12 18:41 JST） |
| Flashwright | [flashwright.dev](https://flashwright.dev/)、[xcodebeast/flashwright](https://github.com/xcodebeast/flashwright)（Apache-2.0）の README | 最新のリリース `v1.64.1-flashwright.14`（2026-12-08 20:18 JST）。`main` は `90bac60`（2026-12-13 04:58 JST） |

## 5 つの層の比較

(1)〜(5) は、検査が見る対象が、指示の文章から、実際に描画された画面へ近づく順である。

| 層 | 検査の対象 | 実行のコスト | 決定性 | テンプレート形式への依存 | 捉えられる制約 | 限界 |
| --- | --- | --- | --- | --- | --- | --- |
| (1) md の指示（`AGENTS.md` など） | agent の判断 | 実行時のコストは無い。指示が長くなると読む量が増える | 無い。守るかは agent 次第 | 無い | 方針、好み、禁止の事前の案内 | 破っても止まらない。守ったかを機械で確かめられない |
| (2) コードの静的 lint（Oxlint、[systomic](../sources/systomic.md)） | ソースコード | 軽い（コードの解析のみ） | ある | 読めるファイルの形式に縛られる。systomic は Oxlint の JS プラグインで、`.css` / `.scss` は Stylelint 側が受け持つ | 規約、ハードコードの値、コンポーネントの契約（許す prop、必須の親、必須の部品） | 最終の描画結果は見ない。条件分岐やループが合成された後の件数は数えにくい。Oxlint が `.astro` のテンプレートを読まない（手元の観察。手順は未記録で未検証） |
| (3) ビルド後の HTML / DOM の検査（happy-dom、linkedom、html-validate、axe-core の一部） | ビルドで出た HTML | 軽い。ブラウザを起動しない | ある | 無い。出力の HTML を読む | 要素の件数、見出しの階層、`alt`・`type` などの属性、HTML の文法、DOM 構造に基づくアクセシビリティの規則 | CSS の計算、可視判定、寸法、配置は使えない。クライアントで JS が組み立てる画面は、実行しないと出ない |
| (4) 軽量なヘッドレスブラウザ（Lightpanda、Moli、Kitesurf） | JS を実行した後の DOM と、種類により近似または実際のレイアウト | ブラウザの中では軽い（各社の自己申告。未検証） | ある。ただし対応していない機能は失敗するか、近似になる | 無い。起動したアプリの画面を読む | JS 実行後の DOM、アクセシビリティツリー、操作の後の状態 | 寸法・配置・メディアの扱いが Chrome と違う。層の中で差が大きい（次の節） |
| (5) 実ブラウザの検証（Playwright、e2e の既定の Chromium、Playwright 互換の Flashwright など） | 実際のブラウザが描画した画面 | 重い。ブラウザの取得と起動が要る。待ちが時間の大半を占める（[ypresto の発表](../sources/cost-of-the-dom-ypresto.md)） | ある。AI の手順を挟まない検証に限る | 無い。起動したアプリの画面を読む | 合成後の描画の不変条件、寸法、横はみ出し、可視判定、操作の動線 | 重さ、フォントや viewport による揺れ、「ボタン」の範囲の決め方で誤検知する |

### 層ごとの確認事項

**(3) ブラウザ不要の HTML / DOM 検査**

- happy-dom の README は、GUI の無いブラウザの JS 実装と説明する。ただし `Element.getBoundingClientRect()` の実装には「完全な実装ではない（TODO）」というコメントがあり、空の `DOMRect` を返す（`master` のソースで確認）。寸法は取れない。[ypresto の発表](../sources/cost-of-the-dom-ypresto.md)の「幅と高さは 0 を返す」とも合う。
- linkedom は、SSR 向けの軽量な DOM で、規格への完全な準拠を目指さないと README が書く。完全な挙動が要るなら JSDOM などを使え、とも書く。live collection（`getElementsByTagName` など）は更新されない。
- html-validate は、ブラウザを使わない HTML の検証器で、断片（コンポーネントのテンプレート）も検査できる。構文と属性の規則で、描画した結果は見ない。
- axe-core は、ブラウザで動く検査である。README は JSDOM への対応を限定的と書き、`color-contrast` が JSDOM で動かないと明記する。`target-size`（WCAG 2.2 の 2.5.8）は、規則の定義で既定は無効、基準は **24px** である。44px ではない。44px は別の基準（Apple の指針や WCAG 2.5.5 の AAA）で、axe の既定の規則とは別に自分で書く。

**(4) 軽量なヘッドレスブラウザ**

| 項目 | Lightpanda | Moli |
| --- | --- | --- |
| 作り | Zig で一から作った。Chromium の派生ではない（README） | Rust で一から作った。Chromium のラッパーではない。HTML は html5ever、JS は V8、スタイルは Servo の Stylo、レイアウトは Taffy と Parley（README） |
| プロトコル | CDP（WebDriver BiDi も使える） | CDP、WebDriver Classic、WebDriver BiDi |
| レイアウト | README は「Layout built for agents (still improving)」と書く。ソースでは `getBoundingClientRect` が、近似の配置（faux layout）から値を返す。block・flex・grid の幅を計算するが、文字幅は「全字が 0.6em、空白が 0.33em」の係数で測り、「フォントを選ばず、字形も整えない」とソースに書く。画面の外に出ているか、見えているかは、この近似の上で決まる | 既定の `Mock` は、実際のレイアウトをせず、形式だけ互換の決まった値を返す。`--layout` を付けると、実際のレイアウト、寸法、当たり判定、スクリーンショットが使える。e2e の provider は `layout` を既定で有効にする |
| 動かない・弱いもの（e2e の文書） | ダイアログ、隠れたファイル入力、iframe（既定では読まない）、ドラッグ、`setViewport` の `resize` イベント、`colorScheme` と `reducedMotion` の模擬、スクロール、canvas の描画 | e2e の文書は「CDP の互換の隙間は、上流の issue を確かめよ」と書くだけで、一覧は無い（未確認） |
| 速度・メモリ | README は Chrome より 16 倍軽く 9 倍速いと書く（AWS の m5.large で、933 ページの取得。自己申告） | README は、Chrome の CPU 時間の 15%、ピークのメモリの 13% と書く（557 件の作業。自己申告） |
| 互換の度合い | e2e の testbed の、Lightpanda 1.0.4 での通る範囲を e2e の文書が列挙する | Moli 自身の benchmark（Moli 0.1.1、2026-08）で、成功率は Moli 81.9%、Lightpanda 53.3%、Chrome 99.8% とする。Moli 自身が作った benchmark で、現在の版（v1.1.31）ではない |
| ライセンス・テレメトリ | AGPL-3.0。テレメトリは既定で有効（`LIGHTPANDA_DISABLE_TELEMETRY=true` で切る） | Apache-2.0。テレメトリの記載は README に無かった（未確認） |

- e2e の文書は、Lightpanda を「レイアウトエンジンが無い」と書く。Lightpanda の README とソースは「近似のレイアウト」を持つ。両方とも正しいと読める。近似であり、実際のブラウザの寸法ではない。
- e2e の文書は、Lightpanda の使いどころを「画面の読み取りが多く、寸法は少ない」検査（スモークの流れ、フォーム、画面遷移、テキストと状態の確認）とする。実ブラウザの対象も設定に併記し、`e2e run --target` で選べると書く。

**Kitesurf（2026-12-13 追記）**

- 位置づけ: Rust 製のレイアウト・ペイント・ラスタライザを WebAssembly にして、Cloudflare Workers の上で動かす実験的なブラウザエンジンである。Chrome もブラウザのコンテナも要らない（README）。CDP を話すので、Playwright（`chromium.connectOverCDP`）、Puppeteer、`chrome-devtools-mcp` から操作できる（README と公式サイト）。HTML の解析・DOM・レイアウト・ペイントは Blitz、CSS は Stylo、ページの JS は Boa、文字と 2D の描画は Linebender のライブラリ、PDF は Krilla を組み合わせる（README の「Technology stack」）。
- Lightpanda との違い: Kitesurf は DOM だけでなく、CSS のレイアウトとペイントまで行い、スクリーンショット、PDF、描画後の HTML を出せる（README と公式サイト）。上の表のとおり、Lightpanda のレイアウトは近似である。ただし、Kitesurf の寸法が Chromium とどれだけ一致するかは確かめていない。
- 注意点:
  - 実験的で、開発が続いていると changelog が書く。実ブラウザと完全に一致することは保証されていない。
  - Cloudflare の上で動かすには、Dynamic Workers が要り、Workers Paid プランが必要である（README）。
  - ローカルの実行（`wrangler dev`、Docker の image）は、ページの JS を `workerd` で動かす。`workerd` は強化されたサンドボックスではないので、信頼できないサイトを開かないよう README が警告する。Docker の image にも認証が無い。
  - 配置先で挙動が変わる点がある。README は、image では CDP の評価が V8 で動き、Cloudflare の上では WebAssembly の中の Boa で動くと書く。実行時の WebAssembly のコンパイルも Cloudflare では止められるので、image で通るテストが Cloudflare で落ちることがある。

**(5) 実ブラウザの検証と e2e**

- e2e の web の engine は、Playwright の上に作られている（`@e2e-dev/web` の README。`playwright-core` を固定した版で依存する）。実ブラウザの検証は、素の Playwright と e2e のどちらでも書ける。
- e2e の検証は、AI の手順と分かれている。`agent.act` は、通った手順を replay cache に記録し、次からモデルを呼ばずに再生する。`--strict-cache`（または `cache: { strict: true }`）では、`agent.act` がモデルを呼ばず、再生するか失敗する。`agent.assert`・`agent.waitFor`・`agent.extract` は、常にモデルを呼ぶ（文書）。
- 決定的な検査は、locator の matcher（`toBeVisible`、`toBeInViewport`、`toHaveCount`、`toHaveText` など）と `boundingBox()` である（文書とソースで存在を確認した）。
- 公式の `examples/` に `with-astro`（Astro 7 の例）がある。フレームワークに依存せず、起動したアプリの画面を読む作りと読める。
- e2e の CLI のテレメトリは、既定で有効で、`DO_NOT_TRACK=1` などで切れる。送るのは件数と版で、テストの内容は送らない、と文書は書く。
- Playwright は、headless のときに、通常の Chromium の代わりに chromium headless shell を使い、取得の量を減らせる（`npx playwright install --only-shell`、`browsers.md`）。「Playwright は重い」の一部は、取得するブラウザの量である。時間の面は、待ちが大半で、CPU の時間では差が縮むことが [ypresto の発表](../sources/cost-of-the-dom-ypresto.md)にある。
- **Flashwright（2026-12-13 追記）**: 実ブラウザ（Chromium）と既存のテストコードをそのまま使う、Playwright 互換のドロップインの置き換えである。Playwright 1.64.1 の fork で、`npm i -D @playwright/test@npm:flashwright-test` で置き換え、`npx playwright test` で動かす（README と公式サイト）。実ブラウザの忠実さを保ったまま、agent の再実行のループを速くする選択肢として (5) に置く。
  - 速くする仕組み: worker ごとにブラウザの context を持ち回り、テストごとに新しい tab を渡して状態を戻す。操作と assertion は、backoff の timer ではなくページの変化に反応して確かめ直す。クリックのときにアニメーションの完了を待たない。worker の早めの起動、V8 の code cache などもある（公式サイト）。agent 向けには、CI の外で runner・worker・ブラウザを次の実行まで残す warm session と、決まった 500 ms ではなくページが落ち着いたら返す `playwright mcp --adaptive-settle` がある。
  - 数字: 公式サイトは Playwright より 2〜4 倍速いと書き、warm session では TodoMVC の単体のテストの再実行が 72 ms（Playwright は 652 ms）とする。どちらも作者の benchmark で、未検証である。
  - 注意点: 速くなるのは主に Chromium で、Firefox と WebKit は、worker ごとに tab を使い回す以外は Playwright の挙動のままである（公式サイト）。既定では、context の使い回し（`isolation: 'recycled'`）、アニメーションの完了を待たない（`waitForAnimations: false`）、idle のときの早めの失敗（`failFastWhenIdle: true`）、遅いテストからの実行順（`testOrder: 'longest-first'`）など、Playwright と挙動が違う。どれも設定で Playwright の挙動に戻せる。README は、Chromium で HTTP cache の使い回し（既定は無効）を有効にすると、cookie を消した後でも、同じ worker のテストの間で利用者ごとのページや API の応答が残りうると警告する。
  - 寸法や可視判定の確かさは、中身が Chromium なので Playwright と同じと読める（推測）。速さと引き換えに変わるのは、上の待ち方と分離の挙動である。

## 実画面の検証の優位性

以下は、上の確認事項からの考察（推測）である。

1. **合成後の描画結果に対する不変条件を、決定的に守らせられる。** 「`main` 内の可視のボタンは 2 つまで」は、レイアウト、共通部品、条件分岐、ループが合成された後でしか、正しく数えられない。静的 lint はソースを見るので、合成後の件数は数えにくい。md の指示は「お願い」で、破っても止まらない。実画面の検証は、locator の件数を数える判定で、モデルを呼ばずに失敗にできる。
2. **テンプレートの形式に依存しない。** ビルド後に起動した画面を読むので、`.astro` のようにコード側の lint が読めない形式でも検査できる。
3. **寸法、横はみ出し、タップ領域は、レイアウトを計算するブラウザでしか取れない。** (3) の HTML の検査と、近似のレイアウトしか持たない (4) は、ここで頼れない。

### 落とし穴

- **「ボタン」の範囲を決めないと、誤検知になる。** ヘッダーのメニューの開閉、コードブロックのコピーボタンまで数える。`main` の中、特定の role、`data-*` に範囲を絞る。
- **状態に依存する。** 開閉する UI は、どの状態で数えるかで件数が変わる。検査の前に状態を決める。
- **viewport とフォントで揺れる。** 横はみ出しやタップ領域は、画面の幅とフォントで変わる。CI で viewport とフォントを固定しないと、結果が揺れる（推測）。
- **検査そのものの誤りは、検査では見つからない。** 範囲が広すぎて通る検査、範囲が狭すぎて何も数えない検査がありうる。[拒否のテストは、拒否した仕組みを見分ける](../knowledge/rejection-test-must-identify-the-guard.md)の考え方が当てはまる。違反する画面を用意し、確かに落ちることを、検査ごとに確かめる。
- **重さの全部が避けられないわけではない。** 上の Playwright と ypresto の記述のとおり、取得の量と待ちには手当てがある。

## 現実的な使い分け（多層構成の案）

これは検証していない案である。

| 層 | 受け持たせること |
| --- | --- |
| md の指示 | 最初から外しにくくする事前の案内。方針と好み |
| 静的 lint | コードの規約、ハードコードの値、コンポーネントの契約（[systomic](../sources/systomic.md) など） |
| ビルド後の HTML の検査 | 構造と件数で決まる不変条件（見出しの階層、`alt`、`main` 内の要素の件数など）。静的に HTML を吐く構成なら、ビルドの直後に全ページを見られる |
| 軽量なブラウザ | JS を実行した後の DOM、アクセシビリティツリー、操作の後の状態。寸法が絡む検査には使わない。Kitesurf のようにレイアウトと描画まで行うものは、寸法の検査に使えるかを確かめてから判断する（未検証） |
| 実ブラウザの検証 | 横はみ出し、タップ領域、可視判定、動線など、実際のレイアウトが要るものだけ。ページを開いて不変条件を確かめるだけなら、素の Playwright が軽い。再実行のループを速くしたいときは、Playwright 互換の Flashwright も候補になる（速さは作者の benchmark で未検証）。AI に画面を辿らせたい、Web とモバイルを同じ仕組みで扱いたいときは e2e |

## 調べて、採らなかったもの

「Playwright より軽く、画面の制約を検証する専用の OSS」を、検索（scout）で探した。出たのはスター 0〜2 個の個人のリポジトリ（タップ領域、はみ出し、レイアウトの検査）で、実績を一次資料で確かめられなかったので含めていない。UI の不変条件を、操作の順番を決めずに探索する道具としては、[Bombadil](../sources/bombadil-ui-properties.md) の頁がある。Vitest の Browser Mode と DOM エミュレーションの時間の比較は、[ypresto の発表](../sources/cost-of-the-dom-ypresto.md)にある。

## 根拠の区別

| 主張 | 根拠の種類 |
| --- | --- |
| 各道具の機能、制約、版、ライセンス、既定値 | 公式の README・文書・ソース（確認日 2026-12-13）。動かしてはいない。Kitesurf と Flashwright も同じ（2026-12-13 追記） |
| 速度、メモリ、成功率の数字 | 各プロジェクトの自己申告。再計算も再現もしていない。Flashwright の 2〜4 倍と 72 ms も、作者の benchmark である |
| happy-dom の `getBoundingClientRect` が空を返すこと、Lightpanda の faux layout と文字幅の係数 | ソースの記述。実行して値を見てはいない |
| 実画面の検証の優位性、落とし穴、多層構成の案 | 推測 |

## 未検証

- 各道具の実行時間、メモリ、誤検知率。軽量ブラウザが実際のアプリで、どこまで動くか。
- Lightpanda の近似のレイアウトが、実際の Chromium の寸法とどれだけずれるか。Moli の `--layout` の寸法の精度。
- Moli の最新版（v1.1.31）での互換の度合い。自己申告の benchmark は 0.1.1 の時点である。
- Oxlint が `.astro` のテンプレートを読まないこと（手元の観察の再現手順が、この頁に無い）。
- 「ボタンは 2 つまで」のような検査を、実際のアプリで書いたときの誤検知の出方。
- html-validate の版、linkedom の npm の版。
- Kitesurf のレイアウトと寸法が、実際の Chromium とどれだけ一致するか。Cloudflare の上と Docker の image で、結果が変わるか。
- Flashwright の速さと、既定の挙動の違い（context の使い回し、アニメーションの完了を待たない）が、実際のテストの結果を変えるか。

## 見直す条件

- Lightpanda、Moli、Kitesurf のいずれかが、レイアウトの精度を公式に示したとき。
- 実際のアプリで、層ごとの検査を試したとき。
- e2e の engine や cache の仕様が変わったとき。

## 関連する頁

| 頁 | 関係 |
| --- | --- |
| [systomic](../sources/systomic.md) | (2) の静的 lint の例。デザインの契約を lint の規則にする |
| [ypresto「The Cost of the DOM」](../sources/cost-of-the-dom-ypresto.md) | DOM のエミュレーションと実ブラウザの時間の内訳。寸法が 0 になる点も記録 |
| [Bombadil](../sources/bombadil-ui-properties.md) | UI の不変条件を、操作の順番を決めずに探索して確かめる道具 |
| [E2E の厚さとテストの選択](../sources/e2e-thickness-and-test-selection.md) | E2E をどこまで厚くするか |
| [拒否のテストは、拒否した仕組みを見分ける](../knowledge/rejection-test-must-identify-the-guard.md) | 検査が確かに落ちることを確かめる考え方 |
| [承認を検査に任せるための計測と、確認を規則へ移す流れ](delegating-merge-approval-to-checks.md) | 人や agent の確認を、決定的な検査へ移す流れ |
| [壊れ方ごとに検証の道具を選ぶ](choosing-verifiers-by-failure-mode.md) | 壊れ方ごとに道具を選ぶ整理 |
