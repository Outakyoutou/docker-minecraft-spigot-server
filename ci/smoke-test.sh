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

echo "== versions.env に書いた版と、イメージの中身が合っていること"
# shellcheck source=/dev/null
. "$(dirname "$0")/../versions.env"
check() { # 名前 期待する版 実際の版
  echo "$1: $3"
  # 7.4.3 と 7.4.3+7515-78babeb のように、後ろにビルド情報が付くのは同じ版とみなす
  [[ "$3" = "$2" || "$3" = "$2"[+-]* ]] || { echo "NG: $1 は versions.env では $2 ですが、実際は $3 です"; exit 1; }
}
docker run --rm --entrypoint tar "$IMAGE" -C /minecraft -cf - plugins | tar -xf - -C "$WORK"
plugin_version() {
  local jars=("$WORK"/plugins/$1*.jar)
  [ ${#jars[@]} -eq 1 ] || { echo "jarが${#jars[@]}個"; return; }
  unzip -p "${jars[0]}" plugin.yml | sed -nE 's/^version: *"?([^"]+)"?\r?$/\1/p'
}
check WorldEdit "$WORLDEDIT" "$(plugin_version worldedit)"
check WorldGuard "$WORLDGUARD" "$(plugin_version worldguard)"
check BungeeGuard "$BUNGEEGUARD" "$(plugin_version BungeeGuard)"
check Java "$JAVA" "$(docker run --rm --entrypoint sh "$IMAGE" -c 'echo "$JAVA_VERSION"' | sed 's/^jdk-//; s/+/_/')"
grep -q '^FROM [^ ]*@sha256:' "$(dirname "$0")/../Dockerfile" || { echo "NG: Dockerfile の Java が固定されていません"; exit 1; }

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
    grep 'running Paper version' "$WORK/log"
    check Paper "$PAPER" "$(sed -nE 's/.*running Paper version ([^ ]+).*/\1/p' "$WORK/log" | head -1)"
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
