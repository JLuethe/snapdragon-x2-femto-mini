![Femtodrake, a tiny mechanical dragon perched on a Snapdragon X2 chip with −1, 0 and +1 on its chest armor](assets/femtodrake.png)

# Femto Mini 1.0 on Snapdragon X2

Run [femtoAI’s compressed Inkling 2 Mini](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) on an ASUS Zenbook A16 with Snapdragon X2 Elite Extreme, 48 GB shared memory and ARM64 Linux. Both CPU and hybrid CPU/NPU modes generate text locally. The experimental [X2 layout](https://huggingface.co/Jpluethe/Femto-Mini-1.0-26B-Snapdragon-X2-GGUF) targets Hexagon v81.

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

## Full Hexagon inference on the A16

The local `full` mode executes the model graph on HTP0 and rejects CPU compute splits. It needs a separate 8.01 GB GGUF and a patched runtime. See [build, verification and limitations](X2-EXPERTS.md). The host still handles tokenization, sampling and FastRPC.

With the [Hexagon prerequisites](#hexagon-v81-development), libdrm headers, patch, tar and access to the MSM render node, run the following from the checkout.

```bash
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

On a 45-token prompt, full Hexagon inference reached 54.32 prompt tokens/s and 6.32 generated tokens/s. The same GGUF on CPU reached 38.34 and 24.30 respectively. [Mapping measurements](results/full-mapping.csv) explain most of the decode gap.

## Earlier output-only measurements

Start with the original 6.19 GB file. In three short greedy completions, the CPU and hybrid configurations were effectively tied. The hybrid mode runs the output projection on Hexagon v81. The CPU still handles all ternary experts.

| GGUF | CPU decode | CPU + Hexagon decode |
|---|---:|---:|
| Original Q3_K output | 22.53 tok/s | 22.67 tok/s |
| Experimental Q8_0 output | 21.93 tok/s | 21.16 tok/s |

[Raw results](results/clean.csv) show one run per prompt and layout, up to 32 generated tokens each, with no build running. The table gives the medians. All four configurations matched on each prompt after trimming whitespace. The small sample cannot establish a speedup or general quality. The server also returned 42 for 17 + 25 using the original file with Hexagon and the repack on CPU.

## Model and Snapdragon research overview

[![Four panels explaining ternary weights, expert routing, repeated layers and the proposed Snapdragon two-bit format](assets/femtodrake-overview.png)](assets/femtodrake-overview.png)

## Build and run

Use Bash, Git, curl, GCC with OpenMP, CMake, Make, util-linux and coreutils. Allow 20 GB free disk space. Run from the repository root. The default work directory is ~/local-ai/femto-x2. Set R to an absolute path to change it.

```bash
./setup.sh
./build.sh
TOKENS=16 ./run cpu -p 'The capital of France is'
```

The launcher pins 12 threads to cores 6–17 on the A16, sets a utilization cap of 560 and uses greedy raw completion with a 2,048-token context. This is a short inference test. The build pins [femto’s llama.cpp fork](https://github.com/femtosense/llama.cpp/tree/bc3ba13ee36139b2071197e2639a92a4e39934a5) for ternary weights and Hadamard transforms.

## X2 output projection

After `./setup.sh head`, `./build.sh` and `./build-htp.sh`, run `MODEL=~/local-ai/femto-x2/x2-head.gguf ./run head --serve`. Without the model override, `head` uses the original GGUF.

To reproduce the conversion from the original file, skip the head download and run the following after the original CPU build.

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

## Run with Hexagon

```bash
TOKENS=16 ./run head -p 'The capital of France is'
./run head --serve
```

The `head` profile runs the vocabulary projection on Hexagon and keeps the ternary experts on Oryon. It uses the original model by default. To try Q8_0, set `MODEL=~/local-ai/femto-x2/x2-head.gguf` before the command. The custom backend [restricts placement](x2-policy.inc) to the 2304 × 201024 projection. This policy is specific to these files. Broad layer offload failed the France prompt with repeated text, so the launcher omits that configuration.

The default DSP build disables link-time optimization. For an untested optional LTO build use `LTO=1 ./build-htp.sh` and set `HTP_DIR=~/local-ai/femto-x2/dsp` when running. The reported measurements use the default build.

### Verify NPU execution

```bash
GGML_HEXAGON_PROFILE=1 TOKENS=8 ./run head --verbose -p 'The capital of France is' 2>profile.log
grep 'HTP0 profile-op MUL_MAT|output.weight' profile.log
```

Each eight-token trace contained eight output matrix multiplies on HTP0. Median DSP time per projection was **1.544 ms** for [Q3_K](results/q3-profile.txt) and **3.889 ms** for [Q8_0](results/x2-profile.txt). These times exclude the CPU work and transfers. The larger output tensor ran more slowly.

## Reproduce the comparison

```bash
python3 bench.py q3head original head x2
# With NumPy and the Python dependencies of the fork's gguf-py installed
python3 verify.py
```

In the CSV, `original` and `x2` are CPU runs. The matching Hexagon runs are `q3head` and `head`, respectively. The [first CPU tests](results/cpu.csv) and [first mixed tests](results/interleaved.csv) ran while the linker was active and are excluded from the table. The runtime warned about special EOS token configuration. Stopping behavior, long contexts and sustained performance need more testing.

Verification compared every source metadata field and the shape, type and raw data of each tensor. Only output.weight changed. The relative L2 error of the dequantized output weights was 0.513% against the Q3_K source. This measures weight drift only. The derived file's SHA-256 is `19647d7a05c9c57a8b493a394498cd0351d75b964fb5189966642b48e2b98dbd`.

## Local chat API

```bash
./run cpu --serve
```

In another terminal, send a request to the loopback server. The server uses an 8,192-token context. Press Ctrl+C in the server terminal to stop it.

```bash
curl -sS http://127.0.0.1:8093/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"femto-mini","messages":[{"role":"user","content":"What is 17 plus 25? Answer with just the number."}],"temperature":0,"max_tokens":128,"reasoning_effort":"low"}'
```

The local X2 repack answered `42` on this smoke test.

## Credits and thanks

Thank you to the teams and contributors whose work made this port possible.

- **Thinking Machines Lab** created [Inkling 2 Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini), the mixture-of-experts model with 26.4 billion parameters and 3.4 billion active per token.
- **femtoAI** released [Femto Mini 1.0](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) and the [llama.cpp fork](https://github.com/femtosense/llama.cpp) that supports its compressed weights and Hadamard transforms.
- **PrismML** developed the PTQ1_0 ternary format. Thanks also to **Unsloth** for the public quantizations acknowledged by femtoAI.
- **Georgi Gerganov and the [llama.cpp and ggml contributors](https://github.com/ggml-org/llama.cpp)** built the inference engine and backend infrastructure.
- **Qualcomm’s Hexagon engineers and the open-source Hexagon backend contributors** made Snapdragon NPU execution possible.
- **David Heinemeier Hansson (DHH), the [Omarchy community](https://github.com/omacom/omarchy) and Linux ARM64 contributors** provided the desktop and operating system foundation for the A16 tests.

**Snapdragon X2 port by [John Luethe](https://github.com/JLuethe).** This work includes the GGUF converters, bounded FastRPC mappings and strict HTP0 scheduler. The shared-buffer allocator builds on the [Dory MSM PRIME patch](https://github.com/JLuethe/X2-NVIDIA-Nemotron-Labs-Dory2.0/blob/main/kernels/msm-prime.patch).

## License

Original scripts and converter are MIT licensed. The [upstream model](https://huggingface.co/femtoAI/femto-mini-1.0_26B_GGUF) is Apache-2.0. Runtime dependencies and Qualcomm SDK components retain their own licenses. This independent project does not distribute SDK files.
