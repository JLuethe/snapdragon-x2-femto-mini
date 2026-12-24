#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
c++ -std=c++17 -O3 -fopenmp -I"$R/src/ggml/include" -I"$R/src/include" x2-experts.cpp -L"$R/build/bin" -Wl,-rpath,"$R/build/bin" -lggml-base -o "$R/x2-experts"
OMP_NUM_THREADS=10 uclampset -m 0 -M 560 "$R/x2-experts" "$R/femto.gguf" "$R/x2-experts.gguf"
