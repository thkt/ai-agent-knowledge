# Addy Osmani の Agent Skills を開発のどこで使うか

2026-12-03 に、2026-11-24 の版の README、26 件の `skills/*/SKILL.md`、評価方法を照合した。以下の用途別の分類と手元で試す案は、この資料を読んで整理したもの。各スキルの効果は手元で測っていない。[対象版の README](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/README.md)

## TL;DR

- 要求整理では「本人の意図を聞く」「案を広げる」「合意を検証できる仕様にする」が別々の作業になっている。手元の scoping では、次に決めることに応じて必要な問いを選べる。
- 独立レビューには、守る条件と、それに反するかもしれない証拠も渡す。CI が通った変更では、テストや判定基準も同時に変わっていないかを見る。
- スキルの評価では、依頼から適切なスキルを選べるかと、起動後に成果物が改善したかを別々に測る。

## 困っている場面から引く

| 場面 | スキルの原文 | 何をするか |
| --- | --- | --- |
| 要求を決める | [interview-me](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/interview-me/SKILL.md) | 使う人や成功条件が曖昧なとき、一問ずつ仮説を添えて本人に確かめる。 |
| 要求を決める | [idea-refine](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/idea-refine/SKILL.md) | 目的が見えてきた段階で案を比べ、最小限の範囲、見送る案、その理由を残す。 |
| 要求を決める | [spec-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/spec-driven-development/SKILL.md) | 検証できる能力ごとに仕様を分ける。出荷後に要求が変わったら、現在と変更後の振る舞いを差分として書く。 |
| 要求を決める | [planning-and-task-breakdown](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/planning-and-task-breakdown/SKILL.md) | 仕様を依存順に並べ、単独で動作を確かめられる単位に切る。 |
| 前提を確かめる | [source-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/source-driven-development/SKILL.md) | 依存ライブラリの版を特定し、その版の公式資料に実装の根拠を求める。 |
| 前提を確かめる | [doubt-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/doubt-driven-development/SKILL.md) | 誤ると困る主張を一つ取り出し、別の読み手が証拠から反例を探せる形にする。 |
| 前提を確かめる | [constraint-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/constraint-driven-development/SKILL.md) | 既存の検査と基準を調べ、守る下限を決める。変更時には基準を緩めた差分も確認する。 |
| 作業を引き継ぐ | [using-agent-skills](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/using-agent-skills/SKILL.md) | 依頼に応じて使うスキルを選ぶ入口。前提を明らかにし、指示が食い違えば解消してから進む。 |
| 作業を引き継ぐ | [context-engineering](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/context-engineering/SKILL.md) | 作業の区切りで合意、未完了の作業、作業ツリーの状態、検証コマンドと結果を残す。 |
| 作業を引き継ぐ | [documentation-and-adrs](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/documentation-and-adrs/SKILL.md) | 設計判断と却下した選択肢を既存の書式に記録し、文書の記述が実装と一致するか確かめる。 |
| 実装・変更 | [incremental-implementation](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/incremental-implementation/SKILL.md) | 利用者が試せる機能、境界の契約、失敗時の影響のうち、先に確かめたいものに合わせて実装を分ける。 |
| 実装・変更 | [api-and-interface-design](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/api-and-interface-design/SKILL.md) | 呼び出し側から見える入出力、エラー、再試行の契約を実装前に決める。 |
| 実装・変更 | [frontend-ui-engineering](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/frontend-ui-engineering/SKILL.md) | 既存画面や見本を参照し、通常時に加えて空の状態、失敗時、キーボード操作も設計する。 |
| 実装・変更 | [code-simplification](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/code-simplification/SKILL.md) | 既存の分岐がある理由を調べ、変更範囲の振る舞いを保ちながら読みやすくする。 |
| 実装・変更 | [deprecation-and-migration](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/deprecation-and-migration/SKILL.md) | 旧版の利用者が移行できる順序を決め、旧経路を廃止できる条件を確かめる。 |
| 検証・レビュー | [test-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/test-driven-development/SKILL.md) | 期待する振る舞いをテストに書き、意図した理由で失敗するのを見てから実装する。 |
| 検証・レビュー | [debugging-and-error-recovery](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/debugging-and-error-recovery/SKILL.md) | 症状を再現し、壊れる箇所と最小の入力を絞り、修正後は元の操作でも確かめる。 |
| 検証・レビュー | [code-review-and-quality](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/code-review-and-quality/SKILL.md) | テストを先に読み、正しさ、読みやすさ、設計、安全性、性能を調べる。指摘には重要度を付ける。 |
| 検証・レビュー | [browser-testing-with-devtools](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/browser-testing-with-devtools/SKILL.md) | 実ブラウザで操作を再現し、画面・DOM・通信・コンソールのどこに異常が現れるかを調べる。 |
| 検証・レビュー | [accessibility-engineering](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/accessibility-engineering/SKILL.md) | 自動監査で候補を絞り、キーボードやスクリーンリーダーで実際の操作を確かめる。 |
| 検証・レビュー | [performance-optimization](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/performance-optimization/SKILL.md) | 変更前後を同じ条件で複数回測り、改善幅が実行ごとのばらつきを超えるかで採否を決める。 |
| 検証・レビュー | [security-and-hardening](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/security-and-hardening/SKILL.md) | 信頼の境界と守る対象を定め、入力、認可、依存関係など変更に関係する対策を確かめる。 |
| 配布・運用 | [git-workflow-and-versioning](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/git-workflow-and-versioning/SKILL.md) | 単独で意味が通るコミットに分け、リリースの版をタグで特定できるようにする。 |
| 配布・運用 | [ci-cd-and-automation](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/ci-cd-and-automation/SKILL.md) | 検査をパイプラインに組み込み、失敗した工程と出力を修正する側に返す。 |
| 配布・運用 | [observability-and-instrumentation](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/observability-and-instrumentation/SKILL.md) | 運用中に答えたい問いごとに観測手段を選び、実際に異常を起こしてログや通知の届き先まで確かめる。 |
| 配布・運用 | [shipping-and-launch](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/shipping-and-launch/SKILL.md) | 段階的に公開し、どの観測値で続行・停止・切り戻しを決めるかを公開前に合意する。 |

