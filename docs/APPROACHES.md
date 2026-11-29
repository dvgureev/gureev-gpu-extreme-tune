# Approaches catalog

Compressed registry of levers from the series on **DeepSeek Maya** (Project Maya / `maya-ds4`, MoE GGUF Maya-class) on heterogeneous multi-GPU.

Flag names below are from Maya. Each row is a **lever class**, not a specific flag: on another engine, look for the semantic analog (see table “Porting a lever to another engine”).

The series ran on DeepSeek Maya. On a dense model, some levers (MoE expert cache, DSpark, layer-split) **have no analog** — that is fine; take what exists. First you need a **base model** that already answers; then the runtime.

Legend:

- **KEEP** — kept in the champion profile or clearly useful
- **REJECT** — tried, worse or unstable
- **BASELINE** — ceiling / control measurement
- **BLOCKED** — hardware/platform does not allow it (P2P, BAR, host RAM)

Agent: start with sections A–D; E–G are for ceiling and traps. Before a doubtful EXP, check [`DONT.md`](DONT.md).

---

## What you need before the first experiment

- [ ] **Base model is installed and answers**: chosen dense/MoE model in the engine format (GGUF / EXL3 / pack), `/health` → ok, one short prompt returns an answer.
- [ ] **Engine version/tag is pinned** in the journal; do not compare series across different tags.
- [ ] **Benchmark prompt set is fixed**: short decode prompt, long cold prefill, N-wide parallel smoke — the same before and after.
- [ ] **Warmup vs scored protocol is recorded**: how many learn runs, how many scored; otherwise the median is noisy.
- [ ] **Entry point and `/health`** are known: unit / compose / binary, service restart command.
- [ ] **Rollback artifact is saved**: previous env/unit/binary plus a one-line restore command.
- [ ] **Hardware snapshot**: GPU, VRAM, driver, PCIe `LnkSta`, `canAccessPeer`, RAM, CPU (`scripts/probe-hardware.sh`).
- [ ] **Disk space** for model pack, slots, and prefix cache is estimated; known how much can be used.
- [ ] **Quality reference**: T=0 token sample or perplexity on a short set — what to compare lossy levers against.
- [ ] **Logging**: decode tok/s, TTFT, prefill tok/s and wall on N tokens, draft acceptance.
- [ ] **Budget**: time and run count per lever, work window, who restarts the service.
- [ ] **One lever per experiment** (or an explicit package with one hypothesis).

---

## A. GPU topology and roles

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| A01 | Uneven TP on 48+48+24 | how cards split layers of one TP (`--tp` / manual uneven split) | decode and prefill median, step time per card, idle GPU | often REJECT: sync cost and junior-card idle |
| A02 | TP2 on two large + draft on smaller | `--tp 2`, `DRAFT_GPU` = spare | decode and TTFT vs all-in-TP, spare VRAM | KEEP pattern: decode faster than 3-way TP |
| A03 | GPU reorder | `CUDA_VISIBLE_DEVICES` / logical index: who is lead TP, who is draft | lead binding, P2P matrix, same benchmark | KEEP; risk: wrong index breaks binding |
| A04 | Draft on lead (large) | `DRAFT_GPU` = lead | acceptance, cold prefill wall, lead VRAM | mixed: decode +, prefill contention risk |
| A05 | Draft on spare (smaller) | `DRAFT_GPU` = spare | UI latency and cold prefill at N=1 | KEEP for UI: fast prefill |
| A06 | `DRAFT_VRAM` densify | VRAM share for draft experts (`DRAFT_VRAM`) | acceptance and draft expert hit-rate, free VRAM | KEEP near optimum; higher → OOM |
| A07 | Asymmetric `DRAFT_VRAM` | different expert density per card | acceptance, stability after 3× restart | REJECT/fragile |
| A08 | Layer-split / `DS4_SPLIT` | explicit layer bounds for draft card instead of `auto` | cold prefill ≥60k, idle at stage (see CASE) | targeted; layout-dependent |
| A09 | TP=1 | no tensor-parallel AR | decode vs TP2, host-hit count | soft ceiling: no sync cost, fewer experts in VRAM |
| A10 | Parallel N=1..4 | `--parallel` / slot count | single-stream decode **and** N-wide throughput (H06) | KEEP by goal: throughput↑, latency↑ |
| A11 | Vision on/off | `--vision` | free VRAM and decode on text prompts | off sometimes faster; risk: feature lost |
| A12 | 1M context vs shorter | `--max-context` / ctx | KV VRAM and free VRAM on a short prompt | measure separately; do not mix with other levers |

