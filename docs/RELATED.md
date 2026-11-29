# Related projects

This repository **does not replace** an inference engine. It is about fine-tune methodology on top of a stack you already chose.

## Specialized / highly optimized runtimes

- [Project Maya](https://github.com/mw00/project-maya) — engine family for specific models (including DeepSeek / GLM lines), with its own packs, draft, and heterogeneous GPU split. A strong baseline from which extreme-tune starts. **Install it first** — without a working Maya there is nothing for this repository to tune.
- Releases (need at least **v1.1.85**; early runs in this series used v1.1.70): [github.com/mw00/project-maya/releases](https://github.com/mw00/project-maya/releases)
- Maya settings docs (upstream tree): [docs/SETTINGS.md](https://github.com/mw00/project-maya/blob/main/docs/SETTINGS.md) — env/flag list that feeds `APPROACHES.md`.
- Install and first start: `README.md` and `setup.py` in the Maya tree.
- DeepSeek pack-format model example: [peasantsmith/DeepSeek-V4.1-Flash-1017-Maya-GGUF](https://huggingface.co/peasantsmith/DeepSeek-V4.1-Flash-1017-Maya-GGUF).

## Universal engines (good “boxed” baseline)

- [llama.cpp](https://github.com/ggerganov/llama.cpp)
- [vLLM](https://github.com/vllm-project/vllm)
- [Text Generation Inference](https://github.com/huggingface/text-generation-inference)
- [exllamav2](https://github.com/turboderp-org/exllamav2) / EXL3 quants (often next to Maya pipelines)

## Ideas and related techniques

- Speculative decoding / MTP / draft models
- Expert caching and residency for MoE
- Prefix / KV cache persistence on NVMe
- Topology-aware placement (TP groups ≠ draft GPU)

## Fork?

If you maintain a long-lived patch set to Maya (or another engine), a sensible split is:

1. Keep **this** repository as methodology + presets + journal.
2. Keep engine patches in a separate upstream fork with clear PRs/version tags.
3. Record `engine_commit` and `engine_tag` in the preset so the series can be reproduced.

A full mirror fork of Maya into this repo is not required: licenses and binary artifact volume are better left upstream.
