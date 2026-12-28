# Seppia

## seppia-kv-format-fallback

Without an explicit KV cache format, Seppia picks one that fits the free GPU memory at startup and only names it in its log. On an empty 48 GB card it picks `fp8` for Muse Glimmer 1.5 30B; with the card mostly in use it drops to 4 bits at 512K tokens and to 2 bits at 1M. With `--quant kv=fp8` it refuses to start instead.

- Context: 2026-12-26; Seppia 0.8.5, RTX 4090 D 48 GB, Muse Glimmer 1.5 30B NVFP4
- Evidence: `seppia serve --gpu-plan` with 1M tokens on a busy card reported `kv_format=seal2` as feasible, and `INFEASIBLE (insufficient VRAM …)` once `fp8` was explicit
- Probe: `seppia serve <model> --ctx 1048576 --gpu-plan` while another process holds most of the GPU memory

## seppia-metric-meanings

Several metrics of Seppia do not mean what their names suggest. The token counters, including those of the prefix cache, grow only when a request finishes, by its whole size, and the prompt counter includes cached tokens. The counts of `seppia_ttft_seconds` and `seppia_itl_seconds` grow with every token sent, and their sum equals the generated tokens whenever nothing runs. Tokens accepted in the same round arrive together, so more than half of the inter-token times are almost zero and their percentiles say little. For GPU memory, `seppia_kv_cache_usage_ratio` is the length of one session relative to the context limit, while the matching bytes are the memory set aside; neither says how full the cache is. `seppia_live_prefill_tok_s` reads far too high when prompts are short.

- Context: 2026-12-26; Seppia 0.8.5 with Muse Glimmer 1.5 30B
- Evidence: `src/serve/metrics.cpp`, `src/serve/chat.cpp` and `src/engine/loop.cpp` at v0.8.5; the live prompt speed read 42,300 tokens per second while the log showed only prompts of about 1,000 uncached tokens that took seconds
- Probe: while no request runs, `seppia_ttft_seconds_count + seppia_itl_seconds_count` equals `seppia_tokens_generated_total`

## seppia-cache-stalls

When a session loses its place on the GPU, Seppia copies its whole cache to RAM, about 0.7 GiB per 100,000 tokens. It does so on almost every turn and keeps the older copies of the same session until they are the least recently used, so several agents fill any limit within minutes. With `--kv-disk`, each copy that goes into the full RAM first writes an old one to disk, and no session makes progress until that is done, for about 1 s per GiB. Eight agents with 50,000 tokens each and short replies finished 46 turns per minute with the disk cache and 70 without it. RAM is allocated in the same way, in steps of 64 MiB that take 30 to 280 ms on a host with fragmented memory, until the limit is reached. A session without a copy is read again, which takes 30 s for 100,000 tokens.

- Context: 2026-12-28; Seppia 0.8.5 and 0.8.6, RTX 4090 D 48 GB, disk cache on a mirror of two NVMe disks
- Evidence: uprobes on the release binaries while eight sessions took turns on paimon; <https://github.com/sfumato-ai/seppia/issues/684>