## B. Speculative decode / draft

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| B01 | DSpark / MTP on | `--dspark on` | acceptance %, decode, T=0 parity | KEEP if acceptance ok; risk: fail on some prompts |
| B02 | DSpark off, suffix only | `--dspark off` + suffix-draft | decode and candidate source | sometimes faster: no draft-path overhead |
| B03 | Suffix-draft length 3..7 | `SUFFIX_DRAFT` | value grid: match rate and decode | KEEP≈5 |
| B04 | Cap draft rows | `DSPARK_MAX` down | tail-length distribution, decode | KEEP small cap |
| B05 | `DRAFT_COST` | adaptive window: do not draft expensive windows | ms/round vs fixed | KEEP |
| B06 | `POOL_FULL_DRAFT` | whole draft block per round | acceptance and decode | KEEP; risk: extra work on short matches |
| B07 | Lower draft conf floor | `--dspark-conf` down | acceptance and verify cost | REJECT often: candidates miss |
| B08 | Sample drafts from q | stochastic draft from q | T=0 parity | REJECT for T=0: not bit-exact |
| B09 | `DSPARK_CUM` | verify window length | decode and acceptance | targeted |
| B10 | Markov Q8 for draft | `MARKOV_Q8` | draft quality (acceptance), decode | lossless candidate |
| B11 | Suffix max_match 64→128 | match window | acceptance and decode | diminishing: deeper does not pay off |
| B12 | SFX_RESCAN interval | rescan frequency | decode and rescan cost | KEEP medium |

## C. Cache / residency / route

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| C01 | `CACHE_MARGIN`/`BONUS` | sticky VRAM residency margin and bonus | expert hit % and VRAM headroom | KEEP moderate; risk: eviction and OOM at peak |
| C02 | `CACHE_INFLIGHT` ↑ | how many parallel promo/inflight | hit-rate vs latency | targeted |
| C03 | `ROUTE_MARGIN` (CAR) | cost-aware route publish threshold, ≈0.05 | decode and expert hit-rate | KEEP≈0.05 |
| C04 | `ROUTE_MARGIN` too high | raise well above optimum | hit-rate drops, thrash | REJECT: over-aggressive route |
| C05 | `HOST_FREE_TP` | skip host plan if experts already in VRAM | decode and host RSS | KEEP/no-op |
| C06 | `RECENT_FIT` | fit recent experts | hit-rate | weak |
| C07 | Engram in RAM | tables in host RAM | host RAM and decode | KEEP with RAM; risk: mmap/page-cache (see “Gaps”) |
| C08 | Slot/prefix persist | `SLOT_KEEP` + fast disk | repeat TTFT ≪ cold, repeat prefill wall | KEEP for agents; risk: space and disk wear |
| C09 | Expert cache hit audit | change nothing if hit ≥95% | hit % from log/metrics | diagnosis, not a lever |

## D. Decode fuses / verify path

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| D01 | `DECODE_TRIM` | enable decode-path trim | T=0 parity and decode | KEEP |
| D02 | `HC_MIX_SPLIT` | split mix | decode and parity | KEEP |
| D03 | `HC_FUSE` 1/2 | fused verify window | parity (exact) or quality (soft) | soft KEEP; exact — carefully |
| D04 | `ROUTE_FUSE` | fuse route | decode and parity | mixed |
| D05 | `HEAD_COLS` | head rows/pass | decode | weak |
| D06 | `STREAM_ZC` / `NOWAIT` | zero-copy stream | hangs and decode | fragile |
| D07 | `SETTLE_MS` after prompt | VRAM settle delay after prompt | TTFT and decode | weak |
| D08 | AHEAD prefetch deeper | CPU-lane prefetch depth | prefill and host traffic | targeted |
| D09 | `AR2_DECODE=1` | strict AR decode | decode ceiling and parity | ceiling < turbo, but exact |
| D10 | Instrument draft vs verify ms | separate stage timers | draft vs verify share of step | KEEP method: find 1.1× bottleneck |

