# mekiki：AI エージェントが偽のパッケージや古い依存を入れる前に、読み取り専用の検査で止める道具（2026-12）

[sahenjp/mekiki](https://github.com/sahenjp/mekiki) は、OSS の選定・比較・検査と、slopsquatting（AI が作った実在しないパッケージ名を悪用する攻撃）への備えを目的にした、読み取り専用の Rust 製の道具である。CLI、MCP サーバー、Claude Code の PreToolUse フック、Agent Skill として使える。README、使い方、セキュリティ方針、設計文書、同梱の Skill を読み、主張と設計上の限界を照合した。手元ではインストールも実行もしていない。自分たちが採用した判断ではない。

## TL;DR

- 中心は、エージェントがパッケージを入れる前に、名前を本物のレジストリと照合し、偽の名前（typosquat）や実在しない名前、非推奨・yank 済み、既知の脆弱性のあるパッケージを止めることである。CLI の `hook` は、止めるとき exit code 2 を返す。
- 設計文書を読むと、`hook` は既定で fail open である。入力が読めない、フックの JSON が壊れている、レジストリのエラーが起きた、という場合は、警告を出して exit 0 で通す。内部のエラーでも止めたいなら `--fail-closed` が要る。また `--format claude-code` では、拒否の判定を JSON の envelope で返し、プロセス自体は exit 0 で終わる。
- セキュリティ方針は、守りを 5 層（外向きの DLP、受け取った文章のプロンプトインジェクション対策、読み取り専用、localhost デーモンの防御、プライバシーのプロファイル）で説明し、残る限界も書いている。Bash などの道具は、ホストのエージェントやハーネスが握ったままなので、新しい形のプロンプトインジェクションはエージェントに影響しうる。
- 対応するエコシステムは、npm、crates、PyPI、RubyGems、Go、Packagist、NuGet の 7 つである（`llms.txt` と設計文書）。
- 手元では動かしていない。実際の誤検知率、すり抜け率、`bash -c` などの回り道をどこまで拾うかは未検証である。確認日は 2026-12-13。

| 項目 | 内容 |
| --- | --- |
| 出典 | [sahenjp/mekiki](https://github.com/sahenjp/mekiki)（GitHub リポジトリ） |
| 作者 | sahenjp。README は、原案・アイデアを StudioYebisu とする |
| 公開日 | 最新リリース `v2026.12.6` は 2026-12-11（公開時刻 11:20 UTC、20:20 JST）。その前のリリースは `v2026.12.5`（2026-12-09）、`v2026.12.4`（2026-12-08） |
| 照合した版 | `main` の `a28f49c`（2026-12-11）。MIT ライセンス、Rust 製 |
| 確認日 | 2026-12-13 |
| 照合した範囲 | `README.md`（日本語）、`docs/USAGE.md`、`SECURITY.md`、`llms.txt`、`skills/mekiki/SKILL.md`、`config/default_policy.toml`、`docs/ARCHITECTURE.md` のうち `hook`、検証、typosquat 検出、`audit`、SARIF の節。ファイルの一覧（90 ファイル）で `docs/ARCHITECTURE.md`、`docs/SCHEMA.md`、`skills/mekiki/` があることを確かめた |
| 読んでいない範囲 | `docs/SCHEMA.md`、`CHANGELOG.md`、`AGENTS.md`、ソースコード、テスト、リリースノートの本文。JSON 出力の細かい契約と、判定のしきい値の実装は照合していない |
| この資料を根拠にした Issue | なし |

| 略称 | 資料 | 種別 |
| --- | --- | --- |
| README | [README.md](https://github.com/sahenjp/mekiki/blob/main/README.md) | 目的、導入の手順、主なコマンド |
| USAGE | [docs/USAGE.md](https://github.com/sahenjp/mekiki/blob/main/docs/USAGE.md) | コマンド一覧、エージェントへの接続、認証、デーモン |
| SECURITY | [SECURITY.md](https://github.com/sahenjp/mekiki/blob/main/SECURITY.md) | 脅威モデル、5 層の守り、残る限界 |
| ARCHITECTURE | [docs/ARCHITECTURE.md](https://github.com/sahenjp/mekiki/blob/main/docs/ARCHITECTURE.md) | `hook` の解析、判定、失敗時の方針 |
| SKILL | [skills/mekiki/SKILL.md](https://github.com/sahenjp/mekiki/blob/main/skills/mekiki/SKILL.md) | エージェント向けの選定手順 |
| llms | [llms.txt](https://github.com/sahenjp/mekiki/blob/main/llms.txt) | AI 向けの要約、`hook` のオプション |
| policy | [config/default_policy.toml](https://github.com/sahenjp/mekiki/blob/main/config/default_policy.toml) | DLP、スコア、リスク判定の既定値 |

## 1. 解決しようとする問題

README は、AI エージェントが怪しいパッケージを入れる前に止め、コードや秘密情報を外に送らせない、と掲げる。USAGE と SKILL から読むと、対象は次の 3 つである。

- **slopsquatting**: エージェントが作った実在しないパッケージ名を、攻撃者が先に登録して悪用する攻撃。policy の既定値では、公開から 45 日以内で、ダウンロードが 500 未満のパッケージを疑う条件にしている。
- **typosquatting**: 人気のパッケージに似せた名前。ARCHITECTURE によると、エコシステムごとの人気パッケージの辞書（バイナリに同梱）と名前を比べ、編集距離などに加えて、名前の一部に人気の名前を含む組み合わせ（combosquatting）と、見た目の似た Unicode 文字（homoglyph）も見る。4 文字未満の名前は、誤検知を減らすため対象から外す。
- **古い・脆弱な依存の選定**: `compare`、`alternatives`、`audit` で、更新の止まったライブラリや既知の脆弱性のある依存を見つける。policy では、最終更新から 365 日を警告の目安にし、Stars が 1,000 以上の成熟したプロジェクトは例外にする。

道具としての性質は、読み取り専用の単一バイナリである。SECURITY と SKILL は、リポジトリの clone やビルド、パッケージのインストール、任意のファイルの読み書き、シェルの実行をしない、と書く。

## 2. 主な機能

USAGE のコマンド一覧と、llms、ARCHITECTURE を照合した。

| コマンド | 内容 | 照合で分かったこと |
| --- | --- | --- |
| `hook` | インストールのコマンドを読み、偽の名前や実在しないパッケージを止める | stdin のシェルのコマンドか、Claude Code の PreToolUse の JSON、または `--command` を受ける。止めるときは exit code 2。`typosquatting_suspected`、`target_missing`、`slopsquat_suspect`、`deprecated_or_yanked`、`known_vulnerabilities` を重い所見として止める。カスタムレジストリの指定と、URL からの直接インストールは、リスクの旗として出す（ARCHITECTURE） |
| `verify` | パッケージやリポジトリが本物で安全かを 1 回で確かめる | 検査ごとに Pass / Warn / Fail を付け、全体の判定は最も悪い検査に合わせる。結果には、次にすべきことを示す `recommended_action` が付くが、これは助言で、mekiki 自身は実行しない |
| `audit` | 依存ファイルの全パッケージを一括で検査する | マニフェスト（`Cargo.toml`、`package.json`、`pyproject.toml`、`go.mod` など）とロックファイル（`Cargo.lock`、`package-lock.json` など）を受ける。`--sarif` で SARIF 2.1.0 を書き、CI のコードスキャンに渡せる。SARIF には Warn と Fail のパッケージだけが出る |
| `compare` | 複数のリポジトリを表で比べる | 1〜8 個の `owner/repo` を受け、Score、Stars、License、最新版、Downloads、依存数、CVE、OpenSSF Scorecard、Risk flags を並べる。スコアの重みは、`production-safe`、`fast-modern`、`minimal-deps` の 3 つのプロファイルで変わる（policy） |
| `discover` | 目的に合う OSS の候補を探す | GitHub、公式レジストリの検索（crates.io、npm、RubyGems）、Hacker News を並行して探す。SearXNG 互換の自前の検索は任意で、無くても動く |
| `inspect` | clone せずにリポジトリの中身を見る | ファイルツリー、指定したファイル、キーワードで絞った Issue、リリース、マニフェスト、インストール時のフックの有無、プロンプトインジェクションの旗を返す |
| `alternatives` | 更新の止まったライブラリの代替を探す | アーカイブ済み、fork、対象自身を除いて候補を返す |
| `setup` / `doctor` / `update` | 設定スニペットの表示、環境の診断、自己更新 | `setup` は表示するだけで、設定ファイルは書き換えない（llms）。`update` は CLI だけで使え、SHA-256 のチェックサムを確かめてから適用する。MCP からは更新できない |

すべてのコマンドは `--json` を付けられる。

## 3. エージェントへの接続

USAGE、llms、SKILL を照合した。

- **MCP**: `mekiki setup --client claude-code`（ほかに `codex`、`cursor`、`claude-desktop`、`all`）で、MCP サーバー登録用の設定スニペットを出す。MCP のツールは 6 つ（`oss_discover`、`oss_compare`、`oss_inspect`、`oss_verify`、`oss_alternatives`、`oss_audit`）で、すべて読み取り専用の印（`readOnlyHint`）が付く。`oss_audit` はマニフェストの中身を受け取り、MCP からはファイルのパスを読まない。
- **PreToolUse フック**: `mekiki setup --hook` は、Claude Code の `~/.claude/settings.json` に貼る `PreToolUse`（matcher `Bash`）の設定を出す。コマンドは `mekiki hook --format claude-code` で、止めるときは deny の判定と理由をエージェントに返す。フックは読んだコマンドを実行しない。SKILL は、このフックを `oss_verify` を補う機械的な網であり、代わりではない、と位置づける。
- **Agent Skill**: `skills/mekiki` をスキルの置き場に置く。手順は 4 段である。要件を先に固定し、社内の名前や秘密を除いた抽象的な語で複数の角度から探し、上位の候補を比べて clone せずに調べ、最後に勧めるものすべてを `oss_verify` にかける。本番に勧めるには `Pass` が要り、`Warn` はすべて説明し、`Fail` は退ける。MCP の無いハーネス向けに、標準ライブラリだけの Python の橋渡しスクリプトも入っている。
- **GitHub の認証**: `GITHUB_TOKEN`、`GH_TOKEN`、または `gh auth login` の資格情報を使う。無ければ、1 時間 60 リクエストの無認証の REST に落ち、GraphQL が使えないため、返る情報が減り、回数制限にも当たりやすくなる。

## 4. セキュリティ設計と限界（SECURITY.md）

SECURITY は、守りを多層の防御と位置づけ、信頼できない文章を実行しても安全にするものではない、と最初に断っている。

| 層 | 内容 |
| --- | --- |
| 1. 外向きの DLP | 秘密、トークン、ローカルのパス、メールアドレス、プライベート IP を外に出さない。問い合わせは 200 文字まで。接続先は固定の許可リストに限り、リダイレクトは無効。GitHub の認証は `api.github.com` にだけ付ける |
| 2. 受け取る側のプロンプトインジェクション対策 | HTML コメント、`script` と `style`、幅ゼロの文字、双方向制御文字、Unicode Tag Block、Markdown の画像ビーコンを取り除く。指示を上書きするような文章は、`prompt_injection_suspected` の旗を付けて隔離する |
| 3. 読み取り専用 | 任意のファイルの読み書き、シェルの実行、自動のインストールをしない。トークンはキャッシュ、ログ、レポートに書かない |
| 4. localhost デーモンの防御 | `127.0.0.1` にだけ結び、`Host` ヘッダーを許可リストで確かめ、ブラウザからの `Origin` はすべて拒む。インストールごとに作る Bearer トークン（権限 0600）を使い、`--idle-timeout` で終わる |
| 5. プライバシーのプロファイル | `strict`、`self-hosted`、`standard`、`offline` の 4 つ |

ほかに、TLS の独自 CA の指定（`--ca-bundle`）はローカルの設定だけで、MCP の引数としては公開しない。セキュリティ修正は最新の `2026.12.x` にだけ出る。

**残る限界**として、SECURITY は次の 2 つを書く。

- Bash などの道具は、ホストのエージェントやハーネスが握ったままである。新しい形の自然言語のプロンプトインジェクションは、ハーネスが承認を求め、信頼できない根拠には読み取り専用のサブエージェントを使わない限り、エージェントに影響しうる。
- macOS では、署名のないバイナリが Gatekeeper に止められることがある。

設計文書から分かった、`hook` の限界も足しておく。

- **既定で fail open**: 入力が読めない、フックの JSON が壊れている、レジストリのエラーが起きた、という場合は exit 0 で通し、警告を stderr に出す。`--fail-closed` で、内部のエラーを拒否に変えられる。警告どまりの所見まで止めるには `--strict` が要る。
- **終了コードの読み方**: `--format claude-code` では、拒否を envelope で返し、プロセスは exit 0 で終わる。exit code で判定するなら、この形式を使わない。
- **解析の対象**: ARCHITECTURE は、`$(...)`、バッククォート、`sh -c`、`eval`、`command`、`exec`、`xargs` などの包みを再帰的にほどく、と書く。実際にどこまで拾うかは、ソースとテストを読んでおらず、実行もしていないので未照合である。コマンドの文字列の解析には、書き方によって取りこぼしが出る、という手元の結果がある（下記の関連ページ）。

## 5. 手元の資料との関係

- [Bash のコマンドの文字列を読む公開の関門は、29 通りの書き方のうち 16 通りを通した](../knowledge/command-string-gate-misses-publish-spellings.md): PreToolUse(Bash) でコマンドの文字列を解析する関門が、`bash -c`、`eval`、スクリプト経由などを通した記録。mekiki の `hook` も同じ種類の関門なので、導入するなら同じように書き方を変えた入力で測る必要がある。
- [AI が作り、信頼できる検査器が決める](../notes/ai-generates-trusted-checker-decides.md): 機械的に決められる判定を、決定的な検査器に任せる考え方。mekiki は、パッケージ名の照合をプロンプトではなくフックとレジストリで行う例にあたる。
- [Anthropic「Zero Trust for AI agents」](zero-trust-for-ai-agents-anthropic.md): 禁止は指示ではなく権限で行う、という助言。mekiki の `recommended_action` は助言にとどまり、止めるのはフックの側である、という分担と重ねて読める。

## 照合の手順

1. `~/.local/bin/scout repo-read sahenjp/mekiki <path>` で、`README.md`、`docs/USAGE.md`、`SECURITY.md`、`llms.txt`、`skills/mekiki/SKILL.md`、`config/default_policy.toml`、`docs/ARCHITECTURE.md` を読む。
2. `~/.local/bin/scout repo-tree sahenjp/mekiki` で、`docs/ARCHITECTURE.md`、`docs/SCHEMA.md`、`skills/mekiki/` があることを確かめる。
3. `gh release view v2026.12.6 -R sahenjp/mekiki --json publishedAt` と `gh api repos/sahenjp/mekiki/commits/main` で、リリース日と照合した版を確かめる。
4. `hook` の終了コードと失敗時の方針は、USAGE ではなく ARCHITECTURE の「Pre-install hook」の節と llms のコマンド説明で確かめる。

## 未検証・未照合

- 手元でのインストールと実行（README の導入手順にある `echo 'npm install lodahs' | mekiki hook` が exit code 2 になるかを含む）は、していない。
- 実際の誤検知率とすり抜け率、判定の速さは、測っていない。リポジトリにも、この率を示す数字は見当たらなかった（テストは読んでいない）。
- `bash -c`、スクリプト経由、別名（alias）など、書き方を変えたインストールのコマンドを `hook` がどこまで拾うかは、未照合である。
- Codex と Cursor で PreToolUse に相当するフックをどう登録するかは、照合した資料に書かれていなかった。`setup --hook` が出すのは Claude Code 向けの設定である。
- Stars の数は時点で変わるため、記録していない。

## 見直す条件

- 手元でインストールし、偽の名前と書き方を変えたコマンドで `hook` を試したとき。
- `2026.12.x` より後の系列が出て、`hook` の失敗時の方針や対応エコシステムが変わったとき。
