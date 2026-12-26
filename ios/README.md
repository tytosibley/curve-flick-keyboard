# CurveFlick iOS（v0.6.0）

Macなしで **GitHub Actions（macOSランナー）** を使って `.ipa` をビルドし、Windowsから **Sideloadly / AltStore** でiPhoneに入れるためのプロジェクトです。

## 含まれているもの

- `project.yml` — XcodeGen設定（`CurveFlickApp` + `CurveFlickKeyboard` 拡張）
- `Shared/` — キー定義・レイアウト設定・App Group保存・`AzooKeyKanaKanjiConverter` 変換エンジン・変換候補バー
- `CurveFlickApp/` — ホストアプリ（キー入替／列幅／行幅／全体の高さ／左右反転／JSONコピー・貼付／テスト入力）
- `CurveFlickKeyboard/` — iOSカスタムキーボード拡張（確定2マス結合・🖐で列1/5入替・フリック入力）

## ビルド手順（Mac不要）

1. `H:\AI-workspace\tools\curve-flick-keyboard\` フォルダの中身を自分の **GitHubリポジトリ** に push する（`.github/workflows/build-ios.yml` が含まれていること）。
2. GitHubの **Actions** タブで `Build iOS IPA (Unsigned)` を実行する（pushでも自動実行）。
3. 完了したら Artifacts から `CurveFlick-v0.4.0-unsigned-ipa` をダウンロードして解凍する。
4. Windowsで **Sideloadly** または **AltStore** を使って `.ipa` をiPhoneにインストールする。
5. iPhoneの **設定 → 一般 → キーボード → キーボード → 新しいキーボードを追加 → CurveFlick** を追加する。

## 注意点

- サイドロード時、App Group のID（`group.com.evac.curveflick`）は署名ツール側でチームID付きのIDに自動リマップされる場合があります。もしホストアプリとキーボード間で設定が共有されない場合は、Sideloadly/AltStoreのID設定または `LayoutStore.appGroupID` を自分のチーム環境に合わせて揃えてください。
- `AzooKeyKanaKanjiConverter`（`v0.11.2`・デフォルト辞書＆絵文字辞書込み）を組み込んだオフライン日本語かな漢字変換・学習履歴保存に対応しています。
- 未確定文字がない状態で空白キーを長押しすると、左右ドラッグでカーソル移動ができます。
- 無料Apple IDでのサイドロードは7日ごとの再署名が必要です（AltStoreなら同一Wi-Fi経由で更新しやすいです）。