## E. Turbo / lossy speed

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| E01 | `RAM_SKIP_W` 0.05..0.26 | fraction of CPU-lane experts to skip | decode and substance bench (E03) | KEEP≈0.20–0.25; risk: quality |
| E02 | `RESIDENT_SKIP` / `TOPK` | drop analog for resident experts | decode and quality on E03 | mixed |
| E03 | Substance bench turbo vs exact | substance benchmark, not tok/s only | answer match / quality score on turbo and exact | required before KEEP |
| E04 | Min-skip hunt | minimal skip that holds the target | quality gate and decode | KEEP method: Pareto quality/speed |

## F. Platform / hardware (often BLOCKED)

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| F01 | Peer all-reduce `AR_P2P` | all-reduce path via peer access | `canAccessPeer` (F04) and TP decode | BLOCKED if P2P=NS; risk: silent degradation |
| F02 | ReBAR / large BAR | ReBAR in BIOS/platform | BAR size and `LnkSta` | reboot + consent |
| F03 | PCIe Gen fact vs Cap | compare `LnkSta` (actual) with Cap (advertised) | `lspci -vv` / sysfs link speed | diagnosis: often explains ceiling |
| F04 | CUDA `canAccessPeer` | capture i→j matrix before AR_P2P | P2P matrix | required; do not guess |
| F05 | Host RAM bump | memory for mmap/experts | free RAM vs expert miss, decode | KEEP up to host ceiling |
| F06 | Driver upgrade | update driver | remeasure whole board | sometimes moves ceiling; risk |

## G. Weights / uncensor / pack (careful)

| id | lever | what to change | how to verify | typical outcome / risk |
|---|---|---|---|---|
| G01 | Abliterated shard drop-in | replace weight shards | speed vs stock, quality | speed ≈ stock; do not confuse with speed work |
| G02 | Runtime ablate default on | runtime ablate on by default | decode and quality | +decode cost; turned off for speed |
| G03 | Repack after shard swap | repack pack after shard swap | start without stale pack, smoke | required |
| G04 | Engine tag bump | update engine tag | remeasure whole board | new kernels; compare only on one tag |

## H. Measurement protocol (meta-approaches)

| id | approach | meaning |
|---|---|---|
| H01 | 2 learn + 6 scored | stable median |
| H02 | 6 learn deep warmup | for draft@hot GPU |
| H03 | 3× reconfirm without restart | separate noise |
| H04 | Parity T=0 gate | lossless |
| H05 | Long-context agent prefill probe | interactive truth |
| H06 | Parallel smoke N-wide | not single-stream only |
| H07 | Journal + git knowledge loop | series survives the chat |
| H08 | Named presets + RESTORE.md | champion ↔ baseline A/B |
| H09 | Client timeout ≥ cold prefill wall | 175k cold ≈ 200 s; 271–306 s — client drop, not engine failure; [CASE-DS4-PREFILL-STALL.md](CASE-DS4-PREFILL-STALL.md) |
| H10 | Read SETTINGS by family | “Above 1: no DSpark” — MiniMax line, not DeepSeek; a misapplied quote costs 2.4× decode |
| H11 | Slot chain: first + last only | shared start + last full slot; [PLAN-SLOT-CHAIN.md](PLAN-SLOT-CHAIN.md) |
| H12 | Compute prefill lower bound in advance | `tokens / measured_tok_s` plus margin; before experiments, check that client timeout is above that bound, or you will take a client drop for a slow engine |
| H13 | After a lever — tok/s **and** acceptance/quality | record draft acceptance and quality reference next to decode; +tok/s with acceptance/quality drop is not KEEP |
| H14 | Re-check champion after cold restart | same preset on a fresh service start: metrics and quality must reproduce, or the champion rides a warm cache |

