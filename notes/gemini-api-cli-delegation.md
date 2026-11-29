# Gemini に作業の一部を任せる CLI の設計

考察日 2026-11-29。Google の `gemini-api-cli` の README で、ファイル解析、バックグラウンド実行、リクエストの確認方法を調べた。以下の画面レビューは使い方の案で、CLI や API は実行していない。[参照した版の README](https://github.com/google-gemini/gemini-api-cli/blob/3dcbb6e542c222dad1e6f5b6e43cb390561d0cca/README.md)

## 頼みたい作業と渡す文脈を選ぶ

Claude Code や Codex から `gemini-api` を呼ぶとき、入力は呼び出し側が選ぶ。たとえば画面の初見レビューなら、スクリーンショットと「次に何を押せばよいか迷う箇所はどこか」という問いを渡す。実装意図を先に説明すると、その説明を知らない利用者が迷う箇所を見落とすかもしれない。指摘を受け取った後は、元のセッションで要件と照合して修正を決める。

README によれば、生成した画像はファイルのパスで受け取れる。長い調査はバックグラウンドで開始し、返された interaction ID で進捗や結果を取得できる。呼び出しごとに入力を選べる一方、会話を続けたい場合は前の interaction ID を明示してつなげられる。

## エージェント向け CLI に取り入れたい点

`--usage` でコマンドと引数の一覧を機械可読な形で取得し、リクエスト本文を組み立てるときは `--schema` で入力形式を調べられる。さらに `--dry-run` は、入力を検査し、認証情報を伏せた送信予定の HTTP リクエストを表示する。ネットワークに接続せずに、エージェントと人が同じ内容を点検できる。

```sh
gemini-api agent run --schema
gemini-api generate "この変更を一文で要約して" --dry-run
```

自作 CLI でも、引数を調べるところから実行前の確認までを CLI 自身で完結させたい。ドライランで確かめられるのは手元で組み立てた要求までで、認証が通るか、モデルから期待する結果が返るかは実際に呼んで確かめる。

## scout でサイト内検索 API を見つける

CLI の出力を読むエージェントに、次に呼べる API をどう伝えるか。Cloudflare の Search for Agents は、各ページの HTML に検索 URL のテンプレート（`agent:endpoint`）と HTTP メソッド（`agent:method`）を載せる。検索すると、回答の根拠に使える本文が Markdown で返る。[Cloudflare の発表](https://blog.cloudflare.com/search-for-agents/#discoverability)

2026-11-29、scout 2.8.0 で「Cloudflare Artifacts の 1 回の push の上限は？」を調べた。ドメインを指定した `scout search` では公式の制限表が先頭に出て、続く `scout fetch` で **64 MiB** と確認できた。サイト内検索 API の URL に同じ質問を入れて直接 `scout fetch` に渡すと、最初の検索結果に制限表と同じ値が含まれていた。[Cloudflare Artifacts の制限表](https://developers.cloudflare.com/artifacts/platform/limits/)

違いは検索先を見つける段階にあった。Cloudflare Docs のトップページを HTML で取得すると、検索先の `/.well-known/search?q={query}` とメソッド `GET` を読み取れた。同じページを通常の `scout fetch` で取得すると、どちらも出力から消えた。URL さえ分かれば既存の `fetch` で検索できるので、Issue では、サイトが案内する検索先とメソッドを取得結果に残すことを提案した。今回試したのは 1 問で、検索精度や速度の差は未検証。[再現手順と完了条件（scout #575）](https://github.com/thkt/scout/issues/575)
