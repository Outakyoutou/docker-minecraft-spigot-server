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
| `latest` | njhsbot_bolt が使う。常に最新 |
| `26.1` など | そのバージョンの最新 (`VERSION` ファイルの値) |
| `26.1-<コミット番号>` | 特定の時点のイメージ |
| `26.1-original` | 自動化する前に手作業で公開したイメージの控え |

元に戻すときは、マージ済みの Pull Request の画面で「Revert」を押し、できた Pull Request をマージします。

### 初回だけ必要な準備

1. worker の `/share/default/njhs/.bungeeguard-tokens` に、BungeeGuard のトークンを 1 行に 1 つ書く。これがないと誰もサーバーに入れない。
2. [njhs-server のパッケージ設定](https://github.com/users/Outakyoutou/packages/container/njhs-server/settings) の「Manage Actions access」でこのリポジトリを追加し、Role を **Write** にする。

## Minecraft のバージョンを切り替えるとき

1. [Actions の「バージョン切り替え」](https://github.com/Outakyoutou/docker-minecraft-spigot-server/actions/workflows/switch-version.yml) で「Run workflow」を押し、`27.1` のようにバージョンを入力する。
   Paper、WorldEdit、WorldGuard、Java が対応版に差し替わり、起動テストまで行われる。対応版がまだないときは、そのことを表示して止まる。
2. 実行結果のページのリンクから Pull Request を作り、マージする。

新しいバージョンで開いたワールドは、古いバージョンには戻せません。

`BungeeGuard.jar` は自動では更新されません。起動テストで BungeeGuard のエラーが出たら、手で差し替えてください。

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
