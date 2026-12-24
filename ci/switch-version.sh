#!/bin/bash
# 指定した版の Paper、プラグイン、Java に差し替える。最新版を探すことはしない。
# 使い方: PAPER=27.1.1-50 WORLDEDIT=7.5.0 WORLDGUARD=7.1.0 JAVA=25.0.5.1_2 ci/switch-version.sh
# 指定しなかったものは今の版のまま変わらない。
# GitHub の Actions「バージョン切り替え」から実行される。
set -euo pipefail
cd "$(dirname "$0")/.."
# UPDATE_CONTACT: PaperMC が求める連絡先 (URLなど)。リポジトリの変数で任意に設定する
UA="server-image-updater/1.0${UPDATE_CONTACT:+ ($UPDATE_CONTACT)}"
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
get() { curl -fsSL --retry 3 -A "$UA" "$@"; }
ng() { echo "NG: $*"; exit 1; }
current() { sed -n "s/^$1=//p" versions.env; }
record() { sed -i "s/^$1=.*/$1=$2/" versions.env; }
# 指定がない、または今と同じなら差し替えない (FORCE=1 で同じ版も取り直す)
wanted() { [ -n "${!1:-}" ] && { [ "${!1}" != "$(current "$1")" ] || [ -n "${FORCE:-}" ]; }; }
mkdir "$WORK/plugins"

if wanted PAPER; then
  [[ "$PAPER" =~ ^(([0-9]+\.[0-9]+)(\.[0-9]+)?)-([0-9]+)$ ]] || ng "Paper は 27.1.1-50 のように「バージョン-ビルド番号」で指定してください"
  version=${BASH_REMATCH[1]} minecraft=${BASH_REMATCH[2]} number=${BASH_REMATCH[4]}
  build=$(get "https://fill.papermc.io/v3/projects/paper/versions/$version/builds/$number") || ng "Paper $PAPER が見つかりません"
  get -o "$WORK/paper.jar" "$(jq -r '.downloads."server:default".url' <<< "$build")"
  echo "$(jq -r '.downloads."server:default".checksums.sha256' <<< "$build")  $WORK/paper.jar" | sha256sum -c --quiet
  echo "Paper $PAPER ($(jq -r .channel <<< "$build"))"
fi

for key in WORLDEDIT WORLDGUARD; do
  wanted "$key" || continue
  name=${key,,} version=${!key}
  [[ "$version" =~ ^[0-9][A-Za-z0-9.-]*$ ]] || ng "$key のバージョンの書き方が正しくありません: $version"
  file=$(get -G "https://api.modrinth.com/v2/project/$name/version" --data-urlencode 'loaders=["bukkit","spigot","paper"]' \
    | jq -c --arg f "$name-bukkit-$version" '[.[].files[] | select(.filename == $f + ".jar" or .filename == $f + "-dist.jar")][0] // empty')
  [ -n "$file" ] || ng "$name $version が見つかりません"
  out="$name-bukkit-$version.jar"
  get -o "$WORK/plugins/$out" "$(jq -r .url <<< "$file")"
  echo "$(jq -r .hashes.sha512 <<< "$file")  $WORK/plugins/$out" | sha512sum -c --quiet
  echo "$name $version"
done

if wanted JAVA; then
  [[ "$JAVA" =~ ^[0-9]+[0-9._]*$ ]] || ng "Java は 25.0.5.1_2 のように指定してください"
  digest=$(docker buildx imagetools inspect "eclipse-temurin:$JAVA-jdk-alpine" --format '{{.Manifest.Digest}}') || ng "Java $JAVA が見つかりません"
  echo "Java $JAVA"
fi

# すべて揃ってから差し替える
if [ -f "$WORK/paper.jar" ]; then
  mv "$WORK/paper.jar" paper.jar
  record PAPER "$PAPER"; record MINECRAFT "$minecraft"
fi
for key in WORLDEDIT WORLDGUARD; do
  name=${key,,}
  if compgen -G "$WORK/plugins/$name-*.jar" > /dev/null; then
    rm -f plugins/"$name"-*.jar
    mv "$WORK/plugins/$name"-*.jar plugins/
    record "$key" "${!key}"
  fi
done
if [ -n "${digest:-}" ]; then
  sed -i "s|^FROM .*|FROM eclipse-temurin:$JAVA-jdk-alpine@$digest|" Dockerfile
  record JAVA "$JAVA"
fi
