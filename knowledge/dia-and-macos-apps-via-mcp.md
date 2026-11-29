# Claude Code と Codex から Dia と macOS のアプリを操作する

## TL;DR

- 普段使っている Dia で、Claude Code と Codex CLI の両方が `browse` MCP を通じて公開ページを開き、本文中のリンクを読めた。macOS の計算機では、両方が `cua-driver` MCP からボタンを押し、計算結果を画面から読めた。
- 人に Dia のタブを渡して操作を再開するところは `browse` CLI で確認した。最初は接続が切れ、2回目は同じタブで読み取りを再開できた。ログインや 2FA を伴う操作は未検証。
- 検証日は 2026-11-28。検証を進めたモデルは `gpt-6.2-astra`。テスト用に起動した各クライアントのモデル ID は未確認。

## 結論

この Mac では Dia に OpenCode browse の拡張を追加し、macOS のアプリには Cua Driver を使う。どちらの MCP サーバーもユーザー単位で登録できる。作業リポジトリを移っても登録し直す必要はない。

## 採用した理由

参考にした16ツールの比較では、著者はブラウザーに Ardia、Mac アプリに cua-driver を選んだ。手元で判断したかったのは、今の Dia を使い続けながら、Claude Code と Codex から同じブラウザーを操作できるかだった。まず CLI で Dia の拡張と macOS の権限が機能することを確かめ、次に両クライアントの新しいセッションから登録済みの MCP を呼び出した。[元の投稿](https://x.com/mvanhorn/status/2125974014032323047)・[比較記事](https://x.com/i/article/2125738584712056832)

## 却下した案

この用途のために既定ブラウザーを Ardia に替えるのは見送った。公開ページの操作とタブの引き継ぎは Dia でできた。Ardia との速度、メモリ使用量、タスクの成功率は比較していない。

## 検証

| 対象 | 検証時の構成 |
| --- | --- |
| ブラウザー | Dia 1.59.0、OpenCode browse CLI 0.1.5、Dia に追加した browse 拡張 |
| Mac アプリ | macOS 標準の計算機、cua-driver 0.66.0。CuaDriver にアクセシビリティと画面収録を許可 |
| MCP クライアント | Claude Code 2.1.332、Codex CLI 0.172.0。各クライアントを作業リポジトリ外から起動 |

### 再現手順

1. Dia に browse 拡張を追加し、ローカルの browse と一度ペアリングする。`browse pair --list` で接続先を確認する。手元では Dia が Chromium と表示されたため、テスト用 URL が実際に Dia のウインドウに開いたことも確認した。[browse の公式手順](https://github.com/anomalyco/browse)
2. Cua Driver をインストールし、`cua-driver permissions grant` で macOS の権限を設定する。`cua-driver permissions status` で両方の権限とテスト撮影の成功を確認する。[Cua Driver の公式手順](https://github.com/trycua/cua/blob/main/docs/content/docs/cua-driver/quickstart.mdx)
3. 次のコマンドでユーザー設定に登録する。後半2行は、この Mac で使った cua-driver のインストール先を指定している。

   ```sh
   npx -y @opencode/browse install -a claude codex --no-open --no-wait
   claude mcp add --scope user cua-driver -- "$HOME/.local/bin/cua-driver" mcp
   codex mcp add cua-driver -- "$HOME/.local/bin/cua-driver" mcp
   ```

4. 各クライアントの新しいセッションで「browse MCP で公開ページを新しいタブに開き、スナップショットからリンク名を一つ返して」と依頼する。クライアントごとに URL を変え、MCP の呼び出し記録と Dia に開いたタブを照合する。
5. アプリ操作は「cua-driver MCP でテスト用の計算機を開き、指定の式をボタンで入力して、新しく取得した画面から結果を読んで」と依頼する。複数の計算機があるときは、テスト用のプロセスとウインドウを指定する。

### 結果

| 操作経路 | 観察した結果 |
| --- | --- |
| Claude Code → browse MCP → Dia | example.com のテスト用タブを開き、スナップショットから「Learn more」を読んだ。 |
| Codex CLI → browse MCP → Dia | example.org の別タブを開き、同じリンク名を読んだ。両方の URL を Dia 側でも確認し、テストタブを閉じた。 |
| Claude Code → cua-driver MCP → 計算機 | 6 × 8 を入力し、操作後の画面で 48 を確認した。 |
| Codex CLI → cua-driver MCP → 計算機 | 初回は「＝」を押す前に対象ウインドウが消えた。新しい計算機で各クリック前に画面の状態を取得し直すと、7 × 9 の結果として 63 を読めた。初回のウインドウが消えた原因は未確認。 |

**人への引き継ぎ。** browse CLI の初回試行では `handoff` が `continued` を返した後、同じタブを読もうとすると、デバッグ通知が閉じられたため接続が切れたと報告された。2回目は再開通知を受けた直後に同じタブでリンクを読めて、タブも閉じられた。引き継ぎの成否は、通知後の操作まで含めて判定した。両 MCP クライアントでの引き継ぎは未検証。

**クリック後の確認。** cua-driver CLI の予備試験では、計算機のボタンを押した結果が `unverifiable` でも、操作後のスクリーンショットに式「6×7」と答え「42」が表示された。クリックの戻り値だけでは、目当ての計算が終わったかを判定できなかった。

## 見直す条件

Dia、拡張、ドライバー、MCP クライアントの更新後に問題が出たら、同じ公開ページと計算機で、接続・操作・結果の読み取りのどこで失敗するかを確認する。ログインや 2FA を含む作業に使う場合は、その画面で人に操作を渡し、同じタブで再開できるかを別途試す。
