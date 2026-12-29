# OCNgword

多言語対応の **NGワード（禁止ニックネーム・不適切表現）フィルタ** です。Swift Package Manager で導入できます。

- [特徴](#特徴)
- [対応言語](#対応言語)
- [動作要件](#動作要件)
- [インストール](#インストール)
- [使い方](#使い方)
- [設定](#設定)
- [誤検出への対処](#誤検出への対処)
- [辞書](#辞書)
- [制限事項](#制限事項)
- [クレジット](#クレジット)

## 特徴

- 完全一致・単語一致・部分一致の3つの判定方式
- 全角/半角、ひらがな/カタカナ、大文字/小文字、アクセント記号の表記ゆれを吸収
- `f.u.c.k` のような区切り文字による回避に対応（leetspeak と文字の連打はオプション）
- カテゴリと深刻度による絞り込み
- 許可リストと独自NGワードの追加
- 伏せ字化
- 外部依存なし、`Sendable`

## 対応言語

| 言語 | `NgwordLocale` | コード | 登録語数 |
|---|---|---|---|
| 日本語 | `.japanese` | `ja` | 253 |
| 英語 | `.english` | `en` | 233 |
| 簡体字中国語 | `.simplifiedChinese` | `zh-Hans` | 154 |
| 繁体字中国語 | `.traditionalChinese` | `zh-Hant` | 148 |
| 韓国語 | `.korean` | `ko` | 154 |
| フランス語 | `.french` | `fr` | 94 |

登録語数は辞書ファイル内の件数です。正規化すると同じになる語は、読み込み時に1件にまとめられます。

## 動作要件

- Swift 5.9 以降
- iOS 13 / macOS 10.15 / tvOS 13 / watchOS 6 以降

## インストール

`Package.swift` に追加します。

```swift
dependencies: [
    .package(url: "https://github.com/osyou84/OCNgword.git", from: "0.0.1")
],
targets: [
    .target(name: "YourApp", dependencies: ["OCNgword"])
]
```

フランス語辞書は `0.0.1` より後のリリースから利用できます。

Xcode の場合は **File > Add Package Dependencies…** に上記のURLを入力してください。

## 使い方

### 基本

```swift
import OCNgword

// 使う言語だけを指定する（省略すると全言語）
let filter = NgwordFilter(locales: [.japanese, .english])

filter.isAcceptable("ふつうのなまえ")   // true
filter.isAcceptable("ばか")            // false
filter.contains("what the fuck")      // true
```

### 検出内容を調べる

```swift
let result = filter.validate("you idiot")

result.isValid            // false
result.matches            // 一致した語・カテゴリ・深刻度・言語
result.highestSeverity    // .low
```

最初の1件だけが必要な場合は `firstMatch(in:)` を使います。

### 伏せ字にする

```swift
filter.sanitized("you idiot")               // "you *****"
filter.sanitized("you idiot", mask: "●")    // "you ●●●●●"
```

### 端末の言語に合わせる

```swift
let filter = NgwordFilter(locales: NgwordLocale.preferred())
```

端末の優先言語のうち対応しているものを使います。1つもなければ英語になります。

### 独自のNGワードを追加する

```swift
let filter = NgwordFilter(
    locales: [.japanese],
    additionalWords: ["禁止したい語"]
)
```

追加した語の深刻度は `.high`、カテゴリは `.insult` です。

## 設定

### プリセット

| プリセット | 内容 |
|---|---|
| `.default` | 部分一致＋表記ゆれの正規化 |
| `.strict` | `.default` ＋ leetspeak 変換＋連続文字の圧縮 |
| `.lenient` | 単語一致。深刻度 `.medium` 以上のみ |
| `.exactMatch` | 入力全体がNGワードと一致した場合のみ |

```swift
let filter = NgwordFilter(locales: [.japanese], options: .exactMatch)
```

### 個別のオプション

```swift
var options = NgwordOptions.default
options.matchingMode       = .contains   // .exact / .wholeWord / .contains
options.caseInsensitive    = true        // Fuck == fuck
options.normalizeWidth     = true        // ＦＵＣＫ == FUCK、ｶｽ == カス
options.foldKanaType       = true        // ころす == コロス
options.ignoreDiacritics   = true        // shít == shit
options.ignoreSeparators   = true        // f.u.c.k == fuck
options.normalizeLeetspeak = false       // sh1t == shit
options.collapseRepeats    = false       // fuuuck == fuck
options.minimumSeverity    = .low        // .low / .medium / .high
options.categories         = nil         // nil は全カテゴリ
```

## 誤検出への対処

部分一致では、無害な語の一部がNGワードに一致することがあります。その語を `allowlist` に指定してください。

```swift
let filter = NgwordFilter(locales: [.english], allowlist: ["Scunthorpe"])
filter.contains("Scunthorpe")   // false
```

## 辞書

辞書は `Sources/OCNgword/Resources/ngwords-<コード>.json` にあります。

```json
{
  "locale": "en",
  "version": 1,
  "groups": [
    { "category": "profanity", "severity": 1, "words": ["..."] }
  ]
}
```

| カテゴリ | 内容 |
|---|---|
| `profanity` | 下品な言葉 |
| `insult` | 侮辱 |
| `sexual` | 性的表現 |
| `discrimination` | 差別表現 |
| `violence` | 暴力・脅迫・自傷 |
| `illegal` | 違法行為・薬物 |

深刻度は `0`（low）、`1`（medium）、`2`（high）です。

語の追加はJSONの編集だけで済みます。言語を追加する場合は、JSONを置いたうえで `NgwordLocale` に `case` と `resolve(languageCode:)` の分岐を追加してください。

## 制限事項

- すべての不適切表現は網羅できません。公開の投稿機能では、通報や目視確認と併用してください。
- `locales` を省略すると全言語で判定するため、他言語の語による誤検出が増えます。必要な言語の指定を推奨します。
- `.strict` は辞書側の連続文字も圧縮します（例: `ass` → `as`）。無害な語に一致しやすくなります。
- `.wholeWord` では、空白を含む語句（`fils de pute` など）は一致しません。
- 区切り文字や leetspeak で回避された語は、`sanitized` で伏せられないことがあります。入力を拒否する用途には `contains` / `validate` を使ってください。
- フランス語は誤検出を避けるため、`con`・`cul`・`pute`・`bite` などの短い語を単体では登録していません（`contact`・`culture`・`computer` などに一致するためです）。必要な場合は `additionalWords` と `.wholeWord` を組み合わせてください。
- 空白を無視するため、単語の区切りをまたいで一致することがあります（例: `la mer de` は `merde` に一致）。避けたい場合は `ignoreSeparators = false` にしてください。
- フランス語の `salope` は `salopette` にも一致します。必要に応じて許可リストに追加してください。

## クレジット

フランス語辞書の一部は、[List of Dirty, Naughty, Obscene, and Otherwise Bad Words](https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words)（© Shutterstock, Inc.、[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)）をもとにしています。語の取捨選択と追加、カテゴリと深刻度の付与を行っています。
