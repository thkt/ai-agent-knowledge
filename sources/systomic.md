# systomic の、デザインシステムの約束をコメントに書いて lint の規則で守らせる設計（2026-12）

iduuck/systomic は、デザインシステムの約束を Oxlint の JS プラグインと Stylelint のプリセットの規則にし、人や agent が書いた UI のコードがそれに反していないかを lint で確かめるツールである。コンポーネントごとに、呼び出し側が渡してよい class や props、中に置いてよいアイコン、必ず含めるべき部品、必ず内側に置くべき親を、宣言の上のブロックコメント（`@systomic-allow`、`@systomic-parts` など）に書く。README、規則ごとの文書、注釈の文書、プリセット、注釈を読むコード、`examples/` の照合スクリプトを読み、テストと `examples/` の照合を手元で実行した。自分たちが採用した判断ではない。自分たちのアプリには入れていない。

## TL;DR

- systomic は、デザインの判断のうち機械で判定できるものを、lint の規則に移す。Oxlint の規則は 27 あり、`recommended` が 23（`error` 7、`warn` 16）、`suggestions` が 4（すべて `warn`）である。Stylelint のプリセットは、そのうち 12 の CSS 版を持つ。
- 約束は、コンポーネントの宣言の上のブロックコメントに書く。呼び出し側のファイルやパッケージが違っても、import をたどって宣言を見つけ、そのコメントを読む。`component-icons`、`required-parent`、`required-parts` は、設定のオプションでも同じ約束を書ける。そのときは設定が注釈より優先する。
- 規則そのものを確かめる仕組みがある。`examples/` の各ファイルに `expect-next-line:` で期待する診断を書き、本物の Oxlint と Stylelint を流した結果と突き合わせる。期待した診断が出ないとき、コメントの無い診断が出たとき、例の無い規則があるときのどれでも失敗する。手元で両方向の失敗を再現した。
- 数値の既定値には、作者の好みが入っている。アニメーションの上限（押したときの反応 160ms、モーダル 500ms など）や、文字間隔の範囲（-2%〜0%）は、チームで合意してから使う値である。
- プロジェクトは新しい。リポジトリの作成は 2026-12-02、照合した版は npm の 0.5.0（2026-12-10 00:59 JST 公開）である。実際のプロダクトでどれだけデザインのずれを防いだかは、公開されていない。

