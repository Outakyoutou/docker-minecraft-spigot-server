#!/bin/ash
if [ ! -e /minecraft/eula.txt ]; then
  if [ "$EULA" != "true" -a "$EULA" != "TRUE" ]; then
    echo ""
    echo "You need to accept Minecraft EULA"
    echo "  https://account.mojang.com/documents/minecraft_eula"
    echo "if you accept Minecraft EULA, add "
    echo "  -e EULA=true"
    echo "option on startup."
    exit 1
  fi
  echo "eula=$EULA" >> eula.txt
  if [ $? != 0 ]; then
    echo "ERROR: unable to write eula to /minecraft."
    exit 1
  fi
fi

cp -f /json/*.json /minecraft/
ln -sf /json/whitelist.json /minecraft/whitelist.json
ln -sf /json/ops.json /minecraft/ops.json

#RCON PASS and GAMEMODE replace
cp /minecraft/server.properties /minecraft/server.properties.org
sed -e "s/REPLACE_RCON/$RCON/g" /minecraft/server.properties.org > /minecraft/server.properties
sed -i "s/REPLACE_MODE/$GAMEMODE/g" /minecraft/server.properties
sed -i "s/REPLACE_SPAWN/$SPAWN/g" /minecraft/server.properties
sed -i "s/REPLACE_DIFFICULTY/$DIFFICULTY/g" /minecraft/server.properties

#BungeeGuardのトークンはイメージに含めず、起動時に渡す
#先頭のドットは、Botのセーブデータコピー (cp njhs/*) でトークンが授業フォルダに複製されないようにするため
#環境変数 BUNGEEGUARD_TOKENS (カンマ区切り) か /json/.bungeeguard-tokens (1行1トークン) から読む
BG_CONFIG=/minecraft/plugins/BungeeGuard/config.yml
BG_TOKENS="$BUNGEEGUARD_TOKENS"
if [ -z "$BG_TOKENS" ] && [ -f /json/.bungeeguard-tokens ]; then
  BG_TOKENS=$(cat /json/.bungeeguard-tokens)
fi
BG_TOKENS=$(echo "$BG_TOKENS" | tr ', \r' '\n\n\n' | grep -E '^[A-Za-z0-9]+$')
if [ -n "$BG_TOKENS" ]; then
  awk -v tokens="$BG_TOKENS" '
    /^allowed-tokens:/ { print "allowed-tokens:"; n = split(tokens, t, "\n"); for (i = 1; i <= n; i++) print "  - \"" t[i] "\""; skip = 1; next }
    skip && /^ *- / { next }
    { skip = 0; print }' "$BG_CONFIG" > /tmp/bungeeguard.yml && cat /tmp/bungeeguard.yml > "$BG_CONFIG"
  rm -f /tmp/bungeeguard.yml
else
  echo "WARNING: BungeeGuard token not found. No player can join until /json/.bungeeguard-tokens is set."
fi
unset BUNGEEGUARD_TOKENS

#bukkit.yml world-container が1.16では正しく動かないのでここに入れる
#--world-containerのオプションは必ず最後に入れる
#/usr/bin/screen -Dm java -Xmx${MEMORY} -jar /minecraft/paper.jar nogui --world-container /vol
java --version > /vol/javaversion.txt
java -Xmx${MEMORY} -jar /minecraft/paper.jar nogui --world-container /vol
