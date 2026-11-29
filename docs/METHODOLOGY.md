# HIR methodology

Every experiment is a card with four blocks. Without them the result cannot be compared and you cannot learn from another series.

## Card template

```markdown
## EXP-NNN — short title

- **Engine / driver:** binary and GPU driver versions
- **Hypothesis:** what we change and why it should raise decode or prefill
- **Implementation:** exact flags/env; one-line rollback command
- **Result:** numbers (median, peak, geX/N), prefill, parity/substance
- **Decision:** KEEP | REJECT | BASELINE | BLOCKED
- **Reflection:** what we learned; next lever or closed branch
```

## Rules

### Hypothesis

One cause. Not “tweak everything”. Allowed: “a package of three bit-exact fuses the engine docs call equivalent”.

### Implementation

- Save the previous preset (`presets/before-EXP-NNN.conf`).
- Change the minimum surface needed to test the hypothesis.
- After the change — `health` / ready, then warmup, then scored.

### Check

- Warmup (learn) and scored are different runs; do not merge them into one median without a label.
- For lossless: T=0 parity or a documented soft-exact criterion.
- For interactive: prefill on an “agent-sized” prompt (≥10k–60k), not only a short hello.

### Reflection

Write explicitly:

- **confirmed** — direct measurement
- **likely** — indirect
- **not checked** — no data

REJECT is as valuable as KEEP: it shrinks the search space.

## Quality classes

| class | meaning |
|---|---|
| `bit-exact` / `true-exact` | same tokens as the reference at T=0 |
| `soft-exact` | allowed fuse/skip within engine policy |
| `turbo` / `lossy` | deliberate skip (e.g. RAM expert skip) for speed |

Do not compare a turbo median to an exact goal without marking the class.

## Parallelism and cache

`parallel>1` can **hurt** single-stream decode while raising throughput. For one interactive user, TTFT + single-slot decode + prefix cache hit often matter more. Record both modes if the goal is unclear.

**Before guessing about `parallel`, check the model family.** On DeepSeek (`ds4`) drafts still live at `parallel>1`: requests share a round with their own windows (`draft_multi`, `step_multi_spec`, `verify_multi`). The line “Above 1: no DSpark drafting” appears in the MiniMax section and does not apply to DeepSeek.

**Client disconnect ≠ engine hang.** First compute the lower bound: cold prefill of 175k at 670–800 tok/s is ~200+ s of reading alone. If the client cuts at 271–306 s, it may not have finished even without pauses. Real case study — [CASE-DS4-PREFILL-STALL.md](CASE-DS4-PREFILL-STALL.md).

## Hardware as part of the hypothesis

Before engine levers, capture:

- GPU list, VRAM, compute capability, peer-to-peer matrix
- PCIe generation/width *fact* (LnkSta), not only LnkCap
- host RAM / free / swap
- NUMA, if present

Many “magic” flags (peer all-reduce, draft on another card) hit P2P=NS or a narrow BAR — that is `BLOCKED`, not a software-hypothesis `REJECT`.
