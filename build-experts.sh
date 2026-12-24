#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
htp=$R/src/ggml/src/ggml-hexagon
out=$R/quick
incs=${HEXAGON_SDK_ROOT:-$HOME/Code/qvac-a16/hexagon-sdk}/incs
variant=${1:-experts}
case $variant in
    experts|prime) policy=x2-experts.inc ;;
    dense) policy=x2-dense.inc ;;
    full) policy= ;;
    *) echo "Choose experts, prime, dense or full" >&2; exit 2 ;;
esac
test -r "$out/libggml-htp-v81.so" || { echo "Run ./build-htp.sh first" >&2; exit 1; }
if [[ $variant == full ]]; then
    cp "$htp/ggml-hexagon.cpp" "$out/$variant.cpp"
else
    sed "/static bool ggml_backend_hexagon_device_supports_op(/r $PWD/$policy" "$htp/ggml-hexagon.cpp" > "$out/$variant.cpp"
    grep -q 'const bool expert =' "$out/$variant.cpp"
fi
flags=()
if [[ $variant != experts ]]; then
    patch --batch "$out/$variant.cpp" < msm-prime.patch
    if [[ $variant == full ]]; then
        patch --batch "$out/$variant.cpp" < full.patch
    fi
    flags=(-fno-operator-names)
fi
sources=("$out/$variant.cpp")
for f in "$htp"/*.cpp; do
    if [[ $f != "$htp/ggml-hexagon.cpp" ]]; then sources+=("$f"); fi
done
c++ "${flags[@]}" -O2 -DNDEBUG -std=c++17 -fPIC -shared -DGGML_BACKEND_DL -DGGML_BACKEND_BUILD \
    -I"$htp" -I"$R/src/ggml/include" -I"$R/src/ggml/src" -I"$htp/htp" -I"$out" -I"$incs" -I"$incs/stddef" \
    "${sources[@]}" "$R/htp_iface_stub.o" -L"$R/build/bin" -lggml-base -ldl -pthread -o "$out/libggml-$variant.so"
