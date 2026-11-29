# Case: long cold prefill on DeepSeek Maya-S (p4 + DSpark on spare GPU)

Real incident write-up: an agent request with a ~175k-token prompt never reaches the first token;
the client disconnects on its own timeout.

Stand: two large cards (TP2) + spare card (draft and tail) + RAM expert tier, engine `maya-ds4`,
Maya-S quant, 1M context.

---

## EXP-124 — champion (BASELINE for this case)

- **Hypothesis:** `parallel=4` + DSpark blocks on the spare GPU give the best interactive feel for an agent.
- **Implementation:** `CUDA_VISIBLE_DEVICES=1,0,2`, `MAYA_DS4_TP=2`, `MAYA_DS4_PARALLEL=4`,
  `MAYA_DS4_DSPARK=on`, `DS4_DRAFT_GPU=2`, `MAYA_DS4_DRAFT_VRAM=96`, `MAYA_DS4_RAM_SKIP_W=0.25`.
  Layout `auto`: `CUDA0/1` — layers `[0,29]` TP2, `CUDA2` — layers `[30,42]` + head + DSpark blocks
  (1300 of 4224 tail experts in VRAM).
- **Result:** decode on a 400-token answer 94.9 / 112.7 tok/s, drafts `DSpark 233 of 291`,
  `254 of 329`. Cold prefill ~124k: 145 s (857 tok/s).
- **Decision:** BASELINE / champion.
- **Reflection:** decode numbers are the reference point. Prefill 174k stalled on the same layout.

## EXP-125 — “remove spare card from the split” (REJECT)

- **Hypothesis:** at `parallel>1` DSpark is supposedly off, so the spare only steals VRAM from the tail —
  and prefill waits on that card. Drop spare from `CUDA_VISIBLE_DEVICES` and turn `DSPARK` off.
- **Implementation:** `CUDA_VISIBLE_DEVICES=1,0`, `MAYA_DS4_GPU=1,0`, `MAYA_DS4_DSPARK=off`,
  `parallel=4` kept. Rollback: restore the saved preset from `bak-before-nosplit-spare-*`.
- **Result:** decode 39.3 / 40.6 / 44.8 tok/s, `DSpark 0 of 0`.
  Layout became `CUDA0 [0,40] + head + block 0`, `CUDA1 [0,42] + blocks 1,2`.
- **Decision:** REJECT.
- **Reflection:** **the hypothesis rested on a wrong quote.** The line
  “Above 1: no DSpark drafting, no KV streaming” belongs to the MiniMax-M3.1-Flash section, not DeepSeek.
  For DeepSeek, `src/ds4/ds4_main.cpp` and SETTINGS say multiple requests share a round, each with its own
  drafts (`draft_multi` / `step_multi_spec` / `verify_multi`).
  So `DSPARK=off` at `parallel=4` costs ~2.4× decode, and the hypothesis benefit was never checked —
  long prefill on the new layout was never run.

---

## Measured after rollback (EXP-124 + `MAYA_DS4_WATCHDOG_S=120`)

- `parallel=4`, DSpark `on` again, decode back: 94.9 / 112.7 tok/s.
- Cold prefill **124050 tokens in 144.7 s** (857 tok/s), **with no pause**.
- Then context appends 130k → 148k: each step 700–3500 tokens read in 1–6 s
  (200–620 tok/s). No hangs.
- `where it stopped` for the whole new session — zero lines: watchdog never fired because there was nothing to catch.

Conclusion: **cold prefill itself is stable**, and at this rate 174k should read in about 200 s.

## Timeline of the old stall (prompt 174 553 tokens)

From the log, `parallel=4`, DSpark on the tail spare (`[30,42] + head + blocks`):

| Moment | What happened |
|---|---|
| t≈0–24 s | normal reads in chunks of 4003–4096 tokens, ~670–800 tok/s |
| t=24…100 s | **progress froze at 150 640 tokens** — 76 s with no movement, then reading continued |
| t=21…90 s (next run) | **froze at 70 580 tokens** — 69 s with no movement |
| end | `stopped while reading the prompt of 174553 tokens, after 277341 ms` |
| repeats | same prompt: `after 297405 ms`, `after 305738 ms`, `after 109326 ms` |

So the engine **did not hard-lock**: after a pause it kept reading. But total
(pause + remaining read) hit 277–306 s, and the client cuts the connection earlier.

### Evidence boundaries

- **confirmed:** prefill runs in ~4k-token chunks at ~670–800 tok/s; at 174k that is
  physically ~200+ s of reading alone; older runs had 69–76 s pauses; the client disconnected
  at 271–306 s, often **before** prefill could finish even without pauses.
- **likely:** pauses are waits on a stage barrier after the large pair → tail spare
  (tail `[30,42]` holds only ~1300 of 4224 experts; the rest comes from RAM/disk), plus
  contention for one pipeline stage across several `parallel` conversations.
- **not checked:** exact pause site (need `where it stopped` from a watchdog set below
  the client timeout); contribution of DSpark blocks to VRAM shortage for tail experts;
  behavior on this rollback at 174k (only 124k was run).

## What to do next

1. **Client timeout** — cheapest fix: 300 s to read a 175k cold prompt without slots
   is normal, not an outage.
2. **Keep `WATCHDOG_S=120`** — on a pause the engine writes `where it stopped` (chunk and layer on each
   GPU) and exits; that line shows which stage was waited on.
3. **Try `DS4_CHUNK_AUTO=1`** — on layer-split the chunk is cut by group count so both groups
   stay busy; exactly against “large cards idle while spare finishes”.
4. **Thin spare tail without DSpark** (separate EXP, not p1): few layers (4–8) + head, dense
   expert-cache; compare cold prefill 174k vs EXP-124. Not 13 layers as in current `auto`.
5. **Engine patch** — only after a `where it stopped` line: the author already described a similar defect
   (#539, #494: “tensor-parallel group with one GPU spinning and the other idle”).
   Engine is MIT, `src/ds4` in a fork; building a fork is fine, but without a trace it is guessing.

## One-command rollback

```bash
sudo cp "$PRESET_DIR/ds4-champ-p4-turbo025-kiwi-effort-low.conf" "$UNIT_DROPIN/preset.conf"
sudo systemctl daemon-reload && sudo systemctl restart "$SERVICE"
```

Backups next to presets: `preset.conf.bak-before-nosplit-spare-*`, `preset.conf.bak-before-rollback-exp124-*`.
