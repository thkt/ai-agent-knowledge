# scout の受信上限の判定は Kani で検証でき、Anneal はクロージャの取り込みで止まった

## TL;DR

- scout の `chunk_fits` は既存の Kani で検証を続ける。上限ちょうどの受信を拒否するように比較を 1 文字変えると、既存の検査が失敗した。
- Anneal 0.2.0-alpha.18 は元の関数も変更した関数も `is_some_and` に渡すクロージャで止まった。Kani で元の関数との等価性を確かめた別の書き方 2 通りは取り込めた。
- 2026-12-13 に gpt-6.3-astra で検証した。Anneal で試したのは Rust の中間表現（MIR）の取り込みまで。Lean での証明と検証時間の比較はしていない。

## 結論

この関数では、Anneal に取り込むためだけに本番コードを書き換えない。既存の検査は本番の関数を直接呼び、受信量の合計が上限以内のときだけ許可することを、整数の加算があふれる場合も含めて確かめられる。

## 採用した理由

[本番の関数](https://github.com/thkt/scout/blob/bb1f1918105cd8976ed70bf46e5c2abd09cdc369/src/body_limit/chunk.rs)は、受信済みのバイト数と次に届くバイト数を `usize` で足す。加算できなければ拒否し、できれば合計を上限と比べる。[既存の Kani の検査](https://github.com/thkt/scout/blob/bb1f1918105cd8976ed70bf46e5c2abd09cdc369/verification/body_chunk.rs)は、それぞれの値を先に `u128` に広げてから足す。64 ビットの `usize` 二つの和を表せるため、実装とは違う計算で正解を求められる。

たとえば上限 8、受信済み 3、次の受信量 5 なら、合計は上限ちょうどなので許可する。比較を `<=` から `<` に変えたコピーでは拒否した。Kani はこの変更を検出した。Anneal は比較の正しさを調べる前に、両方で同じ理由を返した。

## 却下した案

| 案 | 却下した理由 |
| --- | --- |
| `is_some_and` を `match` に変える | 同じ `checked_add` を使ったまま取り込めたが、既存の検査に何を追加できるかは未確認 |
| 本番の加算も `u128` に広げる | 取り込めたが、既存の検査で正解を求める式と実装が同じになる |

## 検証

| 項目 | 内容 |
| --- | --- |
| 検証日 | 2026-12-13 |
| モデル | gpt-6.3-astra |
| 対象 | [scout の bb1f191](https://github.com/thkt/scout/tree/bb1f1918105cd8976ed70bf46e5c2abd09cdc369)。関数だけをコピーし、HTTP の読み取り処理は含めなかった |
| Kani | 0.68.0、CBMC 6.11.0、macOS arm64 |
| Anneal | [0.2.0-alpha.18](https://github.com/google/anneal/releases/tag/anneal-v0.2.0-alpha.18) の `anneal-rustc-capture`。Docker の Debian bookworm-slim、QEMU、対象は `x86_64-unknown-linux-gnu` |
| 範囲 | [Anneal の仕組み](../sources/google-anneal.md)のうち、関数を選んで Lean の入力を生成する段階まで。仕様と証明は与えていない |

### 再現手順

1. 空の作業ディレクトリに `original` を作る。上の固定版の `src/body_limit/chunk.rs` と `verification/body_chunk.rs` を同じ相対パスで置く。`original/src/lib.rs` に `pub mod body_limit { pub mod chunk; }` と書く。
2. `original` を 3 組コピーする。`mutant` では比較を `<` にする。`matchcase` と `plain` では関数本体の式だけを次の表のとおり変える。
3. `original`、`mutant`、`original` の順に、各ディレクトリで `kani verification/body_chunk.rs --output-format terse` を実行する。
4. 4 組を置いた親ディレクトリで、下のコードを `compare.rs` に保存し、`kani compare.rs --output-format terse` を実行する。

| ディレクトリ | 関数本体の式 |
| --- | --- |
| matchcase | `match used.checked_add(chunk) { Some(total) => total <= cap, None => false }` |
| plain | `used as u128 + chunk as u128 <= cap as u128` |

```rust
#[path = "original/src/body_limit/chunk.rs"]
mod original;
#[path = "plain/src/body_limit/chunk.rs"]
mod plain;
#[path = "matchcase/src/body_limit/chunk.rs"]
mod matchcase;
#[kani::proof]
fn same_decision() {
    let (cap, used, chunk) = (kani::any(), kani::any(), kani::any());
    let expected = original::chunk_fits(cap, used, chunk);
    assert_eq!(matchcase::chunk_fits(cap, used, chunk), expected);
    assert_eq!(plain::chunk_fits(cap, used, chunk), expected);
}
```

### Anneal で取り込む手順

[公式の Linux 用アーカイブ](https://github.com/google/anneal/releases/tag/anneal-toolchain-f0489d845663-6f5c841a7b2cddad) の SHA-256 は `6f5c841a7b2cddada1d3663f88cf8001212da41b31d082b90ed6f9f8881e63b7`。照合後、`bin` と `rust` を `tools/` に展開する。環境の確認用に [cargo-anneal の配布物](https://crates.io/crates/cargo-anneal/0.2.0-alpha.18)の `assets/scalar/lib.rs` を `control/src/lib.rs` に置く。

今回の Mac では Docker の Rosetta を使うと、公式の `zero` も実行環境の検査で `tool_failed` になった。Debian bookworm arm64 の `qemu-user-static` に含まれる `qemu-x86_64-static` を `emu/` に置き、次の内容を親ディレクトリの `capture.sh` に保存する。

```sh
set -eu
export LD_LIBRARY_PATH=/tools/rust/lib
for variant in control original mutant matchcase plain; do
    cd "/work/$variant/src"
    root=body_limit::chunk::chunk_fits
    set -- --source-file "$PWD/lib.rs"
    if test "$variant" = control; then
        root=zero
    else
        set -- "$@" --source-file "$PWD/body_limit/chunk.rs"
    fi
    dest=$(mktemp -d /tmp/scout-XXXXXX)/capture
    echo "$variant"
    code=0
    /work/emu/qemu-x86_64-static /tools/bin/anneal-rustc-capture capture \
        --source-root "$PWD" --crate-root "$PWD/lib.rs" --crate-name probe \
        --crate-type lib --panic unwind --edition 2024 \
        --target x86_64-unknown-linux-gnu --out-dir "$dest" \
        --sysroot /tools/rust --select "$root" "$@" || code=$?
    echo "status=$code"
done
```

次のコマンドを親ディレクトリから実行する。各対象の JSON と終了コードを読む。最後のコマンドの成否だけでは、途中で取り込めなかった関数を見落とす。

```sh
docker run --rm --network none --platform linux/amd64 \
    -v "$PWD/tools:/tools:ro" -v "$PWD:/work:ro" \
    debian:bookworm-slim sh /work/capture.sh
```

### 結果

| 対象 | Kani で確かめたこと | Anneal の取り込み |
| --- | --- | --- |
| 公式の zero | 対象外 | captured |
| 元の関数 | 既存の検査で 10 件中失敗 0 件。再実行でも成功 | unsupported |
| 比較を変えた関数 | 10 件中 1 件失敗。上限以内かを比べる表明が落ちた | unsupported |
| matchcase | 元の関数と判定が一致 | captured |
| plain | 元の関数と判定が一致 | captured |

Kani の件数は検査項目の数で、入力例の数ではない。二つの書き換えをまとめて比べた検査は 12 件中失敗 0 件だった。元の関数の検証時間は初回約 0.044 秒、再実行約 0.056 秒。いずれも Kani が報告した検証部分だけの値である。

Anneal の `unsupported` はどちらも `is_some_and` にクロージャを渡す箇所を指した。比較を変えたことで失敗したとは言えない。`captured` は対象 1 関数の `capture.json` と `Captured.lean` が生成されたことを表す。上限の判定が正しいことまでは示さない。

## 見直す条件

Anneal がこのクロージャを取り込めるようになったら、元の関数と比較を変えた関数を同じ仕様で検証する。元の関数だけが証明を通るかを確認し、証明の記述量、実行時間、変更時に直す箇所を比べる。

## 採用後の記録

scout の実装と [CI の Kani 検査](https://github.com/thkt/scout/blob/bb1f1918105cd8976ed70bf46e5c2abd09cdc369/.github/workflows/contracts.yml#L34-L40)は変更していない。今回の観測は 1 関数と 1 種類の誤りに限る。
