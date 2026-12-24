#!/bin/bash
# 使い方: ci/smoke-test.sh <イメージ名>
# イメージに秘密情報が無いことと、サーバーが実際に起動することを確認する。
set -euo pipefail
IMAGE=$1
NAME=njhs-smoke-$$
WORK=$(mktemp -d)
cleanup() { docker rm -f "$NAME" >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo "== イメージに BungeeGuard のトークンが入っていないこと"
docker run --rm --entrypoint cat "$IMAGE" /minecraft/plugins/BungeeGuard/config.yml > "$WORK/config.yml"
if ! grep -qx 'allowed-tokens: \[\]' "$WORK/config.yml"; then
  echo "NG: plugins/BungeeGuard/config.yml の allowed-tokens が空ではありません"; exit 1
fi
echo "== RCON パスワードが直書きされていないこと"
docker run --rm --entrypoint grep "$IMAGE" -qx 'rcon.password=REPLACE_RCON' /minecraft/server.properties \
  || { echo "NG: server.properties の rcon.password が REPLACE_RCON ではありません"; exit 1; }

echo "== paper.jar と VERSION のバージョンが合っていること"
VERSION=$(cat "$(dirname "$0")/../VERSION")
JAR=$(unzip -p "$(dirname "$0")/../paper.jar" version.json | jq -r .id)
if [ "$JAR" != "$VERSION" ] && [[ "$JAR" != "$VERSION".* ]]; then
  echo "NG: VERSION は $VERSION ですが、paper.jar は $JAR です"; exit 1
fi

echo "== サーバーが起動すること"
mkdir "$WORK/json" "$WORK/vol"
echo '[]' > "$WORK/json/whitelist.json"
echo '[]' > "$WORK/json/ops.json"
printf 'dummytoken1\ndummytoken2\n' > "$WORK/json/.bungeeguard-tokens"
chmod 755 "$WORK"; chmod 777 "$WORK/json" "$WORK/vol"
# shellcheck disable=SC2086
docker run -d --name "$NAME" ${SMOKE_DOCKER_ARGS:-} \
  -e EULA=true -e RCON=smoketest -e GAMEMODE=creative -e SPAWN=false -e DIFFICULTY=peaceful -e MEMORY=1536M \
  -v "$WORK/json:/json" -v "$WORK/vol:/vol" "$IMAGE" >/dev/null

for _ in $(seq 100); do
  docker logs "$NAME" > "$WORK/log" 2>&1
  if grep -q 'Done (' "$WORK/log"; then
    for plugin in BungeeGuard WorldEdit WorldGuard; do
      grep -q "\[$plugin\] Enabling" "$WORK/log" || { cat "$WORK/log"; echo "NG: $plugin が読み込まれていません"; exit 1; }
    done
    if grep -E 'Error occurred while enabling|Could not load .*plugin' "$WORK/log"; then echo "NG: プラグインの読み込みでエラーが出ています"; exit 1; fi
    [ "$(docker exec "$NAME" grep -c '^  - "dummytoken[12]"$' /minecraft/plugins/BungeeGuard/config.yml)" = 2 ] \
      || { echo "NG: トークンが起動時に反映されていません"; exit 1; }
    echo "OK: 起動とプラグイン、トークンの読み込みを確認しました"; exit 0
  fi
  [ "$(docker inspect -f '{{.State.Running}}' "$NAME")" = true ] || break
  sleep 3
done
cat "$WORK/log"
echo "NG: サーバーが起動しませんでした"; exit 1