---

## Porting a lever to another engine

Flags illustrate the class; they do not guarantee the name in your version. Where unsure, take the “semantic analog” and check the engine `--help`/docs.

| lever class | Maya (`maya-ds4`) | llama.cpp / `llama-server` | vLLM | SGLang | TGI | exllamav2 |
|---|---|---|---|---|---|---|
| layers/model on GPU | `--tp`, layer-split, `VISIBLE` | `-ngl` / `--n-gpu-layers` | `--tensor-parallel-size` (whole model in VRAM) | `--tp` | `--num-shard` | `-tp` / `--tensor-parallel`, `-gs` split |
| parallel requests / slots | `--parallel` | `--parallel` / `-np` | `--max-num-seqs` | `--max-running-requests` | `--max-concurrent-requests` | semantic analog (cache for slots) |
| KV cache: type / quant | `CACHE_MARGIN`, slots | `--cache-type-k`, `--cache-type-v` | `--kv-cache-dtype` | `--kv-cache-dtype` | semantic analog, version-dependent | `-cq` (cache quant) |
| draft / speculative | DSpark / MTP / suffix | `-md` / `--model-draft` | `--speculative-model` + `--num-speculative-tokens` | `--speculative-algorithm` (EAGLE/nextn) | Medusa via config | semantic analog |
| prefix caching | `SLOT_KEEP` / `PREFIX_KEEP` | `--prompt-cache`, `--cache-reuse` | `--enable-prefix-caching` | radix cache by default, `--disable-radix-cache` | semantic analog (chunked prefill) | semantic analog |
| CUDA graphs | graph path in decode | no direct flag; own batch/graphs | default; `--enforce-eager` disables | default; `--disable-cuda-graph` | default in newer versions | default |

On dense models without MoE, section C (expert cache) and part of B (DSpark) may be empty — that is not a catalog failure.

---

## Gaps

What this catalog does not cover — so you do not look here for what is absent:

- KV cache: KV quantization and its effect on quality/speed as a separate lever.
- Continuous batching: fine-tuning batch size and prefill/decode policy.
- CUDA graphs: graph coverage by request shapes and where it breaks.
- Attention kernels: choosing and tuning flash/SDPA paths.
- Context-length math and KV pressure: memory calculation for context and slots.
- NUMA, hugepages, page-cache, mmap policy.
- CPU threads and pinning.
- GPU clock/power caps.
- NVLink/PCIe atomics and their effect on all-reduce.
- Multi-node and cross-machine TP.
- Multi-tenant interference: neighbors on card/disk/network.
- AMD and Apple (Metal) specifics.
- Weight-side work: quant/repack/merge as a separate branch.
- Formal quality gate beyond T=0 parity (metrics, not only sample match).

## What else we can hand over

Artifacts the team can reuse from this series (a promise, without invented numbers):

- Bench harness: same warmup, prompt set, median, and metrics log.
- Presets for hardware shapes: champion/stock on different card layouts.
- **Failure and incident journal**: what broke, symptom, how it was fixed.
- **“What did not work” list**: REJECT with reason, so it is not repeated; summary filter — [`DONT.md`](DONT.md).
- **Rollback recipes**: restore command to preset/tag for each series node.

---

## “Where to start” map on a new stand

```text
base model answers → pin engine tag → probe hardware → baseline
→ topology A02/A03 (GPU roles)
→ draft B01+B03+B05
→ cache/route C01+C03+C08
→ decode fuses D01+D02
→ if more tok/s needed and lossy is ok: E01 sweep (+ E03 substance)
→ if exact ≥ target: F01 only after P2P probe
→ pin champion preset (H08)
→ re-check champion after cold restart (H14)
```

Full headers of the original series (~140 EXP) can be kept locally in `EXPERIMENTS.md`; this file extracts **repeatable lever classes**, not a private stand log.