| 項目 | 内容 |
| --- | --- |
| 出典 | [iduuck/systomic](https://github.com/iduuck/systomic) |
| 著者・発行元 | iduuck |
| 公開日 | リポジトリの作成は 2026-12-02。npm の最初の公開は 2026-12-04 06:11 JST（`0.0.0-stage`） |
| 照合した版 | `main` の `abcc3ea`（2026-12-10 00:57 JST）。`package.json` の版は 0.5.0 |
| 照合日 | 2026-12-10 |
| 照合した範囲 | README、`AGENTS.md`、`docs/rules/` のうち `component-icons`、`component-overrides`、`focus-visible`、`no-conditional-overlay`、`origin-aware-scale`、`required-parent`、`required-parts`、`animation-duration`、`letter-spacing` の各頁、`docs/styling.md`、サイトの注釈の頁（`site/src/pages/annotations.md`）、`configs/` の 3 つのプリセット、`src/utils/annotations.ts`、`src/utils/components.ts`、`src/rules/required-parts.ts`、`scripts/check-examples.ts`、`.github/workflows/ci.yml`、`examples/`。手元で `pnpm test` と `pnpm examples` を実行し、`expect-next-line` を消す・足す変更で照合が失敗することを確かめた。公開パッケージの `.d.ts` からの注釈の読み取りは、テストの fixture で確かめられていることまで見た |
| この資料を根拠にした Issue | なし |

| 略称 | 資料 | 種別 |
| --- | --- | --- |
| README | [README.md](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/README.md) | 全体の説明、規則の一覧、2 つのプリセット |
| annotations | [site/src/pages/annotations.md](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/site/src/pages/annotations.md) | 注釈の書き方と、ファイルやパッケージをまたぐ読み取り |
| styling | [docs/styling.md](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/docs/styling.md) | スタイルの書き方ごとの読み取り |
| recommended | [configs/recommended.json](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/configs/recommended.json) | デザインシステムの約束の規則と、その既定の重さ |
| suggestions | [configs/suggestions.json](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/configs/suggestions.json) | 約束ではない、良い習慣の規則 |
| stylelint | [configs/stylelint.mjs](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/configs/stylelint.mjs) | `.css` / `.scss` 用のプリセット |
| check-examples | [scripts/check-examples.ts](https://github.com/iduuck/systomic/blob/abcc3eaeb4501c2ede337f17dae1c23ee239d021/scripts/check-examples.ts) | `examples/` の期待する診断との照合 |

## 中心の主張

**デザインシステムの約束を、人が読む文書ではなく、コンポーネントの宣言の上のコメントと lint の設定に書き、呼び出し側のコードがそれに反していないかを lint で判定する。** README は、systomic を「デザインシステムを固定の規則にする Oxlint の規則」と説明する。約束を守らせる場所を、レビューや文書から、CI で回る静的な検査に移している。

## 2 つのプリセット

| プリセット | 規則の数 | 既定の重さ | 位置づけ |
| --- | --- | --- | --- |
| `configs/recommended.json` | 23 | `error` 7、`warn` 16 | デザインシステムの約束に反するもの |
| `configs/suggestions.json` | 4 | すべて `warn` | デザインシステムには厳密には含まれない良い習慣。CI を落とさない |
| `configs/stylelint.mjs` | 12 | `error` 2（`focus-visible`、`origin-aware-scale`）、`warning` 10 | 上の規則のうち、`.css` / `.scss` に対応するもの |

README とプリセットの中身は一致した。Stylelint では、`interactive-cursor` と `interactive-select-none` は README の表で opt-in とされ、プリセットには入っていない。

### `error` の 7 規則

| 規則 | 何を報告するか | 約束の出どころ |
| --- | --- | --- |
| `component-icons` | コンポーネントの中に置かれた、許されていないアイコン（名前、`size` や `strokeWidth`、import 元） | `@systomic-icons` か `components` オプション |
| `component-overrides` | コンポーネントが許していない props、class、style | `@systomic-allow`、`@systomic-disallow` |
| `focus-visible` | `focus-visible` ではなく `focus:` / `:focus` を使っている。自動修正あり | 規則そのもの |
| `no-conditional-overlay` | `open` で開かず、条件付きで描画しているダイアログ、シート、ポップオーバー、メニュー | 名前の形、`@systomic-overlay`、設定 |
| `origin-aware-scale` | 位置を決めて出るオーバーレイが、トリガーではなく自分の中心から拡大する | 規則そのもの |
| `required-parent` | 必要な親の外に置かれた子コンポーネント | `@systomic-inside` か `parents` オプション |
| `required-parts` | 必要な部品が欠けた Accordion、Dialog、Tabs など | `@systomic-parts` か `parts` オプション |

注釈で約束を書く 4 規則（`component-icons`、`component-overrides`、`required-parent`、`required-parts`）は、約束を書いていないコンポーネントでは何も報告しない。`component-icons`、`required-parent`、`required-parts` の規則の文書は、コンポーネントか設定で約束を宣言するまで何も検査しない、と書く。`component-overrides` には、約束を設定で書くオプションは無い（規則の文書に設定の節が無く、コードのオプションは class の属性とヘルパーだけである）。コードでは、`required-parts` と `required-parent` は設定の `parts` / `parents` を先に見て、無ければ注釈を読み、どちらにも無ければ検査しない。`component-overrides` は `policyOfComponent()` が注釈を見つけなければ戻る。

## 約束をコメントに書く

### 注釈の種類

| 注釈 | 使う規則 | 書くこと |
| --- | --- | --- |
| `@systomic-allow <prop> <値...>` | `component-overrides` | その prop に渡してよい値 |
| `@systomic-disallow <prop> <値...>` | `component-overrides` | その prop に渡してはいけない値 |
| `@systomic-icons ...` | `component-icons` | 中に置いてよいアイコン。1 行の中の条件は AND、複数行は OR。`when:<prop>=<値>` でホストの props ごとに変える |
| `@systomic-parts A B\|C` | `required-parts` | 必ず含める部品。`\|` はどれか 1 つ |
| `@systomic-inside P\|aria-label` | `required-parent` | 必ず内側に置く親。小文字の候補は、要素自身の prop で満たせる |
| `@systomic-overlay` | `no-conditional-overlay`、`no-conditional-exit-content` | アプリのコンポーネントを、マウントしたまま `open` で開くオーバーレイとして扱う |

### 読み取り方

- **読むのは、宣言の真上のブロックコメントだけである。** `src/utils/annotations.ts` の `commentAbove()` は、宣言の直前にあるコメントを探し、それがブロックコメントでないか、間に空白以外があれば `null` を返す。
- **許可と禁止は引き算で合わせる。** `parsePolicy()` は `@systomic-(allow|disallow)` を正規表現で拾い、prop ごとに許可の一覧と禁止の一覧を作る。両方あれば、許可から禁止を除いたものが通る。行の無い prop は検査しない。`none` は何も許さない、`*` はすべて許す。
- **値にはグループがある。** `className`、`style`、`xstyle` では、`placement`（margin、position、z-index など）、`sizing`（幅、高さ）、`layout`（両方）を使える。padding、色、文字、枠、角丸はどのグループにも入らず、コンポーネント自身が決めるものとして扱う（annotations）。グループの定義は `src/utils/class-groups.ts` にある。
- **ファイルとパッケージをまたいで読む。** `src/utils/components.ts` の `componentTagValues()` などは、`findDeclaration()` で宣言を見つけ、その宣言の真上のコメントからタグを読む。相対 import、alias、barrel ファイル、`node_modules` のパッケージをたどる。注釈の文書は、公開パッケージでは `.d.ts` から読み、`tsc` の `removeComments` が有効だとコメントが残らない、と書く。テストには、公開パッケージの `.d.ts` の注釈を読む fixture がある。`removeComments` が有効な場合は、手元では試していない。
- **設定は注釈より優先する。** `required-parts` は、オプションの `parts` にあればそれを使い、無ければ注釈を読む。`component-icons` の文書も、`components` に書いたコンポーネントでは設定が注釈を置き換える、と書く。自分たちが持っていないコンポーネントにも約束を付けられる。

## スタイルの書き方

README と styling は、規則が Tailwind の class（`className`、`cn`、`clsx`、`cva`、`tv` などのヘルパー）、インラインの style、StyleX、スタイルシート（CSS modules、import した CSS、`@apply`）を読み、class の文字列を変数、`cva` / `tv`、import を通してたどる、と書く。Oxlint は CSS ファイルを lint できないので、`.css` / `.scss` は Stylelint のプラグインが受け持つ。class の属性やヘルパーの指定は、共通の設定ではなく規則ごとのオプションである（styling）。

## 規則そのものを確かめる仕組み

`scripts/check-examples.ts`（`pnpm examples`）は、次のように動く。

1. `examples/` の中の `expect-next-line:` コメントを読み、次の行に期待する診断（ファイル、行、規則）の一覧を作る。1 行に複数の規則を書けば、その数だけ期待する。
2. 本物の Oxlint と Stylelint の CLI を `examples/` に流し、出た診断の一覧を作る。
3. 2 つの一覧を多重集合として引き算し、次の 3 つを出す。
   - **Reported but not expected：** lint が出したが、コメントが無い診断。コメントの無い `valid.*` のファイルは、きれいなままでなければならない。
   - **Expected but not reported：** コメントはあるが、lint が出さなかった診断。
   - **Rules without examples：** 例のフォルダ、`valid.*` の例、期待する診断のどれかが無い規則。

どれか 1 つでもあれば、終了コード 1 で失敗する。CI（`.github/workflows/ci.yml`）は、この照合を独立したジョブで回す。`test/smoke.test.ts` も同じ関数を呼び、3 つが空であることを確かめる。

手元で、`abcc3ea` に対して次を確かめた。

| 試したこと | 結果 |
| --- | --- |
| `pnpm examples` をそのまま実行 | 成功。「91 expected diagnostics reported, valid examples clean」 |
| `pnpm test` をそのまま実行 | 34 ファイル、1415 テストが通った |
| `required-parts/invalid.tsx` の `expect-next-line` を消す | 失敗。「Reported but not expected」にその行が出て、「Rules without examples」にも `required-parts` が出た |
| `required-parts/valid.tsx` の先頭に `expect-next-line` を足す | 失敗。「Expected but not reported」にその行が出た |

見逃し（出るべき診断が出ない）と誤検出（出るべきでない診断が出る）の両方で失敗するので、規則を変えたときに、片方だけを見て通すことがない。ただし、照合するのは `examples/` に書いた例だけである。例に無い書き方での見逃しや誤検出は、この照合では分からない。

## 注意点

- **数値の既定値は作者の好みである。** `animation-duration` の上限は、押したときの反応 160ms、ツールチップ 200ms、ドロップダウン 250ms、その他 300ms、トースト 400ms、モーダル・ドロワー・シート 500ms で、`src/utils/durations.ts` の `DEFAULT_LIMITS` と一致した。`letter-spacing` の範囲は -2%〜0% で、`src/utils/letter-spacing.ts` の既定値と一致した。どちらもオプションで変えられるが、既定のままだとチームのデザインの方針と合わないことがある。
- **約束そのものが正しいかは、lint では決まらない。** lint が判定するのは、書いた注釈どおりか、までである。注釈の中身（どの class を許すか）は、デザインの判断として人が決める。
- **プロジェクトは新しい。** 作成から照合日まで 8 日で、npm は 0.5.0 まで上がっている。0.5.0 でも `component-icons` が新しく足されており、API や規則は変わりうる。
- **効果は分からない。** 実際のプロダクトで、デザインのずれやレビューの指摘がどれだけ減ったかは、リポジトリに書かれていない。未照合である。

## 自分たちへの示唆（未採用）

ここから先は資料の照合ではなく、手元の関心との照らし合わせである。検証した判断ではない。

- **判断を検査に移す例である。** [承認を検査に任せるための計測と、確認を規則へ移す流れ](../notes/delegating-merge-approval-to-checks.md) は、人が確認していることを lint や ast-grep の規則へ移し、同じ理由での確認を不要にする流れを書いた。systomic は、デザインの確認について、その移し先を既製の規則として用意している。
- **7 層の整理では、2 層目（静的解析）にあたる。** poteto の講演（[All Code Is Slop](all-code-is-slop-poteto-talk.md)）の 4 層では、2 層目の「静的な検査」にあたる。手元で話題にした 7 層の整理（コードの形、静的解析、テスト、形式手法、実行時、フィードバックループ、agent の判断）でも、静的解析の層である。対象が、コードの正しさではなく、デザインの一貫性である点が違う。
- **約束を型ではなくコメントに置く。** コメントは、コンパイラには読まれない。代わりに、ファイルやパッケージをまたいで、呼び出し側のコードに効く。講演が「コメントは強制できない」と述べたのは、人が読む説明としてのコメントである。systomic の注釈は、lint が読む入力なので、強制できる。
- **検査そのものを検査する。** `examples/` の両方向の照合は、規則の見逃しと誤検出を同時に見張る。[MAPE-K で lint ルールの採用と見直しを考える](../notes/mape-k-lint-rules.md) が、違反例で警告が出て許容例が通ることを確かめる、とした採用の条件と同じ形である。
- **取り入れるなら：** まず `error` の 7 規則（`component-icons`、`component-overrides`、`focus-visible`、`no-conditional-overlay`、`origin-aware-scale`、`required-parent`、`required-parts`）から始める。そのうち注釈で約束を書く 4 規則は、注釈を書くまで何も報告しないので、自分たちのデザインシステムで約束を決めたものから注釈を足せる。`warn` の規則は、数値の既定値をチームで合意してから、少しずつ足す。

## 照合の結果

- **文書とコードが一致したもの：** 2 つのプリセットの規則の数と重さ、`error` の 7 規則、注釈を宣言の真上のブロックコメントから読むこと、`required-parts` で設定が注釈より優先すること、`animation-duration` と `letter-spacing` の既定値、`examples/` の照合が 3 種類の不一致で失敗すること。
- **手元で実行して確かめたもの：** `pnpm examples` と `pnpm test` が通ること、`expect-next-line` を消したときと足したときの両方で照合が失敗すること。
- **未照合：** 実際のプロダクトでの効果（デザインのずれ、レビューの手間）。`removeComments` が有効な `.d.ts` で注釈が読めなくなること（文書の記述）。`examples/` に無い書き方での見逃しと誤検出。Stylelint の opt-in の 2 規則の動き。

## 照合の手順

1. 版を固定する：`gh api repos/iduuck/systomic/commits/main --jq .sha`。`abcc3eaeb4501c2ede337f17dae1c23ee239d021` であることを確かめる。
2. リポジトリの作成日を読む：`gh api repos/iduuck/systomic --jq .created_at`。npm の公開日を読む：`npm view systomic time --json`
3. README の「Two presets」と、規則の 2 つの表を読む。`configs/recommended.json`、`configs/suggestions.json`、`configs/stylelint.mjs` の規則と重さを数える。
4. 注釈の文書（`site/src/pages/annotations.md`）と、`docs/rules/` の上の 9 頁を読む。
5. 注釈の読み取りを読む：`src/utils/annotations.ts` の `commentAbove()` と `parsePolicy()`、`src/utils/components.ts` の `componentTagValues()`、`src/rules/required-parts.ts` の `requiredParts()`。
6. 既定値を読む：`src/utils/durations.ts` の `DEFAULT_LIMITS`、`src/utils/letter-spacing.ts` の `DEFAULT_MIN` と `DEFAULT_MAX`。
7. 照合スクリプトを読む：`scripts/check-examples.ts` の `checkExamples()` と、末尾の出力の 3 区分。`.github/workflows/ci.yml` の `examples` ジョブ。
8. 実行する：`pnpm install --frozen-lockfile`、`pnpm examples`、`pnpm test`。
9. 両方向の失敗を試す：`examples/src/rules/required-parts/invalid.tsx` の `expect-next-line` の行を消して `pnpm examples`。戻してから、`valid.tsx` の先頭に `// expect-next-line: systomic/required-parts` を足して `pnpm examples`。

## 関連する頁

| 頁 | 関係 |
| --- | --- |
| [Yusuke Kita が検査に移す前に決めること](kitasuke-human-judgment.md) | どの変更に規則を適用するかを先に決める。systomic なら、例外を認める部品と、引き続き違反を検出したい部品を対にして考えられる |
| [Anthropic が人の確認を求める範囲を見直した事例](anthropic-pr-approval-outcomes.md) | 安全な変更まで止めすぎた事例。lint の例外を広げるときも、誤検出が減ったかと、必要な警告まで消えなかったかを分けて調べたい |
| [承認を検査に任せるための計測と、確認を規則へ移す流れ](../notes/delegating-merge-approval-to-checks.md) | 人が確認していることを lint や ast-grep の規則へ移す流れ。systomic は、デザインの確認についての既製の移し先である |
| [MAPE-K で lint ルールの採用と見直しを考える](../notes/mape-k-lint-rules.md) | lint ルールを、違反例と許容例で確かめてから採用する案。`examples/` の両方向の照合が同じ形である |
| [poteto の講演「All Code Is Slop (Except Mine)」](all-code-is-slop-poteto-talk.md) | 投資の 4 層のうち 2 層目が静的な検査。コメントを lint のエラーメッセージに置き換えた話がある。systomic は、lint が読む入力としてコメントを使う |
| [実装を検証しやすさと agent の読みやすさで決め、人に特化した設計をやめる](../notes/design-for-verification-over-human-reading.md) | 実装を検査しやすい形に寄せる考察。注釈を宣言のそばに置くのは、約束を検査できる形で書く例である |
| [マネーフォワード「デザインシステムのフィードバックループをほぼ自動化した話」](design-system-feedback-loop-moneyforward.md) | デザインシステムへの要望を agent で処理する仕組み。systomic は、要望の処理ではなく、デザインの約束を守らせる検査である |

## 見直す条件

- 1.0 が出たとき、または注釈の書き方やプリセットの重さが変わったとき。
- `examples/` の照合の仕組みが変わったとき。
- 実際のプロダクトでの効果が、数字で公開されたとき。
- 自分たちのアプリで試したとき。
