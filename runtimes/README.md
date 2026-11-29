# Runtimes / presets

Example profiles **without** host paths, keys, or machine names.

Fill in yourself:

- `$ENGINE_BIN` — path to the engine binary
- `$MODEL_PACK` — pack / model dir
- `$SLOT_DIR` — slot/prefix cache directory on fast disk
- `$GPU_ORDER` — PCI order for your topology

| file | role |
|---|---|
| `stock-baseline.env.example` | “out of the box” / installer-like |
| `champion-interactive.env.example` | interactive: turbo + parallel + draft on spare GPU |
| `restore-champion.md` | checklist to restore after a stock A/B |

These are templates. Copy into your local unit drop-in / `.env`.
