#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
R=${R:-$HOME/local-ai/femto-x2}
# Keep the HTP-only scheduler out of all other inference modes.
mkdir -p "$R/strict-src"
git -C "$R/src" archive HEAD | tar -x -C "$R/strict-src"
patch -d "$R/strict-src/ggml" -p1 --batch < strict-htp.patch
cmake -S "$R/strict-src" -B "$R/strict-build" -DCMAKE_BUILD_TYPE=Release \
    -DGGML_NATIVE=ON -DGGML_OPENMP=OFF -DGGML_BACKEND_DL=ON -DGGML_CCACHE=OFF \
    -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_UI=OFF -DLLAMA_OPENSSL=OFF -DGGML_BUILD_TESTS=OFF -DGGML_BUILD_EXAMPLES=OFF -DBUILD_SHARED_LIBS=ON
cmake --build "$R/strict-build" -j6 --target ggml-base
./build-experts.sh full
