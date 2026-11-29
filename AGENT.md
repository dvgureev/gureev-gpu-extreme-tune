# AGENT.md — acceleration contract

This file is mandatory for any agent running a series on someone else’s VM.

## Goal

Maximize decode (tok/s after TTFT) on the installed inference stack without breaking the service without a rollback.

Default numeric goal: **≥ +50%** over the measured baseline on the same benchmark.  
If the ceiling is lower — record the ceiling; do not swap the metric.

Also record **prefill** (tok/s or wall for N prompt tokens): speeding decode at the cost of dead prefill is usually REJECT for interactive use.

## Workflow

1. Read `README.md`, this file, `docs/METHODOLOGY.md`, `docs/APPROACHES.md`, `docs/DONT.md`.
2. Probe hardware: `bash scripts/probe-hardware.sh > HARDWARE.md` (or equivalent).
3. Identify the engine and entrypoint (systemd unit / compose / binary). Do not guess.
4. Measure baseline (warmup + scored runs). Record in `EXPERIMENTS.md` as EXP-000.
5. Copy `templates/EXPERIMENTS.md` → `EXPERIMENTS.md` in the stand working copy (raw logs need not be committed).
6. Experiment with HIR. One EXP = one hypothesis. Before a dubious step — filter with `docs/DONT.md`.
7. Package the best KEEP as a preset under `runtimes/` (no secrets). A durable failure → a row in `docs/DONT.md`.

## Metrics

Minimum in every scored run:

- `decode_tok_s` — median and peak over N≥3 (preferably 6) after warmup
- `ttft_s` / prefill rate on the same prompt class
- `parity` / substance — if the goal is lossless; otherwise mark `lossy` explicitly
- expert/KV cache hit, if the engine exposes it

Compare only apple-to-apple: same `max_tokens`, temperature (usually 0 for parity), same prompt set.

## Allowed

- Change runtime env / args, GPU order, draft placement, cache knobs, parallel slots
- Build/update the engine from public upstream tags
- Write measurement scripts and presets
- Anything within **this VM** that does not leak outward or break other hosts

## Forbidden

- Put into git / outbound chat: API keys, passwords, private URLs with tokens, personal absolute host paths
- Change production without rollback
- Treat handshake / a single curl as proof of success
- Drive two controllers of the same routing table / GPU-role state at once without an owner

## Stop conditions

Stop and ask a human if:

- rollback is unclear
- primary is unstable and the backup / previous preset is unchecked
- host reboot / firmware / BAR resize / BIOS change is needed — only with explicit consent
- live config diverges from git and the owner of the divergence is unknown

## End-of-series report format

- baseline vs champion (numbers + date)
- KEEP / REJECT / BASELINE table
- path to the preset
- what was not checked
- risk and one-command rollback
