#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
mkdir -p "$R"
cd "$R"
rev=bc3ba13ee36139b2071197e2639a92a4e39934a5
if [[ ! -d src ]]; then
    git init src
    git -C src fetch --depth 1 https://github.com/femtosense/llama.cpp.git "$rev"
    git -C src checkout --detach FETCH_HEAD
fi
[[ $(git -C src rev-parse HEAD) == "$rev" ]] || { echo "Unexpected source revision" >&2; exit 1; }
if [[ ! -e femto.gguf ]]; then
    curl -fLsS --retry 3 -C - -o femto.gguf.part https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF/resolve/2b439f1aaa90e384ca464aab9ec58efdee77285a/femto-mini-1.0_26B.gguf
    echo "8c4fbcf7c008b4f610a2fcb0e17a3e0014a318a8095de519972a1b60c8243c8e  femto.gguf.part" | sha256sum -c -
    mv femto.gguf.part femto.gguf
else
    echo "8c4fbcf7c008b4f610a2fcb0e17a3e0014a318a8095de519972a1b60c8243c8e  femto.gguf" | sha256sum -c -
fi
