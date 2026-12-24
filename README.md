# docker-minecraft-spigot-server

授業用 Minecraft サーバー (Paper) の Docker イメージです。
[njhsbot_bolt](https://github.com/Outakyoutou/njhsbot_bolt) が授業の開始時に `ghcr.io/outakyoutou/njhs-server` を起動します。

利用には [Minecraft EULA](https://account.mojang.com/documents/minecraft_eula) への同意が必要です。

## イメージの公開手順

`master` にマージすると、ビルド、起動テスト、公開まで自動で行われます。次に始まる授業から新しいイメージが使われます。

1. 変更を Pull Request にする。ビルドと起動テストが自動で走る。
2. 緑になったら `master` にマージする。
3. [Actions の「サーバーイメージ」](https://github.com/Outakyoutou/docker-minecraft-spigot-server/actions/workflows/server-image.yml) が緑になれば公開完了。失敗したら授業への影響はなく、前のイメージが使われ続ける。

公開されるタグ:

| タグ | 用途 |
|---|---|
| `latest` | njhsbot_bolt が使う。最後にマージして公開したもの |
| `26.1` など | `versions.env` の `MINECRAFT` の値 |
| `26.1-<コミット番号>` | 特定の時点のイメージ |
| `26.1-original` | 自動化する前に手作業で公開したイメージの控え |

元に戻すときは、マージ済みの Pull Request の画面で「Revert」を押し、できた Pull Request をマージします。

### 初回だけ必要な準備

1. worker の `/share/default/njhs/.bungeeguard-tokens` に、BungeeGuard のトークンを 1 行に 1 つ書く。これがないと誰もサーバーに入れない。
2. [njhs-server のパッケージ設定](https://github.com/users/Outakyoutou/packages/container/njhs-server/settings) の「Manage Actions access」でこのリポジトリを追加し、Role を **Write** にする。

## 使うバージョンの管理

使う版は [`versions.env`](versions.env) にすべて書いてあり、**自動で新しい版に変わることはありません。**
jar はこのリポジトリに保存したものだけを使い、Java もダイジェストで固定しています。
`versions.env` と実際の中身が違うと、テストが失敗して公開されません。

### 版を変えるとき

1. 使う版を決める。Paper は [公式サイト](https://papermc.io/downloads/paper)、プラグインは [WorldEdit](https://modrinth.com/plugin/worldedit/versions) と [WorldGuard](https://modrinth.com/plugin/worldguard/versions) のページで番号を確認する。
2. [Actions の「バージョン切り替え」](https://github.com/Outakyoutou/docker-minecraft-spigot-server/actions/workflows/switch-version.yml) で「Run workflow」を押し、決めた番号を入力する。空欄の項目は今の版のまま変わらない。
   入力した版だけを取得し、起動テストまで行う。見つからないときや起動しないときは、何も変えずに止まる。
3. 実行結果のページのリンクから Pull Request を作り、`versions.env` の差分が決めた番号どおりか確かめてマージする。

新しいバージョンで開いたワールドは、古いバージョンには戻せません。

`BungeeGuard.jar` を変えるときは、`plugins/` の jar を手で差し替え、`versions.env` の `BUNGEEGUARD` も書き換えてください。

PaperMC は、ダウンロードするプログラムに連絡先を付けるよう求めています。リポジトリの変数 `UPDATE_CONTACT` に URL などを入れると、送信されるようになります。

## 起動時に渡すもの

| 名前 | 内容 |
|---|---|
| `EULA` | `true` で Minecraft EULA に同意 |
| `RCON` | RCON のパスワード |
| `GAMEMODE` / `DIFFICULTY` / `SPAWN` | ゲームモード、難易度、モブなどの発生 (`true` / `false`) |
| `MEMORY` | Java の最大メモリ (既定 `1024M`) |
| `BUNGEEGUARD_TOKENS` | 省略可。カンマ区切りのトークン。指定すると下のファイルより優先 |
| `/json` | `whitelist.json`、`ops.json`、`.bungeeguard-tokens` を置いたフォルダ |
| `/vol` | ワールドの保存先 |

## 秘密情報の扱い

このリポジトリは誰でも見られます。トークンやパスワードはコミットしないでください。
`plugins/BungeeGuard/config.yml` にトークンが書かれているか、RCON のパスワードが直書きされていると、CI が失敗します。
