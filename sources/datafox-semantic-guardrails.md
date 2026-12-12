# leostera「意味のガードレール」と datafox / SemGuard の考え方と根拠（2026-12）

Cloudflare の Leandro Ostera（Leo、@leostera）が、エージェント向けの意味のガードレールと、その中核になる Datalog エンジン datafox を公開した。投稿3件、論文2本、Lean の形式化、公開リポジトリとベンチマーク結果、SemGuard の実装を照合した。自分たちが採用した判断ではない。

## TL;DR

- 投稿の骨格は、tree-sitter などで構文を取り、全ファイルの AST から事実のグラフを作り、ストリーミングで並列な Datalog エンジンに規則を流す、という形である。製品としてその形を担うのは datafox 本体ではなく、SemGuard（および前身の lintbook）である。
- datafox v0.5.0 の論文は、注釈なしの実行時 Datalog で、列の起源解析、ハッシュ表からビット行列への遅延昇格、パススルーの word-OR 持ち上げ、の3つを Adaptive-Dense Datalog として定式化する。Lean 4 の `formal/`（1,199行、ソース上は `sorry` なし）が覆うのは、この表現の定理であり、速さの数字やエンジン全体の正しさではない。
- 「最速の Datalog エンジンより最大 20 倍」は、4M ノードの out-degrees を、20 スレッドの並列 Ascent（3,134.4 ms）と 16 スレッドの datafox（156.4 ms）で比べた値として、README・サイト・システム論文で一致する。比較相手の 3,134.4 ms はコミットされた結果 JSON の中央値と一致するが、datafox 側の 156.4 ms など Dense 側の代表値は、同じ結果ファイルの中央値としては見当たらない。ワークロードは手元では再実行していない。
- TypeScript 向けの CLI は、今日は SemGuard（npm / crates.io の 0.7.0）として公開されている。TS/JS の事実抽出は投稿の tree-sitter ではなく oxc である。組み込みの typescript パックと、ファイルをまたぐ structure パックがある。手元の TypeScript リポジトリでは回していない。

