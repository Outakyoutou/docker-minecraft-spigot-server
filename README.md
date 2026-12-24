# docker-minecraft-spigot-server

授業用 Minecraft サーバー (Paper) の Docker イメージです。
[njhsbot_bolt](https://github.com/Outakyoutou/njhsbot_bolt) が授業の開始時に `ghcr.io/outakyoutou/njhs-server:26.1` として起動します。

利用には [Minecraft EULA](https://account.mojang.com/documents/minecraft_eula) への同意が必要です。

## イメージの公開手順

ビルドも公開も GitHub 上で行います。手元の PC に Docker は要りません。

### 初回だけ必要な準備

順番どおりに行ってください。**1 が済む前に公開すると、次に始まる授業から誰もサーバーに入れなくなります。**

1. **BungeeGuard のトークンを作り直して置く**
   以前のトークンは公開リポジトリに載っていたため、使い続けないでください。
   1. BungeeCord (プロキシ) 側の BungeeGuard でトークンを新しく作る。
   2. worker01 の `/share/default/njhs/bungeeguard-tokens.txt` に、1 行に 1 つずつトークンを書く。
      worker が複数あるときは、すべての worker から同じ場所で読めるようにする。
      切り替え中は今のトークンも並べて書いておくと、授業を止めずに移行できる。全サーバーの切り替え後に古い行を消す。
2. **このリポジトリに公開の権限を渡す**
   [njhs-server のパッケージ設定](https://github.com/users/Outakyoutou/packages/container/njhs-server/settings) を開き、「Manage Actions access」でこのリポジトリを追加して、Role を **Write** にする。

### 毎回の手順

1. 変更を Pull Request にする。自動でビルドと起動テストが走る。
2. テストが緑になったら `master` にマージする。マージしただけでは公開されない。
3. [Actions の「サーバーイメージ」](https://github.com/Outakyoutou/docker-minecraft-spigot-server/actions/workflows/server-image.yml) を開き、「Run workflow」を押す。
   ブランチは `master`、タグは njhsbot_bolt が使っているもの (今は `26.1`) にする。
4. 緑になれば公開完了。次に始まる授業から新しいイメージが使われる。

### 元に戻すとき

公開のたびに、ひとつ前のイメージが `26.1-before-<番号>` という名前で残ります。名前は実行結果のページに表示されます。
Docker が使える PC で `docker login ghcr.io` をしてから、次を実行すると戻ります。

```
docker buildx imagetools create --tag ghcr.io/outakyoutou/njhs-server:26.1 ghcr.io/outakyoutou/njhs-server:26.1-before-<番号>
```

## Minecraft のバージョンを上げるとき

1. `paper.jar` と `plugins/` の jar を差し替える。必要なら `Dockerfile` の Java のバージョンも上げる。
2. 上の「毎回の手順」で、新しいバージョンのタグを付けて公開する。
3. njhsbot_bolt の `src/njhsSlackHandler.ts` にあるイメージのタグを新しいものに変える。

## 起動時に渡すもの

| 名前 | 内容 |
|---|---|
| `EULA` | `true` で Minecraft EULA に同意 |
| `RCON` | RCON のパスワード |
| `GAMEMODE` / `DIFFICULTY` / `SPAWN` | ゲームモード、難易度、モブなどの発生 (`true` / `false`) |
| `MEMORY` | Java の最大メモリ (既定 `1024M`) |
| `BUNGEEGUARD_TOKENS` | 省略可。カンマ区切りのトークン。指定すると下のファイルより優先 |
| `/json` | `whitelist.json`、`ops.json`、`bungeeguard-tokens.txt` を置いたフォルダ |
| `/vol` | ワールドの保存先 |

## 秘密情報の扱い

このリポジトリは誰でも見られます。トークンやパスワードはコミットしないでください。
`plugins/BungeeGuard/config.yml` にトークンが書かれているか、RCON のパスワードが直書きされていると、CI が失敗します。
