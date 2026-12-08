# ⌘英かな (cmd-eikana) - Intel Mac対応版

![Platform](https://img.shields.io/badge/platform-macOS%2013.0%2B%20%28Intel%29-blue)
![License](https://img.shields.io/badge/license-MIT-green)

[⌘英かな](https://eikana.dominion525.com/)（[dominion525/cmd-eikana](https://github.com/dominion525/cmd-eikana)、Apple Silicon 専用）を、Intel Mac で動くようにしたものです。

（※ Macbook Air 2020 Intel版、Sequoiaなどで動作確認しました）


- Intel 対応版の作者: Exis（ https://beta-japan.com/exis/ ）
- 公式版ではありません。この版についての問い合わせは、公式ではなく Exis へお願いします。

左右のコマンドキーを単体で押した時に英数/かなを切り替えるアプリです。
設定をいじることでキーリマップアプリとしても利用できます。


---
# DMG Download DMGファイルをダウンロード：

[Download eikana.dmg](https://github.com/exis9/cmd-eikana/releases/download/intel-v2.6.0/cmd-eikana-v2.6.0-x86_64.dmg)

---

## Intel 対応版について

### 動作環境
- macOS 13.0 (Ventura) 以降の Intel Mac。Sequoiaも対応
- Apple Silicon Mac では [公式版](https://github.com/dominion525/cmd-eikana/releases) を使ってください

### 公式版との違い
- Intel (x86_64) 向けにビルドしています。機能は同じ版の公式版と同じです
- アプリ内アップデートは止めてあります（公式の更新は Apple Silicon 専用で、入れると Intel Mac では起動できなくなるため）
- Apple の公証を受けていません（ad hoc 署名）。初回だけ下の手順で開く必要があります

## ダウンロード

[Releases](https://github.com/exis9/cmd-eikana/releases) から `cmd-eikana-v<版>-x86_64.dmg` をダウンロードしてください。

新しい Intel 対応版も同じページで公開します。

## 使い方（初回起動時）

### 1. インストール

DMG を開き、「⌘英かな」を「Applications」フォルダへドラッグします。

### 2. アプリを開く

Apple の公証を受けていないため、初回は警告が出て開けません。次の手順で開いてください。2 回目からは普通にダブルクリックで開けます。

- **macOS 15 (Sequoia) 以降**: ダブルクリック →「完了」→ システム設定 →「プライバシーとセキュリティ」の下の方にある「このまま開く」→ もう一度「このまま開く」→ パスワードを入力
- **macOS 13 (Ventura) / 14 (Sonoma)**: control キーを押しながらクリック →「開く」→ 確認で「開く」

### 3. アクセシビリティと入力監視の許可

システム設定 →「プライバシーとセキュリティ」の「アクセシビリティ」と「入力監視」で、⌘英かな をオンにします。
2 つともオンになると数秒で使えるようになります。切り替わらないときは、メニューバーの「⌘」→「Restart」を選んでください。

## オリジナル版からの移行

オリジナル版（iMasanari/cmd-eikana）から移行する場合、Bundle IDが異なるためアクセシビリティの設定が競合することがあります。

1. オリジナル版の⌘英かなを終了
2. システム設定 →「プライバシーとセキュリティ」→「アクセシビリティ」を開く
3. 古い⌘英かなのエントリを削除（-ボタン）
4. 本版を起動し、新しくアクセシビリティを許可

## 終了方法

右上のステータスバーにある「⌘」アイコンを開き、「Quit」を選びます。

## アンインストール方法

⌘英かな.appをゴミ箱に入れてください。
また、設定ファイルが`~/Library/Preferences/io.github.dominion525.cmd-eikana.plist`にあります。
綺麗さっぱり消したいという場合はこちらもゴミ箱に入れてください。

## ビルド方法（Intel 対応版）

Xcode は要りません。Command Line Tools だけでビルドできます。

```bash
./build-intel.sh              # build/intel/⌘英かな.app を作る
./Scripts/make-dmg-intel.sh   # build/cmd-eikana-v<版>-x86_64.dmg を作る（brew install create-dmg が必要）
```

`Main.storyboard` などのコンパイルには Xcode が要るため、`build-intel.sh` は同じ版の公式リリースからコンパイル済みのリソースと Sparkle.framework（もともと Universal）を取り出し、本体とヘルパーの実行ファイルだけを x86_64 でビルドして差し替えます。
ad hoc 署名なので、ビルドし直すたびにアクセシビリティと入力監視の許可を付け直す必要があります。

公式版（Apple Silicon）のビルド方法は [dominion525/cmd-eikana](https://github.com/dominion525/cmd-eikana) を見てください。

## Credits

- Original Author: [iMasanari](https://github.com/iMasanari)
- Apple Silicon Fork: [dominion525](https://github.com/dominion525)
- Intel 対応版: Exis（https://beta-japan.com/exis/）

## ライセンス

MIT License - Copyright (c) 2016 iMasanari
