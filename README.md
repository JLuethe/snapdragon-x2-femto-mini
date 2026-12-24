# Femto Mini 1.0 on Snapdragon X2

Run [femtoAI’s compressed Inkling 2 Mini](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) on an ASUS Zenbook A16 with Snapdragon X2 Elite Extreme, 48 GB shared memory and ARM64 Linux. The CPU path generates text locally. The experimental [X2 layout](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF) targets Hexagon v81.

## Build and run

Use Bash, Git, curl, GCC with OpenMP, CMake, Make, util-linux and coreutils. Allow 20 GB free disk space. Run from the repository root. The default work directory is ~/local-ai/femto-x2. Set R to an absolute path to change it.

```bash
./setup.sh
./build.sh
TOKENS=16 ./run cpu -p 'The capital of France is'
```

The launcher pins 12 threads to cores 6–17 on the A16, sets a utilization cap of 560 and uses greedy raw completion with a 2,048-token context. This is a short inference test. The build pins [femto’s llama.cpp fork](https://github.com/femtosense/llama.cpp/tree/bc3ba13ee36139b2071197e2639a92a4e39934a5) for ternary weights and Hadamard transforms.

## X2 output projection

```bash
./repack.sh
MODEL=~/local-ai/femto-x2/x2-head.gguf TOKENS=16 ./run cpu -p 'The capital of France is'
```

The converter reads the original file into memory. It preserves all 48 PTQ1_0 expert tensors and changes only output.weight from Q3_K to Q8_0. This increases the file from 6,189,035,712 to 6,482,128,800 bytes. The purpose is to test a different matrix multiplication kernel. Requantization cannot recover precision lost in the original model.

## Hexagon v81 development

Requires a working CDSP device, firmware, FastRPC, Hexagon SDK and Tools 21.0.04. Set HEXAGON_SDK_ROOT, HEXAGON_TOOLS_ROOT and FASTRPC_LIB (directory containing libcdsprpc.so). On ARM64 this build uses registered x86-64 QEMU emulation with QEMU_LD_PREFIX pointing to the x86-64 sysroot. See build-htp.sh for local defaults.

```bash
./build-htp.sh
./run devices
```

## License

Original scripts and converter are MIT licensed. The [upstream model](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) is Apache-2.0. Runtime dependencies and Qualcomm SDK components retain their own licenses. This independent project does not distribute SDK files.
