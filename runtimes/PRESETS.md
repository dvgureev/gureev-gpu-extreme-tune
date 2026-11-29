# PRESETS — reference stand profile (no secrets)

Templates in `runtimes/*.env.example` are generic. Here are the **actual** unit drop-ins from one stand
(two large cards + one spare, Maya-S, engine `maya-ds4`). No host paths or machine names:
placeholders only, as in [`runtimes/README.md`](README.md).

Preset variable prefix is `MAYA_DS4_*`; the engine reads the same flags through the launch wrapper.

---

## champion = EXP-124 (DeepSeek, `parallel=4`, DSpark on spare GPU)

Preset file: `ds4-champ-p4-turbo025-kiwi-effort-low.conf`
(copy in `ds4-champ-p4-turbo025-kiwi-effort-low.maya-ds4.json`).

```ini
[Service]
ExecStart=
ExecStart=$ENGINE_RUNNER
Environment=CUDA_DEVICE_ORDER=PCI_BUS_ID
Environment=CUDA_VISIBLE_DEVICES=1,0,2
Environment=MAYA_DS4_GPU=1,0,2
Environment=MAYA_DS4_EXE=$ENGINE_BIN
Environment=MAYA_DS4_MAX_CONTEXT=1048576
Environment=MAYA_DS4_VISION=on
Environment=MAYA_DS4_DSPARK=on
Environment=MAYA_DS4_TP_GGUF_UNEVEN=1
Environment=DS4_TP_GGUF_UNEVEN=1
Environment=MAYA_DS4_SUFFIX_DRAFT=5
Environment=MAYA_DS4_LOOKUP_TRUST=1
Environment=DS4_LOOKUP_TRUST=1
Environment=MAYA_DS4_SLOT_KEEP=1
Environment=MAYA_DS4_SLOT_DIR=$SLOT_DIR
Environment=MAYA_DS4_SLOT_DAYS=7
Environment=MAYA_DS4_SLOT_GB=64
Environment=MAYA_DS4_SLOT_CAP=8
Environment=MAYA_DS4_PREFIX_KEEP=4
Environment=MAYA_DS4_PREFIX_GB=8
Environment=MAYA_DS4_WATCHDOG_S=120
Environment=MAYA_DS4_ARENA_THP=1
Environment=DS4_ENGRAM_RAM=1
Environment=DS4_ENGRAM_CACHE_MB=0
Environment=DS4_Q8MV_TC=1
Environment=MAYA_GLM_SFX_RESCAN=32768
Environment=MAYA_DS4_TRUST_MATCH=8
Environment=DS4_CACHE_MARGIN=1.05
Environment=DS4_CACHE_BONUS=0.5
Environment=DS4_CACHE_INFLIGHT=8
Environment=MAYA_DS4_ROUTE_MARGIN=0.05
Environment=DS4_ROUTE_MARGIN=0.05
Environment=MAYA_POOL_FULL_DRAFT=1
Environment=MAYA_DS4_DRAFT_COST=1
Environment=DS4_DRAFT_COST=1
Environment=MAYA_DS4_DECODE_TRIM=15
Environment=DS4_DECODE_TRIM=15
Environment=MAYA_DS4_HC_MIX_SPLIT=2
Environment=MAYA_DS4_ABLATE=$ABLATE_FILE
Environment=MAYA_DS4_HOST_FREE_TP=1
Environment=DS4_HOST_FREE_TP=1
Environment=MAYA_DS4_ABLATE_DEFAULT=off
Environment=MAYA_DS4_TP=2
Environment=MAYA_DS4_PARALLEL=4
Environment=DS4_AR2_DECODE=2
Environment=MAYA_DS4_RAM_SKIP_W=0.25
Environment=DS4_RAM_SKIP_W=0.25
Environment=DS4_DRAFT_GPU=2
Environment=MAYA_DS4_DRAFT_VRAM=96
Environment=DS4_DRAFT_VRAM=96
Environment=MAYA_DS4_REASONING_EFFORT=low
```

Delta from the base champion file: only `MAYA_DS4_WATCHDOG_S=120` (was 600, to catch
`where it stopped` before the client cuts the connection).

### Layout produced by `auto`

| device | what |
|---|---|
| `CUDA0`, `CUDA1` (two large cards) | layers `[0,29]`, tensor parallel 2, ~36–39 GB experts per card |
| `CUDA2` (spare) | layers `[30,42]` + head + DSpark blocks 0,1,2; 1300 of 4224 experts in VRAM |

### Measurements (this stand)

- decode 400 tokens: **94.9 → 112.7 tok/s** (warmup → scored), DSpark `233 of 291`, `254 of 329`.
- cold prefill **124 050 tokens in 144.7 s** (857 tok/s) — no pauses.
- context appends 130k–148k: 1–6 s per step, 200–620 tok/s.

Long cold prefill 174k is a client-timeout issue, not an engine one; see
[CASE-DS4-PREFILL-STALL.md](../docs/CASE-DS4-PREFILL-STALL.md).

---

## REJECT preset EXP-125 (for lessons)

`ds4-champ-p4-nosplit3090-turbo025-kiwi-effort-low.conf`: from champion, removed
spare from `CUDA_VISIBLE_DEVICES` (left `1,0`), `MAYA_DS4_GPU=1,0`, `DSPARK=off`.

Yields decode **39–45 tok/s** — almost 2.4× slower, because DeepSeek keeps DSpark
even at `parallel>1`, and the “DSpark is dead under parallel” hypothesis came from another model’s SETTINGS section.
Useful as a demo: **do not disable draft because of a line from another model’s section.**

---

## Not checked

- cold prefill **174k on this exact rollback** (only 124k was run).
- `DS4_CHUNK_AUTO=1` on layer-split (hypothesis against stage pauses).
- thin spare tail without DSpark (4–8 layers + head).
