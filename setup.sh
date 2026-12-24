#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
manifest=$(dirname "$(realpath "$0")")/SHA256SUMS
case ${1:-original} in
    original) files=(femto.gguf) ;;
    head) files=(x2-head.gguf) ;;
    experts) files=(x2-experts.gguf) ;;
    full) files=(x2-full.gguf) ;;
    all) files=(femto.gguf x2-head.gguf x2-experts.gguf x2-full.gguf) ;;
    *) echo "Usage: ./setup.sh [original|head|experts|full|all]" >&2; exit 2 ;;
esac
mkdir -p "$R"
cd "$R"
rev=bc3ba13ee36139b2071197e2639a92a4e39934a5
if [[ ! -d src ]]; then
    git init src
    git -C src fetch --depth 1 https://github.com/femtosense/llama.cpp.git "$rev"
    git -C src checkout --detach FETCH_HEAD
fi
[[ $(git -C src rev-parse HEAD) == "$rev" ]] || { echo "Unexpected source revision" >&2; exit 1; }
base=https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main
for file in "${files[@]}"; do
    sha=$(awk -v file="$file" '$2 == file {print $1}' "$manifest")
    [[ $sha =~ ^[0-9a-f]{64}$ ]] || { echo "Missing checksum for $file" >&2; exit 1; }
    if [[ -e $file ]]; then
        echo "$sha  $file" | sha256sum -c -
        continue
    fi
    curl -fLsS --retry 3 -C - -o "$file.part" "$base/$file"
    echo "$sha  $file.part" | sha256sum -c -
    mv "$file.part" "$file"
done