## 手元の開発で試すなら

**独立レビューは両方の手順にある。** scoping は、要求を整理しても矛盾か偏りが残る場合に、この作業に関わっていない agent に評価を頼む。implement は自己レビューと独立レビューの両方を実行する。独立レビュー担当は Issue、差分、未追跡ファイルに加えて、変更箇所の呼び出し元と呼び出し先も読む。修正後は実装者の返答も検証する。これは手元の `skills/scoping/SKILL.md` と `skills/implement/scripts/{prompts,rounds}.ts` で確認した。上流の手順と照らしても、レビューを追加する根拠は見つからなかった。実際に見落とした案件があれば、その時点の Issue と差分から問題を発見できたかを調べるとよい。[doubt-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/doubt-driven-development/SKILL.md#step-2-extract--smallest-reviewable-unit)

**CI の成功を支えた条件も差分で読む。** 実装と検査を同じ PR で変えたときに使う。原文が挙げる例は、しきい値の引き下げ、テストのスキップ、アサーションの削除、検査対象からの除外。テストの更新が必要な変更もあるので、レビューで問うのは「この変更後も、以前検出できた不具合を捕まえられるか」。古い不具合を一つ戻すと確かめやすい。手元で試した変異による設計の検証ともつながる。[constraint-driven-development](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/skills/constraint-driven-development/SKILL.md#step-6-guard-the-bar-itself)・[手元の変異による検証](../knowledge/check-design-coupling-with-mutations.md)

**スキルの入口と本文を別々に評価する。** 原文の評価は、ファイル構造、依頼とスキル説明の語の近さ、実際のエージェントの振る舞いの三段階。語の近さは CI で再現できるが、モデルが実際にどれを選ぶかは測れない。手元なら「この Issue の完了条件を詰めて」と「この合意済み Issue を実装して」を対にし、まず scoping と implement を選び分けられるかを見る。その後で、作られた Issue の完了条件を検証できるかを調べる。どちらで失敗したかによって、説明文を直すか本文を直すかが変わる。[上流の評価方法](https://github.com/addyosmani/agent-skills/blob/e997ac5b9a74eab332d5e9793bb38a38c8cfdd74/evals/README.md)・[手元のスキル評価の記録](skill-evals-makarevych.md)

## 手元の方針と適用条件

`interview-me` は意図の理解度を百分率で申告させる。手元の scoping は、次の判断を変える不明点が残るかを問う。仮説を添えて本人に聞く手順はすでにあり、百分率を加える理由は今回の照合では見つからなかった。

`deprecation-and-migration` の段階移行は、古い契約を使う人や保存済みデータがあるときに役立つ。自分だけが使い、本番データもないリポジトリでは、手元の方針に従って古い形を同じ変更で消せる。対象の利用者とデータを確かめてから手順を選ぶ。

同じ結果を照合するには、上記 README と同じコミットで `skills/*/SKILL.md` を列挙し、各本文の手順・適用条件を表と見比べる。評価の三段階は同じ版の `evals/README.md` で確認できる。今回の整理は文書の照合までで、スキルの起動や評価の再実行はしていない。
