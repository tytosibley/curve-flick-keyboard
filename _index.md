---
`index` `作成物` `進行中` `キーボード`
---

- このフォルダは、iPhone片手持ち向けのシンプル・グリッド型カスタムフリックキーボード（Webプロトタイプ＋iOSネイティブプロジェクト）のフォルダです。
- `_index.md`を編集する場合の規則は`AGENTS.md`を参照してください。

---

- `_index.md`: indexファイル [index]
- `index.html`: Web版メインUI（入力／調整：キー入替・列幅・行幅・全体の高さ、v0.7.0） [作成物] [進行中]
- `style.css`: iOSダークモード準拠のCSS Gridスタイル [作成物] [進行中]
- `presets.js`: 5×4グリッド配列・フリック文字マップ・プリセット（v0.7.0） [作成物] [進行中]
- `app.js`: フリック入力判定、確定2マス結合、列1/5入替、ドラッグ＆タップ入替ロジック（v0.7.0） [作成物] [進行中]
- `manifest.json`: iPhoneホーム画面追加（PWA）用マニフェスト [作成物] [進行中]
- `ios/`: SwiftUI + Keyboard Extension + AzooKeyかな漢字変換・学習・カーソル移動・内蔵調整UI + XcodeGen（`project.yml`）一式（v0.7.0） [作成物] [進行中]
- `.github/workflows/build-ios.yml`: GitHub Actions（macOSランナー）で未署名 `.ipa` をビルドするワークフロー [作成物] [進行中]
- `codemagic.yaml`: Codemagic（Mac mini M2）で未署名 `.ipa` をビルドする設定（v0.7.0） [作成物] [進行中]
- `voronoi.js`: v0.1.0で使用していた加重ボロノイ計算エンジン（現在は未使用、保管用） [旧版]
