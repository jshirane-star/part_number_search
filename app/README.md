# 金具の品番検索(Android アプリ / Flutter)

リポジトリ直下の Web 版(`index.html`)と同じ検索を、Android のスマホ・タブレット用アプリにしたものです。
インターネットにつながらない場所でも使えます。

## できること

- **品番で探す**: `GKC 1005 9` / `1005` / `1004 -0204` など一部だけでも探せる。全角・半角、大文字・小文字は区別しない。サイズ `9` で 9AAA なども出る
- **ボタンで絞る**: ホース内径、タイプ、おねじ/めねじ・ネジ規格(タイプがネジのとき)、ネジの大きさ(ネジ規格を選んだとき)、シート面(空欄は「その他」)、方向、角度(エルボのとき)、接頭辞
- **寸法で絞る**: HEX、L ほか全11列を「○mm以上〜○mm以下」で
- ボタンには選んだときの件数が出る。候補は50件まで表示。品番を押すと詳細
- **並べ替え**: 一致順・品番・ホース内径・寸法を選び、昇順/降順を切り替える。空欄の品番は最後
- **画面の幅で形が変わる**: タブレット(横幅840dp以上)は条件が左に並ぶ。スマホは下の「条件で絞る」から開く
- **品番表の読み込み**: 右上のボタンで `金具品番確認済_1.xlsx` を選ぶ。読み込んだデータは端末に保存され、次に開いたときも使える。メニューの「サンプルに戻す」で消せる

最初は**サンプルデータ(81品番、実在しない品番)**が入っています。

## APK の入手

`app/` を変更して push すると、GitHub Actions(`.github/workflows/android-apk.yml`)が
テストと APK のビルドを行います。Actions の実行結果の「Artifacts」から `kanagu-search-apk` をダウンロードし、
中の `app-release.apk` を端末に入れてください(端末側で「提供元不明のアプリ」のインストールを許可する必要があります)。

※ 今の APK はデバッグ用の鍵で署名しています。Google Play で配る場合は、本番用の鍵と
`android/app/build.gradle.kts` の `applicationId`(今は `com.example.kanagu_search`)の変更が必要です。

## 手元でビルドする場合

```bash
cd app
flutter pub get
flutter test
flutter build apk --release
```

Flutter 3.50.3 と Android SDK が必要です。

## ファイル

| ファイル | 内容 |
|---|---|
| `lib/models.dart` | 金具・形状のデータ、品番の読み方、絞り込みの計算 |
| `lib/importer.dart` | 品番表(xlsx)の読み込み |
| `lib/sample_data.dart` | サンプルデータ |
| `lib/storage.dart` | 端末への保存 |
| `lib/search_page.dart` | 検索画面 |
| `lib/filter_panel.dart` | 絞り込み条件 |
| `lib/detail_page.dart` | 詳細画面 |
| `test/` | 検索・取り込み・画面のテスト |
