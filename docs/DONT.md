# Where not to go (and how to re-check)

Filter before HIR. [`APPROACHES.md`](APPROACHES.md) says **what to turn**. This file says **where not to go without a re-check**, or the series burns hours on a false hypothesis.

Format: **don’t → why → how to re-check**. From a real DeepSeek + Maya series; on another engine the meaning is the same, flags are analogues.

Agent: before an EXP that matches a row below, run the “re-check” column first. If the fact does not match — you may try; if it matches — REJECT without a full scored run, or change the hypothesis.

---

## Documentation and hypothesis

| id | don’t | why | how to re-check |
|---|---|---|---|
| X01 | Quote SETTINGS / README from the **wrong model family** | MiniMax “Above 1: no DSpark” is not about DeepSeek; turning draft off at `parallel=4` made decode ~2.4× slower | Open the SETTINGS section **for your model**; verify in code/log (`draft_multi` / acceptance ≠ 0 at N>1) |
| X02 | Change GPU layout “because the docs say so” without a baseline on the current cmdline | Defaults and families diverge; live cmdline beats README | Capture current unit/env, one scored run, then change one lever |
| X03 | Call “engine hung” on a long cold prefill | Client cuts the connection before the wall lower bound (`tokens / tok_s`); the engine may continue after a pause | Compute the lower bound; raise client timeout; read journal / `where it stopped`, not only HTTP disconnect. Case: [CASE-DS4-PREFILL-STALL.md](CASE-DS4-PREFILL-STALL.md) |
| X04 | “Fix” prefill by disabling draft without running a long prompt on the new layout | EXP-125: hypothesis was about prefill, only decode was measured — benefit unchecked | Any EXP whose hypothesis is about prefill must include a prefill measurement at the same N tokens |

## Topology and draft

| id | don’t | why | how to re-check |
|---|---|---|---|
| X05 | Three unequal cards in one TP | Sync cost often kills the win; spare is better as draft/tail | Compare TP2+spare vs all-in-TP on the same benchmark (decode **and** TTFT) |
| X06 | Enable peer all-reduce / AR_P2P without a peer matrix | P2P=NS → BLOCKED or silent degradation | `cudaDeviceCanAccessPeer` / analogue **before** enabling; PCIe LnkSta, not Cap |
| X07 | Kill DSpark / speculative only because `parallel>1` | On DeepSeek multi-spec lives at N>1; on another model — only after X01 | Log: drafts `N of M` under parallel; if 0/0, then an off hypothesis is fair |
| X08 | Put draft on the lead GPU “for speed” without a long-prefill probe | Frees spare, but mid-prefill / UI latency can worsen | Short decode + cold prefill ≥ working N; watch idle on stages |
| X09 | Asymmetric draft VRAM densify “by eye” | Fragile: thrash / OOM on one card | 3× reconfirm without restart; VRAM free on each GPU |

## Cache, slots, disk

| id | don’t | why | how to re-check |
|---|---|---|---|
| X10 | Turn CACHE_MARGIN / route when expert hit is already ≥~95% | Nowhere to grow; noise instead of signal | Audit hit % first; if high — look for bottleneck in draft/verify/topology |
| X11 | Keep every chain slot on disk | Mid-chain burns NVMe with no win for “continue from the tail” | first+last policy: [PLAN-SLOT-CHAIN.md](PLAN-SLOT-CHAIN.md); watch `SLOT_DIR` size |
| X12 | Promise “instant repeat prefill” without slot/prefix on fast disk | Without persist every cold pays full wall again | Same prompt again: TTFT ≪ cold; otherwise cache is not working |

## Measurement and quality

| id | don’t | why | how to re-check |
|---|---|---|---|
| X13 | KEEP from one run / without warmup | Draft@hot GPU and cache add noise | Protocol H01/H02: learn + scored; median, not one peak |
| X14 | Compare turbo/lossy to an exact goal without a label | Different quality classes; “+tok/s” lies | Explicit `lossy` mark; substance / T=0 gate separately (E03) |
| X15 | Treat series on different engine tags as one row | Kernels and defaults shift | Pin tag in the journal; after a bump — full board remeasure |
| X16 | Turn five flags in one EXP | Unknown what helped / what killed | One lever or an explicit package with one hypothesis + one-line rollback |

## Platform and process

| id | don’t | why | how to re-check |
|---|---|---|---|
| X17 | BIOS / ReBAR / reboot “while we’re at it” | Stop condition; you can lose access | Only with explicit consent; soft levers A–E first |
| X18 | Change production without a saved preset | No rollback → series stops | `cp` preset / drop-in **before** the edit; rollback command in the journal |
| X19 | Put host paths, keys, absolute `$HOME` in git | Leak + other people’s clones break | Placeholders `$ENGINE_BIN`, `$SLOT_DIR`; secrets only locally |
| X20 | Patch the engine without `where it stopped` / a trace | Guessing from other people’s issue symptoms | Watchdog below client timeout; stage/layer line; then fork |

---

## How to use in a series

1. Have an EXP idea → skim X01–X20.
2. Match a row → run “how to re-check”.
3. Fact disproves the don’t → EXP is allowed; note in Reflection why XNN did not apply.
4. Fact confirms → skip full scored; REJECT or change the hypothesis.
5. New durable failure → add a row here (same format), not only KEEP in APPROACHES.

Related write-ups: [CASE-DS4-PREFILL-STALL.md](CASE-DS4-PREFILL-STALL.md), REJECT preset in [`runtimes/PRESETS.md`](../runtimes/PRESETS.md).
