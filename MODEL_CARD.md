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

## Model update · December 23, 2026

Added the original Femto Mini GGUF and two X2 variants to Hugging Face. The full Hexagon file is unchanged. If you already downloaded `x2-full.gguf`, you can keep it. All four files come from the same model. No additional training was performed.

| Download | Size | Change | Setup option |
|---|---:|---|---|
| [femto.gguf](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main/femto.gguf) | 6.19 GB | New mirror of the original femtoAI release, byte for byte | `original` |
| [x2-head.gguf](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main/x2-head.gguf) | 6.48 GB | New download. Only the output projection changes from Q3_K to Q8_0 | `head` |
| [x2-experts.gguf](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main/x2-experts.gguf) | 7.72 GB | New download. All 48 routed expert tensors use Q2_0 with exact decoded weights | `experts` |
| [x2-full.gguf](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main/x2-full.gguf) | 8.01 GB | Existing full NPU layout. Q2_0 experts plus Q8_0 token embeddings | `full` |

For the fastest measured CPU configuration, use `x2-experts.gguf` with `./run fast`. It reached a median 32.09 generated tokens/s in [three short A16 tests](https://github.com/JLuethe/snapdragon-x2-femto-mini/blob/main/results/cpu-fast.csv). For the full model graph on Hexagon v81, use `x2-full.gguf` with `./run full`. The two tests used different prompts and runtime settings.

From the [GitHub checkout](https://github.com/JLuethe/snapdragon-x2-femto-mini), run `./setup.sh experts` or substitute another option from the table. Use `./setup.sh all` for all four files (28.40 GB plus build space). Setup checks each file against [SHA256SUMS](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main/SHA256SUMS). The custom runtime is required for all four layouts.

## Full Hexagon model graph

Download [x2-full.gguf](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF/resolve/main/x2-full.gguf) with the setup command below. This experimental 8.01 GB file requires the [custom runtime](https://github.com/JLuethe/snapdragon-x2-femto-mini) built from femtoAI’s llama.cpp fork. Standard GGUF runtimes may lack Q2_0 or the model's Hadamard transforms.

The [upstream GGUF](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) was repacked without training. All 48 ternary expert tensors were converted from PTQ1_0 to Q2_0 with exact decoded weights. The embedding table was requantized from Q3_K to Q8_0 for Hexagon GET_ROWS, introducing rounding error. Attention and output projections remain Q3_K.

SHA-256 for `x2-full.gguf` is `36068dbd26c8fd8e360b141612d8bf4e09e7a0b9559d2bd1b5308112bd3ab4e5`.

### Run on ARM64 Linux

Configure the [SDK, toolchain and FastRPC prerequisites](https://github.com/JLuethe/snapdragon-x2-femto-mini#hexagon-v81-development) first. The backend also needs libdrm headers and access to the MSM render node. The SDK and firmware are separate dependencies.

```bash
git clone https://github.com/JLuethe/snapdragon-x2-femto-mini
cd snapdragon-x2-femto-mini
./setup.sh full
./build.sh
./build-htp.sh
./build-full.sh
python3 verify-full.py
./run full --serve
```

Leave the server running. In a second terminal in the project directory, send a chat request and print only the final answer.

```bash
./ask "What is the capital of France? Answer with just the city name."
```

The A16 returned `Paris`. The command `./run full -p` uses raw text completion for benchmarks. It can continue the prompt as a quiz or repeat text. Performance logs appear on standard error.

The strict scheduler rejects model compute splits outside HTP0. Tokenization, sampling and device control run on the host. The chat API listens on 127.0.0.1:8093. The tested context is 512 tokens.

### Full graph measurements

On one 45-token prompt, Hexagon processed 54.32 prompt tokens/s and generated 6.32 tokens/s. The same GGUF on CPU reached 38.34 and 24.30 respectively. Both produced identical 32-token completions. Repeated FastRPC mapping and release accounted for about 112 ms per generated token in a separate instrumented run. See the [test conditions and timings](https://github.com/JLuethe/snapdragon-x2-femto-mini/blob/main/X2-EXPERTS.md).

These are short text-only tests on one A16. Long-context behavior, sustained reliability and model quality remain unverified. Independent project with no affiliation to femtoAI, ASUS or Qualcomm.

## Experimental X2 output variant

Run `./setup.sh`, `./build.sh` and `./repack.sh` in the [GitHub project](https://github.com/JLuethe/snapdragon-x2-femto-mini) to build the 6,482,128,800-byte GGUF locally. The converter takes the Q3_K output projection from the upstream release and re-encodes it as Q8_0. The other 703 tensors, including all 48 ternary expert tensors, are unchanged. This increases memory use and cannot restore precision already lost to compression.

### Earlier output-only measurements

Start with the original 6.19 GB file. In three short greedy completions, the CPU and hybrid configurations were effectively tied. The hybrid mode runs the output projection on Hexagon v81. The CPU still handles all ternary experts.

| GGUF | CPU decode | CPU + Hexagon decode |
|---|---:|---:|
| Original Q3_K output | 22.53 tok/s | 22.67 tok/s |
| Experimental Q8_0 output | 21.93 tok/s | 21.16 tok/s |

[Raw results](https://github.com/JLuethe/snapdragon-x2-femto-mini/blob/main/results/clean.csv) show one run per prompt and layout, up to 32 generated tokens each, with no build running. The table gives the medians. All four configurations matched on each prompt after trimming whitespace. The small sample cannot establish a speedup or general quality. The server also returned 42 for 17 + 25 using the original file with Hexagon and the repack on CPU.

The [custom backend](https://github.com/JLuethe/snapdragon-x2-femto-mini/blob/main/x2-policy.inc) limits Hexagon execution to the output projection. Broad layer offload produced incorrect text. Use `./run head --serve` after building the backend. For the published Q8_0 output file, use `MODEL=~/local-ai/femto-x2/x2-head.gguf ./run head --serve` after `./setup.sh head` and the backend build.

The Q8_0 output variant SHA-256 is `19647d7a05c9c57a8b493a394498cd0351d75b964fb5189966642b48e2b98dbd`.

## Credits and thanks

Thank you to the teams and contributors whose work made this port possible.

- **Thinking Machines Lab** created [Inkling 2 Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini), the mixture-of-experts model with 26.4 billion parameters and 3.4 billion active per token.
- **femtoAI** released [Femto Mini 1.0](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) and the [llama.cpp fork](https://github.com/femtosense/llama.cpp) that supports its compressed weights and Hadamard transforms.
- **PrismML** developed the PTQ1_0 ternary format. Thanks also to **Unsloth** for the public quantizations acknowledged by femtoAI.
- **Georgi Gerganov and the [llama.cpp and ggml contributors](https://github.com/ggml-org/llama.cpp)** built the inference engine and backend infrastructure.
- **Qualcomm’s Hexagon engineers and the open-source Hexagon backend contributors** made Snapdragon NPU execution possible.
- **David Heinemeier Hansson (DHH), the [Omarchy community](https://github.com/omacom/omarchy) and Linux ARM64 contributors** provided the desktop and operating system foundation for the A16 tests.

**Snapdragon X2 port by [John Luethe](https://github.com/JLuethe).** This work includes the GGUF converters, bounded FastRPC mappings and strict HTP0 scheduler. The shared-buffer allocator builds on the [Dory MSM PRIME patch](https://github.com/JLuethe/X2-NVIDIA-Nemotron-Labs-Dory2.0/blob/main/kernels/msm-prime.patch).
