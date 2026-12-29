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
- `f.u.c.k` のような区切り文字や、ゼロ幅文字などの不可視文字による回避に対応（leetspeak・文字の連打・同形文字はオプション）
- カテゴリと深刻度による絞り込み
- 許可リストと独自NGワードの追加
- 伏せ字化
- 外部依存なし、`Sendable`

## 対応言語

| 言語 | `NgwordLocale` | コード | 登録語数 |
|---|---|---|---|
| 日本語 | `.japanese` | `ja` | 224 |
| 英語 | `.english` | `en` | 213 |
| 簡体字中国語 | `.simplifiedChinese` | `zh-Hans` | 148 |
| 繁体字中国語 | `.traditionalChinese` | `zh-Hant` | 141 |
| 韓国語 | `.korean` | `ko` | 144 |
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
filter.sanitized("f.u.c.k")                 // "*******"
```

`contains` / `validate` が検出した箇所を、同じオプションと許可リストで伏せます。元の1文字につき `mask` を1つ置き、一致の途中にある区切り文字や不可視文字も伏せます。

### 端末の言語に合わせる

```swift
let filter = NgwordFilter(locales: NgwordLocale.preferred())
```

端末の優先言語のうち対応しているものを使います。1つもなければ英語になります。中国語は `Hans` / `Hant` の指定があればそれを優先し、なければ地域（`TW` / `HK` / `MO` は繁体字）で判定します。

### 独自のNGワードを追加する

```swift
let filter = NgwordFilter(
    locales: [.japanese],
    additionalWords: ["禁止したい語"]
)
```

追加した語の深刻度は常に `.high`、カテゴリは `.insult` です。辞書と同じ語を指定した場合も追加した語が優先され、`minimumSeverity` と `categories` の絞り込みは受けません。

## 設定

### プリセット

| プリセット | 内容 |
|---|---|
| `.default` | 部分一致＋表記ゆれの正規化 |
| `.strict` | `.default` ＋ leetspeak 変換＋連続文字の許容＋同形文字の変換 |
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
options.foldKanaType       = true        // ころす == コロス、ニガー == にがあ
options.ignoreDiacritics   = true        // shít == shit
options.ignoreSeparators   = true        // f.u.c.k == fuck
options.normalizeLeetspeak = false       // sh1t == shit
options.collapseRepeats    = false       // fuuuck == fuck
options.foldHomoglyphs     = false       // キリル文字の с を使った fuсk == fuck
options.minimumSeverity    = .low        // .low / .medium / .high
options.categories         = nil         // nil は全カテゴリ
```

- `foldKanaType` は、ひらがなとカタカナを同一視し、長音 `ー` を直前のかなの母音として読みます（`ヌード` は `ぬうど` にも一致します）。
- ゼロ幅文字や制御文字などの不可視文字は、設定にかかわらず無視します（改行やタブは区切りとして扱います）。
- `normalizeLeetspeak` では、記号を区切りとみなす場合と文字とみなす場合の両方を調べます（`fuck!` も `sh!t` も一致します）。
- `collapseRepeats` は、辞書の語より多く繰り返された文字を許容します。少ない場合は一致しないため、`xx` が `xxx` に一致することはありません。
- 正規化すると同じになる語は1件にまとめ、深刻度が最も高いものを採用します。

## 誤検出への対処

部分一致では、無害な語の一部がNGワードに一致することがあります。その語を `allowlist` に指定してください。

```swift
let filter = NgwordFilter(locales: [.english], allowlist: ["Scunthorpe"])
filter.contains("Scunthorpe")        // false
filter.contains("Scunthorpe cunt")   // true（後ろの cunt）
```

許可した語の中に完全に収まる一致だけを除外します。たとえば `push` を許可しても、`pushit` の `shit` は検出します。`.exact` と `.wholeWord` では、入力全体または単語が許可した語と一致する場合に除外します。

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
- `.strict` は記号や数字も文字として扱うため、無害な語に一致しやすくなります。許可リストと併用してください。
- `collapseRepeats` を有効にすると、許可した語も文字の繰り返しを許容します（`xx` を許可すると `xxx` も除外されます）。
- `.exact` / `.wholeWord` で leetspeak を使う場合、区切りの記号と文字代わりの記号が混在した入力（`$h!t!` など）は一致しません。
- 記号を含む追加語は、記号が区切りとして除かれます（`C++` は `c` になります）。そのまま扱うには `ignoreSeparators = false` にしてください。
- `.wholeWord` では、空白を含む語句（`fils de pute` など）は一致しません。語の途中を区切った入力（`f.u.c.k`、`f!u!c!k` など）も一致しません。
- 伏せ字にした結果を再び判定すると、検出される場合があります（`f shit uck` → `f **** uck`）。入力を拒否する用途には `contains` / `validate` を使ってください。
- 誤検出を避けるため、短くて一般の語に多く含まれる語は単体では登録していません（例: 英語の `ass`・`kill` は `class`・`skill` に、日本語の `しる`・`かす` は `はしる`・`かすみ` に、フランス語の `con`・`cul` は `contact`・`culture` に一致するためです）。`asshole` や `killyourself` などの長い語は検出します。必要な場合は `additionalWords` で追加してください（空白で区切る言語では `.wholeWord` との併用を推奨します）。
- 空白を無視するため、単語の区切りをまたいで一致することがあります（例: `la mer de` は `merde` に一致）。避けたい場合は `ignoreSeparators = false` にしてください。
- 語句は単語の途中からでも一致します（例: `skill you` は `kill you` に、`grape you` は `rape you` に一致）。必要に応じて、語句全体を許可リストに追加してください。
- フランス語の `salope` は `salopette` にも一致します。必要に応じて許可リストに追加してください。

## クレジット

フランス語辞書の一部は、[List of Dirty, Naughty, Obscene, and Otherwise Bad Words](https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words)（© Shutterstock, Inc.、[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)）をもとにしています。語の取捨選択と追加、カテゴリと深刻度の付与を行っています。
