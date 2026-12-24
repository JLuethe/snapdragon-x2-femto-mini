#!/bin/bash
set -euo pipefail
R=${R:-$HOME/local-ai/femto-x2}
cd "$R"
export QEMU_LD_PREFIX=${QEMU_LD_PREFIX:-$HOME/Code/qvac-a16/x86-sysroot}
export HEXAGON_SDK_ROOT=${HEXAGON_SDK_ROOT:-$HOME/Code/qvac-a16/hexagon-sdk}
export HEXAGON_TOOLS_ROOT=${HEXAGON_TOOLS_ROOT:-$HEXAGON_SDK_ROOT/tools/HEXAGON_Tools/21.0.04}
src=$R/src/ggml
htp=$src/src/ggml-hexagon
cmake -S "$htp/htp" -B dsp -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE="$htp/htp/cmake-toolchain.cmake" -DHEXAGON_SDK_ROOT="$HEXAGON_SDK_ROOT" -DHEXAGON_TOOLS_ROOT="$HEXAGON_TOOLS_ROOT" -DDSP_VERSION=v81 -DPREBUILT_LIB_DIR=toolv21_v81
uclampset -m 0 -M 500 cmake --build dsp -j6
incs=$HEXAGON_SDK_ROOT/incs
cc -O2 -fPIC -Idsp -I"$incs" -I"$incs/stddef" -I"$htp/htp" -c dsp/htp_iface_stub.c
c++ -O2 -DNDEBUG -std=c++17 -fPIC -shared -DGGML_BACKEND_DL -DGGML_BACKEND_BUILD \
    -I"$src/include" -I"$src/src" -I"$htp/htp" -Idsp -I"$incs" -I"$incs/stddef" \
    "$htp"/*.cpp htp_iface_stub.o -Lbuild/bin -lggml-base -ldl -pthread -o dsp/libggml-hexagon.so
