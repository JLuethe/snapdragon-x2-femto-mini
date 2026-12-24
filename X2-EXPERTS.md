# X2 expert experiments

## Full NPU mode

For the published GGUF use the [full download and build commands](README.md#full-hexagon-inference-on-the-a16). To reproduce the conversion from original weights instead, run ./setup.sh, ./build.sh and ./build-htp.sh first, then the commands below. Skip the converters for files already created. The three GGUFs together take about 22 GB, plus build files.

```bash
./experts.sh
./full-weights.sh
./build-full.sh
python3 verify-full.py
./run full --serve
```

Leave the server running. In a second terminal in the project directory, send a chat request and print only the final answer.

```bash
./ask "What is the capital of France? Answer with just the city name."
```

The A16 returned `Paris`. The command `./run full -p` uses raw text completion for benchmarks. It can continue the prompt as a quiz or repeat text. Performance logs appear on standard error.

The server starts the chat API at 127.0.0.1:8093. The tested context is 512 tokens with a batch and microbatch size of 32. This mode targets one Hexagon v81 device. The host still handles tokenization, input preparation, FastRPC and sampling. The separate ggml-base build rejects any compute split assigned outside HTP0 before dispatch. Set `X2_TRACE=1` for per-graph and per-batch diagnostics.

The converter changes token_embd.weight from Q3_K to Q8_0 for GET_ROWS. This adds rounding error. The 48 Q2_0 expert tensors, attention and output weights stay unchanged from x2-experts.gguf. The resulting x2-full.gguf is 8,010,952,608 bytes.

The backend includes DMA64 buffers in the batch size budget and maps only the descriptors used by each batch. Before releasing an unused mapping it waits for outstanding work to complete. The default budget is 1800 MiB. Repeated mapping adds latency. The underlying cause of the earlier FastRPC failure remains uncertain.

### On-device checks

- A 16-token greedy completion matched the CPU output with the same repacked file. The trace recorded 16 embedding lookups, 1,536 routed multiplications across all 48 expert tensors and 16 output projections on HTP0.
- A 45-token prompt crossed two prompt batches. The strict scheduler logged 33 HTP0 graph executions. All 32 generated tokens matched the CPU reference at 6.32 tokens/s on Hexagon.
- A loopback chat request for 17 plus 25 returned 42 at 5.97 tokens/s. A deliberate CPU-only run with the strict scheduler returned an error before computing the first split.

These are short smoke tests. Exact logits, long contexts and extended use remain unverified.

### Where decode time goes

A separate instrumented run of the same 45-token prompt and 32-token completion averaged 163.81 ms per decode step. The [31 per-step samples](results/full-mapping.csv) exclude both prompt batches and teardown. Each step used 14 batches, 5,336 operations and 64 new mappings. Timers around the host calls measured the following averages.

| Host call | ms per step |
|---|---:|
| Map new buffers | 56.45 |
| Release DSP references | 16.71 |
| Release FastRPC mappings | 38.56 |
| Wait for earlier batches before release | 44.43 |

The wait includes time the DSP was executing. Adding DSP time to that wait would count work twice. The mapping and release calls alone took about 68% of the step. Prompt processing amortizes these calls across multiple input tokens. Autoregressive decode repeats them for each new token.

## Earlier experiments

Run `./run fast --serve` on the prepared A16 to serve the repacked GGUF on loopback port 8093. This mode uses the Oryon CPU. It pins 12 threads on cores 6–17 and raises the per-process utilization cap from 560 to 800. Heat, power and sustained throughput need longer tests. Use `CAP=560 ./run fast --serve` to retain the lower cap.

The three-prompt CPU comparison measured median decode rates of 22.34 tokens/s with the upstream file at cap 560, 29.58 at cap 800, and 32.09 with the repack at cap 800. All three completions matched for each prompt after trimming whitespace.

The previous offload profiles encountered intermittent FastRPC mapping errors. A CDSP restart restored output-only inference on the A16. The full mode above uses a separate backend with bounded mappings.

## Build

After the original setup and CPU build, run `./experts.sh`. It needs the original GGUF, an additional 7.72 GB of disk space and enough RAM for both files plus working memory. The converter refuses to overwrite an existing destination.

The source has 48 expert tensors across 24 shared blocks. Each PTQ1_0 group of 128 ternary weights becomes two Q2_0 groups of 64 with the same FP16 scale. The converter decodes and checks all 24,461,180,928 expert values against the original during conversion. No training is involved. The output file is 7,717,859,616 bytes. The fork is still required for the model's Hadamard transforms. Exact static weights do not guarantee identical activations or generated text.

## Hexagon experiments

After `./build-htp.sh`, build each desired backend with `./build-experts.sh MODE`, replacing MODE with the name below. The experimental launcher uses cap 560 unless CAP is set. The measurements used cap 800 unless otherwise indicated.

| Mode | Placement | Status |
|---|---|---|
| experts | First five blocks of routed experts plus output projection on HTP0 | Matched in an initial sweep, then failed during FastRPC mapping on repeat |
| prime | All routed experts and output projection on HTP0 | Experimental, intermittent FastRPC mapping failure |
| dense | Same as prime plus Q3_K attention projections | Experimental, slow and subject to mapping limits |

The last two builds reuse the [Dory MSM PRIME patch](https://github.com/JLuethe/X2-NVIDIA-Nemotron-Labs-Dory2.0/blob/main/kernels/msm-prime.patch) under MIT. The render node allocates shared buffers. Hexagon runs the offloaded compute. The host still performs parts of the model graph. These modes can abort at startup and are unsuitable for unattended use.

The [dense profile](results/dense-ops.csv) recorded 1,536 routed and 4,624 ordinary matrix multiplies for 16 output tokens. It covered all 48 expert tensors, 144 attention projections and output.weight. The [expert profile](results/prime-ops.csv) used eight tokens. To summarize a new trace, use `GGML_HEXAGON_PROFILE=1 TOKENS=8 ./run experts --verbose -p 'The capital of France is' 2>trace.log`, then `python3 profile.py <trace.log`.

## Original full offload failure

The unrestricted backend with the expanded expert file and 99 requested offload layers scheduled the token embedding lookup on CPU. The Hexagon GET_ROWS implementation in the pinned fork does not accept Q3_K. The remaining scheduled graph failed at fastrpc_mmap before completing a prompt. Smaller batches, shorter context and smaller static buffers did not resolve the failure.

## Test records

Run `python3 compare.py` to repeat the [CPU comparison](results/cpu-fast.csv). It rotates the run order across three prompts with at most 32 tokens per run. The [initial sweep](results/initial-cap800.csv) also included the five-block expert mode. A background build overlapped part of that sweep. Do not treat a small difference as significant. The five-block run later failed during FastRPC mapping, as did a repeat of the full expert mode. The successful dense profile is evidence of placement, not evidence of reliable startup.
