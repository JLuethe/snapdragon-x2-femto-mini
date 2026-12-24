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

This page tracks an experimental mixed layout for Hexagon v81. Use the original weights for the baseline while the derived file is being tested. See the [build scripts and measurements](https://github.com/JLuethe/snapdragon-x2-femto-mini). No affiliation with femtoAI, ASUS or Qualcomm.
