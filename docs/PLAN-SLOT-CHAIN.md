# Plan: Maya DS4 conversation-chain cache

**Status: IMPLEMENTED** — implemented and live in the engine fork.

The engine is MIT. The patch is in the slot writer `src/ds4/ds4_main.cpp`; the fork was built from that source and restarted on the stand. Binary and source backups from before the patch were kept nearby.
Below — the heuristic, live knobs, smoke, and rollback.

Where to get the engine for the patch:

- [Project Maya upstream](https://github.com/mw00/project-maya) — sources, `src/ds4/ds4_main.cpp`.
- [Releases](https://github.com/mw00/project-maya/releases) — this series ran **v1.1.85**; the patched fork was built from it.
- [docs/SETTINGS.md](https://github.com/mw00/project-maya/blob/main/docs/SETTINGS.md) — default `SLOT_*` and `PREFIX_*` values the heuristic works with.
- Build and run — `README.md` and `setup.py` in the Maya tree.

The patch is not a separate project or package: it is a change in the Maya tree, built the same way as a normal engine. Clone upstream at the needed tag, apply the changes from the “Heuristic” section to the slot-write path, build `maya-ds4`, and replace the binary in your unit. The full list of changed functions and lines is in “What changes in the code” below.

## Heuristic (as in the patch)

On-disk chain = shared token **head** of length ≥ `MAYA_DS4_PREFIX_MIN` (live 1024, same floor as shared start / `PREFIX_KEEP`).

1. Strict supersession unchanged: a slot whose tokens are a prefix of the new one is still removed in `slot_put`.
2. Additionally `slot_drop_chain_disk`: when writing a new full state (after `slot_put` for neighbors already on disk; after `slot_write_file` for a just-spilled one), other **disk** `slot-*.bin` files whose LCP with the new one is ≥ `PREFIX_MIN` are deleted. RAM `--parallel` slots are not touched.
3. First link (system+tools): still `PREFIX_KEEP` in RAM; the patch also writes `prefix-<fnv>.bin`+`.meta` under `SLOT_DIR` and loads them at start (the old loader only looks at `slot-*`).
4. `SLOT_GB` remains a shared LRU safety valve.

Live knobs (no preset change in this step): `SLOT_KEEP=1`, `SLOT_CAP=8`, `SLOT_GB=64`, `SLOT_DAYS=7`, `SLOT_DIR=$SLOT_DIR`, `PREFIX_KEEP=4`, `PREFIX_GB=8`.

## Smoke

Long system (>PREFIX_MIN), chain continuation, eviction by pad chats until spill to disk. In the service journal:

- `dropped 1 earlier disk conversation(s) of the same chain (shared head >= 1024 tokens)` (several times per session)
- `prefix-*.bin` appeared on disk (shared start); weight pack and ablate were not touched

Full end-to-end “exactly one mid-chain file per chain” was not isolated from neighboring flood chains in one short smoke; policy is confirmed by eviction lines and growth of `prefix-*`.

## Rollback

```bash
sudo cp "$ENGINE_BIN_BAK" "$ENGINE_BIN"
sudo systemctl restart "$SERVICE"
# optional source restore:
# sudo cp "$ENGINE_SRC_BAK" "$ENGINE_SRC"
```

The old binary skips `prefix-*` files. Do not blindly wipe the slot directory or model weights.

---

Below — the original plan (checked against the live host before the patch).

Live process (before the patch): engine service, `--parallel 4`, model pack in `$MODEL_PACK`, ablate in `$ABLATE_FILE`. Do not delete or move those two paths.

Settings from the drop-in preset (over defaults in `docs/SETTINGS.md`):

| Variable | Now | Default in SETTINGS | Where it lands |
| --- | --- | --- | --- |
| `MAYA_DS4_SLOT_KEEP` | 1 | off | slots live across requests and across restarts |
| `MAYA_DS4_SLOT_CAP` | 8 | 4 | how many full states to keep in RAM |
| `MAYA_DS4_SLOT_GB` | 64 | 16 | directory ceiling by sum of `.bin` |
| `MAYA_DS4_SLOT_DAYS` | 7 | 7 | at start, drop a slot unused for that long |
| `MAYA_DS4_SLOT_DIR` | `$SLOT_DIR` | `<pack>/slots` | `.bin` + `.meta` pair |
| `MAYA_DS4_PREFIX_KEEP` | 4 | 2 | shared system+tools starts in RAM |
| `MAYA_DS4_PREFIX_GB` | 8 | 2 | their RAM ceiling |
| `MAYA_DS4_PREFIX_MIN` | unset, so 1024 | 1024 | shorter starts are not stored |

`--parallel 4` holds up to four conversations in the model. `SLOT_CAP=8` holds up to eight full KV in RAM. Beyond that, the least recently used goes to disk as a whole. On disk before cleanup there was about 65 GiB, typically tens of megabytes per snapshot, some files hundreds of megabytes. `PREFIX_KEEP` does not write into that directory (before the patch).

Cold prefill and client timeout are a separate topic, already recorded in `docs/CASE-DS4-PREFILL-STALL.md`. This file is only about chain cache.

## What the engine already did (before the patch)

Code: `src/ds4/ds4_main.cpp` (functions near `slot_put`, `slot_drop`, `slot_take`, `prefix_keep`). Project license MIT.

1. A request that does not continue a conversation already in the model first saves that conversation whole (`slot_save`: window rings, compressor tails, compressed KV). This is a full snapshot, not “first link + answer”.
2. The slot with the longest matching token prefix is taken back (`slot_take`). Otherwise the least recently used is evicted.
3. When a new state is saved, an earlier slot is removed from disk only if its tokens are a strict prefix of the new ones (`slot_put` near line 1135, `slot_drop` removes `.bin` and `.meta`). A head-on continuation, byte-for-byte longer than the previous prompt, does not accumulate an intermediate file.
4. The shared start of the system prompt and tool declarations (`prefix_keep`, SHARED STARTS comment) is stored separately and only in RAM. It is not written to disk. A restart forgets it. Images are not part of such a start. Ablate state is also not put into a slot (`slot_put` exits if `m.ablating()`).
5. After each write, `SLOT_GB` drops the least recently used files in the directory except the one just written. This is a shared byte LRU with no notion of “chain”. A quiet conversation can be dropped while a noisy one accumulates intermediate snapshots.
6. File name is `slot-<milliseconds>-<seq>.bin`. There is no chain id in the name. `.meta` holds model identity, tokens, size, checkpoints, and image marks.

## Gap (closed by the patch)

The load is a chain: request N continues N-1; forks are rare. In the first hours after process start, many pairs newer than start remained in the directory; some `.meta` were already touched by the new process. Strict prefix did not collapse them.

So the next agent prompt often is not a literal continuation of saved tokens: different history render, reasoning, tool result, neighboring `--parallel`. The engine then keeps every evicted conversation whole. `PREFIX_KEEP` only saves a repeat of the same system+tools in this process’s RAM and does not replace the last full snapshot.

`SLOT_CAP` and `SLOT_GB` do not close this gap. They can only shrink the pile. They cannot keep “first link + last answer” and drop the middle of one chain.

## Policy (done by the patch)

Five rules:

1. Keep the first link (system instruction + tool declarations) separately: one snapshot per such start. RAM `PREFIX_KEEP` + disk `prefix-*`.
2. On disk, each chain keeps only the last full slot — state after the last answer.
3. Delete intermediate full snapshots of the same chain when writing a new one. A chain is a shared head ≥ `PREFIX_MIN`, even if the middle tokens are no longer a strict prefix.
4. A rare fork does not look for an intermediate snapshot: it takes the first link and recomputes the new tail.
5. Leave `SLOT_GB` as a space safety valve, not a chain rule. The live model pack and ablate file are not part of slot cleanup.

## What changes in the code

The patch is small and local, in one file of the Maya tree, `src/ds4/ds4_main.cpp`:

1. **New function `slot_drop_chain_disk`.** On disk, finds `slot-*.bin` whose shared token prefix with the new state is ≥ `PREFIX_MIN`, and deletes them with `.meta`.
2. **Call from `slot_put`.** After the usual strict-prefix neighbor drop — another pass over disk slots of the same chain.
3. **Call from `slot_write_file`.** When a conversation was just spilled to disk, intermediate snapshots of that same chain are removed immediately so they do not accumulate.
4. **`prefix-*.bin` on disk.** `prefix_keep` (RAM, SHARED STARTS comment) additionally writes the shared start under `SLOT_DIR` and loads it at start; the old loader only looks at `slot-*`, so the old binary simply skips the new files.
5. **Nothing in the model.** `.bin` format, weights, `--parallel`, `SLOT_CAP`/`SLOT_GB`/`SLOT_DAYS` are unchanged. Ablate state, as before, is not put into a slot.

Hence the rollback: replace the binary with the previous one and restart the service; the old engine ignores `prefix-*` files.

## Status

**Implemented and live** in one engine fork on the stand: patch in the slot writer, fork built and restarted, disk keeps the first link and the last full slot, intermediate snapshots are removed. The policy is general: it can be repeated on any engine with a slot/prefix cache and a notion of a “shared token head”.

## What was already done on disk and is not part of the plan

One-shot cleanup: only conversation records were deleted (the GLM directory and DS4 pairs whose both `.bin` and `.meta` were older than the current service process start). Pairs the process had already touched, and the weight pack, were not deleted. This is one-shot cleanup, not a new cache policy.
