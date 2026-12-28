# ModelScope

## modelscope-incomplete-mirror

ModelScope is a separate model hub with its own client and cache, not a full mirror of Hugging Face. Official vendor checkpoints are usually present under the same repository name, while community derivatives (such as refusal-removed weights and direction files) often return 404.

- Context: 2026-12-27; ModelScope API queried from paimon
- Evidence: `meta-models/Muse-Glimmer-1.5-30B-{INT4,NVFP4}` returned HTTP 200 on `modelscope.cn/api/v1/models/`, whereas `satellitedown/Muse-Glimmer-1.5-30B-NVFP4-Abliterated` and `alesha-pro/Muse-Glimmer-1.5-30B-refusal-direction` returned 404 (both 200 on Hugging Face)
- Probe: `curl -s -o /dev/null -w '%{http_code}\n' https://modelscope.cn/api/v1/models/satellitedown/Muse-Glimmer-1.5-30B-NVFP4-Abliterated`
