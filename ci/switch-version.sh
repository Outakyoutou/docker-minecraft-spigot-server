#!/bin/bash
# 使い方: ci/switch-version.sh <バージョン>   例: ci/switch-version.sh 27.1
# paper.jar、WorldEdit、WorldGuard、Java のバージョン、VERSION をまとめて差し替える。
# GitHub の Actions「バージョン切り替え」から実行される。
set -euo pipefail
cd "$(dirname "$0")/.."
WANT=$1
[[ "$WANT" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || { echo "NG: バージョンは 27.1 のような形で指定してください"; exit 1; }
# UPDATE_CONTACT: PaperMC が求める連絡先 (URLなど)。リポジトリの変数で任意に設定する
UA="server-image-updater/1.0${UPDATE_CONTACT:+ ($UPDATE_CONTACT)}"
PAPER=https://fill.papermc.io/v3/projects/paper
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
get() { curl -fsSL --retry 3 -A "$UA" "$@"; }

echo "== Paper $WANT の安定版を探しています"
# 27.1 と指定されたら 27.1 と 27.1.x が対象。APIは新しい順に返す
mapfile -t VERSIONS < <(get "$PAPER" | jq -r --arg v "$WANT" '.versions | to_entries[].value[] | select(. == $v or startswith($v + ".")) | select(contains("-") | not)' | sort -rV)
[ ${#VERSIONS[@]} -gt 0 ] || { echo "NG: Paper $WANT はまだ公開されていません"; exit 1; }
MC=
for v in "${VERSIONS[@]}"; do
  build=$(get "$PAPER/versions/$v/builds" | jq -c '[.[] | select(.channel == "STABLE")] | max_by(.id) // empty')
  if [ -n "$build" ]; then MC=$v; break; fi
done
[ -n "$MC" ] || { echo "NG: Paper $WANT の安定版はまだありません。しばらく待ってからやり直してください"; exit 1; }
get -o "$WORK/paper.jar" "$(jq -r '.downloads."server:default".url' <<< "$build")"
echo "$(jq -r '.downloads."server:default".checksums.sha256' <<< "$build")  $WORK/paper.jar" | sha256sum -c --quiet
echo "Paper $MC build $(jq -r .id <<< "$build")"
JAVA=$(get "$PAPER/versions/$MC" | jq -r '.version.java.version.minimum // empty')

GAMES=$(printf '%s\n' "$WANT" "${VERSIONS[@]}" | jq -Rnc '[inputs] | unique')
mkdir "$WORK/plugins"
for name in worldedit worldguard; do
  file=$(get -G "https://api.modrinth.com/v2/project/$name/version" \
      --data-urlencode "game_versions=$GAMES" --data-urlencode 'loaders=["bukkit","spigot","paper"]' \
    | jq -c '[.[] | select(.version_type == "release")] | max_by(.date_published) // empty | (.files | map(select(.primary)) + .)[0]')
  [ -n "$file" ] || { echo "NG: $name は $WANT にまだ対応していません。対応版が出てからやり直してください"; exit 1; }
  out=$(jq -r .filename <<< "$file")
  [[ "$out" =~ ^$name[A-Za-z0-9._+-]*\.jar$ ]] || { echo "NG: 想定外のファイル名です: $out"; exit 1; }
  get -o "$WORK/plugins/$out" "$(jq -r .url <<< "$file")"
  echo "$(jq -r .hashes.sha512 <<< "$file")  $WORK/plugins/$out" | sha512sum -c --quiet
  echo "$name: $out"
done

# すべて揃ってから差し替える
mv "$WORK/paper.jar" paper.jar
rm -f plugins/worldedit-*.jar plugins/worldguard-*.jar
mv "$WORK"/plugins/*.jar plugins/
if [[ "$JAVA" =~ ^[0-9]+$ ]]; then sed -i -E "s/^(FROM eclipse-temurin:)[0-9]+/\1$JAVA/" Dockerfile; fi
grep '^FROM' Dockerfile
echo "$WANT" > VERSION
