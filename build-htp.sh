#!/bin/bash
set -euo pipefail
project=$(cd "$(dirname "$0")" && pwd)
R=${R:-$HOME/local-ai/femto-x2}
cd "$R"
export QEMU_LD_PREFIX=${QEMU_LD_PREFIX:-$HOME/Code/qvac-a16/x86-sysroot}
export HEXAGON_SDK_ROOT=${HEXAGON_SDK_ROOT:-$HOME/Code/qvac-a16/hexagon-sdk}
export HEXAGON_TOOLS_ROOT=${HEXAGON_TOOLS_ROOT:-$HEXAGON_SDK_ROOT/tools/HEXAGON_Tools/21.0.04}
src=$R/src/ggml
htp=$src/src/ggml-hexagon
toolchain="$htp/htp/cmake-toolchain.cmake"
out=dsp
if [[ ${LTO:-0} == 0 ]]; then
    sed "s/ -flto / /" "$toolchain" > "$R/no-lto.cmake"
    toolchain="$R/no-lto.cmake"
    out=quick
fi
mkdir -p dsp
cmake -S "$htp/htp" -B "$out" -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE="$toolchain" -DHEXAGON_SDK_ROOT="$HEXAGON_SDK_ROOT" -DHEXAGON_TOOLS_ROOT="$HEXAGON_TOOLS_ROOT" -DDSP_VERSION=v81 -DPREBUILT_LIB_DIR=toolv21_v81
uclampset -m 0 -M 500 cmake --build "$out" -j6
incs=$HEXAGON_SDK_ROOT/incs
cc -O2 -fPIC -I"$out" -I"$incs" -I"$incs/stddef" -I"$htp/htp" -c "$out"/htp_iface_stub.c
# Build a dedicated backend so the source checkout stays pristine.
original=$htp/ggml-hexagon.cpp
grep -q 'static bool ggml_backend_hexagon_device_supports_op(' "$original"
test -s "$project/x2-policy.inc"
sed "/static bool ggml_backend_hexagon_device_supports_op(/r $project/x2-policy.inc" "$original" > "$out/x2.cpp"
grep -q "201024" "$out/x2.cpp"
sources=("$out/x2.cpp")
for f in "$htp"/*.cpp; do
    if [[ $f != "$original" ]]; then sources+=("$f"); fi
done
c++ -O2 -DNDEBUG -std=c++17 -fPIC -shared -DGGML_BACKEND_DL -DGGML_BACKEND_BUILD \
    -I"$htp" -I"$src/include" -I"$src/src" -I"$htp/htp" -I"$out" -I"$incs" -I"$incs/stddef" \
    "${sources[@]}" htp_iface_stub.o -Lbuild/bin -lggml-base -ldl -pthread -o "$out/libggml-x2.so"
