#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
cd "$R"
cmake -S src -B build -DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=ON -DGGML_OPENMP=OFF -DGGML_BACKEND_DL=ON -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_UI=OFF -DLLAMA_OPENSSL=OFF -DGGML_CCACHE=OFF
uclampset -m 0 -M 500 cmake --build build -j8 --target llama-completion llama-quantize llama-server
