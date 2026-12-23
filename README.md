# 自作 iPhone アプリ

| アプリ | 内容 | 場所 |
|---|---|---|
| コピペキーボード | コピー履歴と定型文をタップで貼り付ける | リポジトリ直下 |
| わが家ノート | レシートを撮って食費を分類・集計する | [`FamilyNote/`](FamilyNote/README.md) |

どちらも同じ手順・同じ AltStore の URL から入れられます。以下はコピペキーボードの説明を兼ねた導入手順です。

# コピペキーボード

コピーした文章の履歴（直近5件）と定型文を、タップで貼り付ける iPhone 用キーボードです。iOS 16 以上。

Mac も有料の開発者登録も使いません。GitHub Actions がアプリをビルドし、Windows の AltServer が無料の Apple ID で署名します。

## できること

- コピーした文章を新しい順に5件残す（アプリの設定で10件・20件に変更可）。画像は残しません
- タップで貼り付け
- 履歴のピンを押して定型文に登録。アプリからは手入力・編集・並べ替えも可能
- 空白・改行・削除キー、地球儀キー

文字を打つためのキーはありません。普段のキーボードと地球儀キーで切り替えて使います。

### iOS の制約

- **コピーを拾えるのは、このキーボードを表示している間だけです。** 開いていない間に3回コピーすると、最後の1件だけが残ります。続けて残したいときは、コピーするたびにこのキーボードを開いてください。
- パスワード欄など、iOS が他社製キーボードを禁止している場所では使えません。

## 入れ方（初回だけ）

### 1. Windows に AltServer を入れる

[AltStore 公式の手順](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows)が最新です。流れは次のとおりです。

1. [Microsoft Store の iTunes](https://apps.microsoft.com/detail/9pb2mz1zmb1s) を入れる
2. [AltServer](https://cdn.altstore.io/file/altstore/altinstaller.zip) を展開して `Setup.exe` を実行し、AltServer を「管理者として実行」する。プライベートネットワークへのアクセスは許可する
3. iPhone を USB でつなぎ、iTunes で「Wi-Fi 経由でこの iPhone と同期」をオンにする
4. タスクバー右下の AltServer アイコン →「Install AltStore」→ iPhone を選び、Apple ID を入力する
5. iPhone の「設定 → 一般 → VPN とデバイス管理」で自分の Apple ID を信頼する
6. iPhone の「設定 → プライバシーとセキュリティ → デベロッパモード」をオンにする

### 2. キーボードを入れる

1. iPhone の AltStore で「Sources」に次の URL を追加する

   ```
   https://github.com/marachan/repo/releases/latest/download/apps.json
   ```

2. 「コピペキーボード」をインストールする。**App Extension を残すか聞かれたら、必ず残す（Keep）を選ぶ。** 消すとキーボードが入りません

### 3. キーボードを有効にする

1. 「設定 → 一般 → キーボード → キーボード → 新しいキーボードを追加」で「コピペ」を選ぶ
2. 追加した「コピペ」を開き「フルアクセスを許可」をオンにする（クリップボードを読むために必要）
3. 「ペーストを許可」と何度も聞かれる場合は、「設定 → アプリ → コピペキーボード → ほかの App からペースト」を「許可」にする

## 7日の期限を自動で更新する

無料の署名は7日で切れます。更新には自分の Apple ID と iPhone への接続が必要なので、GitHub ではなく自宅の Windows が行います。

1. **AltServer を Windows と同時に起動する。** タスクバー右下の AltServer アイコンを押し、「Automatically Launch at Startup」にチェックを入れる
2. **iPhone で毎日の更新を予約する。** ショートカットアプリの「オートメーション → ＋ → 時刻」で、PC が動いている時間を「毎日」「すぐに実行」に設定し、AltStore の「Refresh All Apps」を選ぶ

更新が通る条件は、PC の電源が入っていて AltServer が動いていることと、iPhone が同じ Wi-Fi につながっていることです。毎日試すので、7日のうち1回でも条件がそろえば期限は延びます。

期限が切れても、AltServer につないで AltStore で更新すれば元に戻ります。アプリを削除すると履歴と定型文も消えるので、削除はしないでください。

## 改造する

既定ブランチに push すると、GitHub Actions が変更のあったアプリだけをテスト・ビルドし、[Releases](https://github.com/marachan/repo/releases) に新しい版を出します。AltStore に更新が表示されるので、そこから入れてください。公開リポジトリなので Actions は無料です。

| 場所 | 内容 |
|---|---|
| `Shared/KeyboardView.swift` | キーボードの見た目 |
| `Shared/ClipStore.swift` | 履歴と定型文の保存 |
| `Keyboard/` | クリップボードの取り込みと文字入力 |
| `App/` | 定型文の編集と設定の画面 |
| `scripts/build-ipa.sh` | 未署名 IPA の作成 |
| `scripts/apps.json` | 配布するアプリの一覧。アプリを増やすときはここに足す |

## データ

履歴と定型文は iPhone の中だけに保存されます。通信する処理はありません。