| 項目 | 内容 |
| --- | --- |
| 出典 | [ティーザー投稿](https://x.com/leostera/status/2128314456127991869)、[datafox の発表投稿](https://x.com/leostera/status/2128205949961654737)、[Adaptive-Dense の解説投稿](https://x.com/leostera/status/2128490095590211721)。論文 [Origin-Guided Adaptive Representations and Pass-Through Word-OR Lifting for Unannotated Datalog](https://datafox.leostera.dev/add-datalog.pdf) と [Datafox: Fast, Streaming, Embeddable Datalog in Safe Rust via Adaptive Dense Representations](https://datafox.leostera.dev/paper.pdf)。サイト [datafox.leostera.dev](https://datafox.leostera.dev)、[semguard.leostera.dev](https://semguard.leostera.dev)。リポジトリ [leostera/datafox](https://github.com/leostera/datafox)、[leostera/semguard](https://github.com/leostera/semguard)、[leostera/lintbook](https://github.com/leostera/lintbook) |
| 著者 | Leandro Ostera（@leostera、Cloudflare） |
| 公開日 | 発表投稿は 2026-12-02 19:13 UTC（2026-12-03 04:13 JST）。ティーザーは 2026-12-03 02:24 UTC（11:24 JST）。解説投稿は 2026-12-03 14:02 UTC（23:02 JST）。論文の日付は December 2026。datafox v0.5.0 は 2026-12-03 14:42 UTC（23:42 JST）、v0.6.0 は 2026-12-06 14:48 UTC（23:48 JST）。SemGuard v0.7 は 2026-12-05 20:40 UTC（2026-12-06 05:40 JST） |
| 照合日 | 2026-12-06 |
| 照合した範囲 | 上記投稿の全文（X の `note_tweet`）。短い論文とシステム論文の全文（`pdftotext`）。datafox v0.6.0（`58e2611`）の README、`formal/`、`bench/README.md`、`bench/results/`、`semguard.toml` と `.semguard/rules`。SemGuard の main（`e6be0b8`）の README、`Cargo.toml`、TypeScript フロントエンドと typescript / structure パック。lintbook の README。Riot の CodeDB として挙げられた [commit 714f24c](https://github.com/leostera/riot/commit/714f24c63cffddc7eae9a26c7159eabb21b7edd3)。crates.io の datafox 0.6.0 と semguard 0.7.0、npm の `semguard@0.7.0` |
| この資料を根拠にした Issue | なし |

## 中心の主張

**エージェントが毎回同じ誤りを見逃さないようにするには、構文から事実を集め、ファイルをまたぐ規則を決定的なクエリとして回す。そのクエリを、コンパイルなしで速く回すエンジンが datafox であり、規則をプロジェクトに載せる道具が SemGuard である。** 速さの根拠として、論文は Adaptive-Dense Datalog の3つの仕組みと、8本の合成ワークロードでの比較、SemGuard 上でのメモリ削減を挙げる。

## 考え方と根拠

| 考え方 | 出典の記述 | 照合の結果 |
| --- | --- | --- |
| 意味のガードレールは、近似パーサ、事実のグラフ、ストリーミングな Datalog、の3段である | ティーザー投稿は、最速の近似パーサ（tree-sitter）を使い、すべての AST の上に事実のグラフを作り、ガードレールをストリーミングで並列な Datalog エンジンで回す、と書く | 投稿の本文にある。製品としてこの段を実装しているのは SemGuard である。パーサは言語ごとに分かれる。多くの言語は tree-sitter、TypeScript / JavaScript は oxc、Python は Ruff、Rust は syn である。投稿はパーサの例として tree-sitter を挙げるが、TypeScript は oxc であり、その単純化とは一致しない |
| datafox は、実行時に規則を読む、埋め込み用の Datalog エンジンである | 発表投稿は「おそらく最速のストリーミング Datalog エンジン」と呼び、理想の anti-slop ツールを何度か作ろうとしてきた、と書く。README は再帰、層を分けた否定、集約、算術、比較、文字列と正規表現を挙げ、`unsafe` なしと書く | クレート datafox 0.6.0 が crates.io にある。クイックスタートと例は README にある。Node 向けの `@leostera/datafox` は README が 0.6.0 からあると書くが、照合時の npm registry は 404 を返した。「おそらく最速」は投稿の言い方で、比較の範囲は次の行 |
| 速さの中心は Adaptive-Dense Datalog である | 解説投稿と短い論文は、列の起源解析で領域を狭め、始めはハッシュ表、必要になってからビット行列へ遅延昇格し、パススルー変数を word-OR に持ち上げる、と書く | 短い論文の §3–5 と、定理 3.1、4.2、4.3、5.1 の主張がこれに対応する。実装は datafox の `src/dense.rs` などにある（中身の行単位の対応は追っていない） |
| 最大 20 倍は、最速の競合エンジンに対する値である | 投稿、README、サイト、システム論文の摘要は、単スレッドで最大 12.9 倍、複数スレッドで最大 20.0 倍と書く。20.0 倍は out-degrees（4M ノード、count と max）、12.9 倍はランダムグラフの推移閉包（2,000 ノード、単スレッド）である | 比較相手は Soufflé 2.5（インタプリタと C++）、Ascent 0.8.1（`ascent_par!` を含む）、Crepe 0.2.0、datafrog 2.0.1、Nemo 0.10.1。測定は Apple M1 Ultra（20 コア）の Mac Studio、各点は原則3回の中央値、プロセスの起動から答えの個数を出すまでの壁時計である。20.0 倍は並列 Ascent 20 スレッドの 3,134.4 ms を、datafox 16 スレッドの 156.4 ms で割った値として、README・サイト・システム論文 Table 3 で一致する。3,134.4 ms は `bench/results/fair-mac_studio-8d40a5c-all.json` の中央値と一致する。一方、README が載せる datafox の Dense 側の代表値（156.4、17.9、87.5、195.5 ms など）は、コミットされた結果 JSON の中央値としては見当たらない。近い値として、同じ out-degrees の datafox は 16 スレッド 144.2 ms、20 スレッド 134.1 ms と 147.5 ms がある。ハーネスとデータ生成手順は `bench/README.md` にある。ワークロードは手元では再実行していない |
| 証明が覆うのは、表現の定理である | 短い論文は、起源の健全性、word-OR 持ち上げと `changed_columns` の意味の等しさ、遅延昇格の不変条件、償却されたメモリと仕事量の上界を証明し、1,199 行の Lean 4（v4.36.0、`sorry` なし）で機械化した、と書く | `formal/` の行数は 1,199 で一致する。`formal/README.md` の定理表は、論文 Table 3（`origin_sound`、`lifting_equiv`、`changed_cols_sound`、`word_summary_or_equiv`、`promote_preserves_repInv` など）と対応する。ソースに `sorry` は無い。標準公理（`propext`、`Classical.choice`、`Quot.sound`）への依存は README が書く。`lake build` と `leanchecker` は手元では回していない。証明の対象に、20 倍の測定、GPU、エンジン全体の評価器は含まれない |
| 答えの正しさは、Soufflé との差分で見ている | 論文と README は、測定の前に答えの集合を Soufflé と比べ、無作為の層付きプログラム 7 万件超でも食い違いが無かった、と書く | ハーネスが Soufflé をオラクルにする手順は `bench/README.md` にある。結果 JSON には `verification: same` の点がある。7 万件の実行ログはリポジトリに無く、`oracle` は手元では回していない（未照合） |
| SemGuard で、疎な複数規則の解析のメモリが下がる | 短い論文 Table 2 は、遅延昇格の前後で、ripgrep のピーク RSS が 1,266.0 MiB から 110.9 MiB（11.4 倍）などと書く | 数字は2本の論文で一致する。対応する生の結果ファイルは datafox の `bench/results/` には無い。SemGuard の README が載せる「編集から報告まで」（ripgrep 56 ms など、2026-12-02、中央値7回）は、別の測り方である。どちらも手元では再実行していない（未照合） |
| 前身は Riot の CodeDB と lintbook である | 発表投稿が、最も古い動く反復は Riot の CodeDB、直前は lintbook、と書く | 挙げられた [commit 714f24c](https://github.com/leostera/riot/commit/714f24c63cffddc7eae9a26c7159eabb21b7edd3)（2025-11-20）は、OCaml の CodeDB に事実を置き、記号を問い合わせる変更である。lintbook の README は、Markdown の意図を Datafox のクエリに落とし、tree-sitter でファイルごとの事実を抜き、`lintbook check` で回す、と書く。GitHub Releases は空だった。brew と `curl \| sh` の導入手順は、実行していない（未照合）。今のガードレール製品として公開されているのは SemGuard である |

## ガードレールの実体と、規則の形

datafox 自体は、事実と規則を受けて答えを返すエンジンである。コードのガードレール（tree-sitter やそれに代わるパーサ、事実、規則、CLI）を出荷しているのは SemGuard である。datafox のリポジトリ自身も `semguard.toml` を持ち、`rust` と `structure` パックに加え、モジュール循環についてのプロジェクト規則を `.semguard/rules` に置いている。

SemGuard の README は、`semguard init` と `semguard check`、エージェント向けプラグイン、GitHub Action `leostera/semguard@v0.7` を説明する。照合時の公開版は npm と crates.io の 0.7.0 である。同じ README の「現行リリースは v0.5」は、この時点では古い。依存する datafox は、SemGuard の `Cargo.toml` では `0.5` である。

規則は `.dl`（Datalog）である。リポジトリの `packs/*/rules` には 1,421 個の規則ファイルがあり、README の「1,421 の組み込み規則、54 パック」と一致する。「50 言語」の数え方は、パック数そのものではない。

TypeScript の例として、`typescript/no-as-cast` は `as const` を除く `as` を見つける。`typescript/no-deep-package-imports` は、パッケージの `src/` や `lib/` など内部パスへの import を見つける。ファイルをまたぐ例として、`structure/no-module-cycles` は、モジュール参照の強連結成分から循環の辺を出す。README のプロジェクト規則の例は、「`std::env::var` を呼んでよいのは config モジュールだけ」のように、参照先と所属モジュールを条件にする。

## ast-grep との関係

[ast-grep](https://ast-grep.github.io/) は、1ファイルの構文の形をパターンとして書いて禁止する道具である。このリポジトリでは、機械的なガードレール（境界の `as`、確認の欠落など）の候補として、すでに [choosing-verifiers-by-failure-mode.md](../notes/choosing-verifiers-by-failure-mode.md) と [combine-ts-verifiers-by-project-type.md](../notes/combine-ts-verifiers-by-project-type.md) が位置づけている。どちらも、規則を手元で回してはいない、と書いてある。

SemGuard 側の規則は、ファイルをまたぐ事実（解決した import、参照、呼び出しの先、モジュールの循環）に対するクエリになりうる。1ファイルの構文の禁止（`as` や `console.log`）でも使えるが、そこは ast-grep や既存の linter と重なる。SemGuard の README 自身が、linter がすでに得意なことはそちらに任せ、自分はプログラム全体の関係を見る、と書く。`--fix` は SemGuard には無い。

向く場面の分け方（照合者の読み、未実行）は次である。

- **ast-grep が向く：** 1ファイルの構文として書ける禁止。既存のパターン言語で足り、書き換えもしたいとき。
- **SemGuard が向く：** 「公開エントリ以外から内部を import しない」「このモジュールだけがこの関数を呼ぶ」「モジュールが循環しない」のように、名前の解決とファイルをまたぐ関係が必要なとき。
- **どちらでも足りない：** 型としてありえない状態を排除すること、振る舞いの性質、設計の検査。これらは、手元の整理では型、fast-check、Quint などの層の話である。

## TypeScript で、今日使えるか

使える形はある。ただし、この照合では SemGuard を TypeScript のリポジトリで回していない。

- **CLI：** `npm install -g semguard`（照合時は 0.7.0）と `cargo install semguard`（crates.io も 0.7.0）が案内されている。`semguard check` と `semguard query` がある。導入スクリプトと、手元のプロジェクトでの実行はしていない。
- **TypeScript の構文：** `semguard-lang-ts` は oxc（パーサ、意味解析、モジュール解決）で `.ts` / `.tsx` / `.js` などを読む。tree-sitter の TypeScript 文法は、このフロントエンドの依存には無い。投稿のアーキテクチャ説明とは、ここがずれている。
- **規則：** typescript パックに 43 個の `.dl` がある（`no-as-cast`、`no-explicit-any`、`no-deep-package-imports` など）。言語を問わない structure パックに、循環や層の規則がある。
- **型：** SemGuard の比較表は、TypeScript の型については「書かれたとおり」（◐）とし、typescript-eslint のような型つき検査とは分けている。
- **エンジン単体：** datafox 0.6.0 は crates.io にある。JavaScript バインディング `@leostera/datafox` は、照合時に npm へは無かった。

## 限界

- **20 倍などの壁時計は、著者のマシンの公開数字である。** 比較相手の最速値は結果ファイルと一致するが、datafox の Dense 側の代表値の出所は、コミットされた JSON からは辿れない。再実行もしていない。
- **ワークロードは合成データである。** `bench/README.md` 自身が、実データの見た目を模したものではない、と書く。
- **比較は、解釈実行の datafox と、プログラムをバイナリに焼いた Ascent / Crepe / datafrog / コンパイル済み Soufflé を並べている。** README はこの違いを書く。一部の点では Soufflé が落ち、Nemo は Andersen を 5 分以内に終えなかった、とも書く。
- **Lean の証明は表現の定理に限る。** 検査は手元では回していない。
- **lintbook の導入と速さ（約 3 万行で約 300 ms）は、README の記述だけの確認である。**

## 手元の資料との関係（未採用）

この節は、照合者がこのリポジトリの既存の頁と突き合わせた結果である。 SemGuard も datafox も、設定には入れておらず、手元の TypeScript リポジトリでは回していない。

| 出典の考え方 | 手元の資料 |
| --- | --- |
| 1ファイルの構文の禁止は、機械的なガードレールになる | [choosing-verifiers-by-failure-mode.md](../notes/choosing-verifiers-by-failure-mode.md) と [combine-ts-verifiers-by-project-type.md](../notes/combine-ts-verifiers-by-project-type.md) は、TypeScript ではその役を ast-grep に置く案を書く。[vocabulary-for-asking-agents.md](../notes/vocabulary-for-asking-agents.md) は、レビューで見つけた確認を lint や ast-grep に落とすことをポカヨケと呼ぶ。SemGuard の 1ファイル規則は、同じ層の別実装になりうる |
| ファイルをまたぐ関係の規則 | 既存の頁は、ast-grep を主に 1ファイルの構文禁止として書いている。公開エントリやモジュール循環のような規則は、そこの対象になっていない。SemGuard が足しうるのは、この隙間である（照合者の読み、未実行） |
| 証明の範囲を先に決める | 短い論文の Lean は、速さではなく表現の定理を覆う。証明が実装全体を覆わない、という整理は、[lean-proved-sql-optimizer-post.md](lean-proved-sql-optimizer-post.md) や [pstack-formal-verification.md](pstack-formal-verification.md) と向きが同じである |

## 照合の結果

- **照合した主張：** 投稿の3段構成、datafox が実行時 Datalog エンジンであること、Adaptive-Dense の3要素、Lean の定理の対象と行数、SemGuard がガードレールの CLI であること、TypeScript が oxc であること、組み込み規則 1,421 個、比較相手の最速値と 20.0 倍の定義。
- **出典とずれたこと：** 投稿はパーサを tree-sitter に寄せて書くが、TypeScript は oxc である。README の「現行リリースは v0.5」は、照合時の SemGuard は 0.7.0 だった。datafox の Dense 側の代表値（156.4 ms など）は、公開されている結果 JSON の中央値としては見当たらない。
- **読んでいないもの：** SemGuard の全パックの規則本文、GPU バックエンドのシェーダ、Riot CodeDB の全履歴。
- **動かしていないもの：** datafox のベンチマークと `oracle`、Lean の `lake build` / `leanchecker`、`semguard check`、lintbook、ast-grep の規則。

## 照合の手順

1. 投稿3件を X の API で取得し、長い本文は `note_tweet` を読む。
2. `https://datafox.leostera.dev/add-datalog.pdf` と `https://datafox.leostera.dev/paper.pdf` を取得し、`pdftotext -layout` で本文にする。
3. `https://github.com/leostera/datafox` を v0.6.0 の main でクローンし、README、`formal/`（行数と `sorry`）、`bench/README.md`、`bench/results/*.json` の size `l` の中央値、`semguard.toml` を読む。壁時計の中央値を README の表と突き合わせる。
4. `https://github.com/leostera/semguard` をクローンし、README、言語クレートのパーサ、`packs/typescript` と `packs/structure`、`packs/*/rules` のファイル数を読む。npm の `semguard` と crates.io の版を確認する。
5. lintbook の README と、発表投稿が挙げた Riot の commit を読む。
6. 既存の `notes/` で ast-grep の位置づけを確認する。tack や rein への接続は、この照合では見ていない。

## 見直す条件

- datafox の Dense 側の代表値（156.4 ms など）が、コミットされた結果ファイルから辿れるようになったとき。
- 同じハーネスを、別のマシンで再実行したとき。
- SemGuard を TypeScript のリポジトリで回し、ast-grep の規則と役割を比べたとき。結果は `knowledge/` に書き、このページを根拠として引く。
- Lean の `formal/` を `leanchecker` で確認したとき。
