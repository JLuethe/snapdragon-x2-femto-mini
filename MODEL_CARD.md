---
base_model: femtoAI/femto-mini-1.0_26B_GGUF
license: apache-2.0
pipeline_tag: text-generation
tags:
- gguf
- snapdragon
- arm64
- llama.cpp
---

# Femto Mini 1.0 26B on Snapdragon X2

Independent experiments on the ASUS Zenbook A16, Snapdragon X2 Elite Extreme, 48 GB shared memory, ARM64 Linux.

The [original 6.19 GB GGUF](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) generated text locally on the Oryon CPU. The custom build uses [femtoAI's llama.cpp fork](https://github.com/femtosense/llama.cpp) for PTQ1_0 ternary experts and Hadamard rotations. Standard GGUF readers may lack these features.

This page tracks an experimental mixed layout for Hexagon v81. The derived file can be built locally using the recipe below. See the [build scripts and measurements](https://github.com/JLuethe/snapdragon-x2-femto-mini). No affiliation with femtoAI, ASUS or Qualcomm.

## Experimental X2 output variant

Run `./setup.sh`, `./build.sh` and `./repack.sh` in the [GitHub project](https://github.com/JLuethe/snapdragon-x2-femto-mini) to build the 6,482,128,800-byte GGUF locally. The converter takes the Q3_K output projection from the upstream release and re-encodes it as Q8_0. The other 703 tensors, including all 48 ternary expert tensors, are unchanged. This increases memory use and cannot restore precision already lost to compression.

## A16 measurements

Start with the original 6.19 GB file. In three short greedy completions, the CPU and hybrid configurations were effectively tied. The hybrid mode runs the output projection on Hexagon v81. The CPU still handles all ternary experts.

| GGUF | CPU decode | CPU + Hexagon decode |
|---|---:|---:|
| Original Q3_K output | 22.53 tok/s | 22.67 tok/s |
| Experimental Q8_0 output | 21.93 tok/s | 21.16 tok/s |

[Raw results](https://github.com/JLuethe/snapdragon-x2-femto-mini/blob/main/results/clean.csv) show one run per prompt and layout, up to 32 generated tokens each, with no build running. The table gives the medians. All four configurations matched on each prompt after trimming whitespace. The small sample cannot establish a speedup or general quality. The server also returned 42 for 17 + 25 using the original file with Hexagon and the repack on CPU.

The [custom backend](https://github.com/JLuethe/snapdragon-x2-femto-mini/blob/main/x2-policy.inc) limits Hexagon execution to the output projection. Broad layer offload produced incorrect text. Use `./run head --serve` after building the backend. The experimental weights remain local. This page provides a reproducible recipe.

Local X2 file SHA-256: `19647d7a05c9c57a8b493a394498cd0351d75b964fb5189966642b48e2b98dbd`.
