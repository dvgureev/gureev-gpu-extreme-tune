# TASK — speed up inference on this VM

Ready-made agent brief. Clone the repository **onto the machine that hosts the inference engine**, then tell the agent: **Read TASK.md and follow it.** (Do not paste this whole file unless your tool cannot open workspace files.)

The approaches catalogue was built on a **DeepSeek + Project Maya** (`maya-ds4`) series. On another engine or a dense model, transfer the lever **meaning** (table in `docs/APPROACHES.md`); do not copy flags blindly. Do not start the series without a working base model.

```text
Your task is to maximize inference speed on this VM.

1. Read AGENT.md, docs/METHODOLOGY.md, docs/APPROACHES.md (checklist + portability table), and docs/DONT.md (where not to go).
2. Capture full hardware info (scripts/probe-hardware.sh or equivalent).
3. Find the engine and entrypoint (systemd unit / compose / binary). Do not guess.
4. Confirm the engine exists and works:
   - if inference is already up — determine version (tag/commit), write it in the journal;
   - if there is no engine or it is older than v1.1.85 — install Project Maya from its own docs: https://github.com/mw00/project-maya (releases https://github.com/mw00/project-maya/releases), settings https://github.com/mw00/project-maya/blob/main/docs/SETTINGS.md;
   - if installing Maya, first show the human the version, install commands, and disk space for model + cache; wait for consent, then install;
   - readiness check: /health returns ok, a short prompt returns an answer, **the base model is installed and answering**. Do not measure baseline without this.
5. Measure baseline on the same benchmark you will use later (decode tok/s, TTFT / prefill wall, draft acceptance if available).
6. Set a goal: at least +50% over current baseline (decode tok/s after TTFT; also record prefill tok/s and wall for N prompt tokens).
7. Run experiments. Each one follows HIR in EXPERIMENTS.md: hypothesis, implementation, result, decision, reflection. One lever at a time.
8. Use docs/APPROACHES.md and docs/DONT.md. Another series' KEEP/REJECT is a guide; within this VM you may do anything except leaking secrets. On a non-Maya engine, find the analogue by meaning.
9. Before every production change, save the previous config and write a one-line rollback command.
10. At the end deliver: best stable preset, KEEP / REJECT / BASELINE table, preset path, what was not checked, risk, and how to roll back.

Experiment log → EXPERIMENTS.md. Paths → docs/APPROACHES.md; filter → docs/DONT.md.
```

## What the agent needs from you

- **VM access** with rights to restart the service, or a human who will restart on the agent’s command. If there is no engine, the agent will install Maya itself — but only after your consent on version, commands, and disk space.
- **Engine version**: Maya tag/commit; the agent records it in the journal before the first measurement.
- **Base model**: which one (dense or MoE), format and quant (GGUF / EXL3 / pack), and its name in the engine — that is how the agent finds files and the entrypoint.
- **Benchmark**: one prompt (or set), `max_tokens`, `temperature`, repeat count. The same before and after.
- **Goal**: tok/s you need on your working prompt class, and what matters more — decode, TTFT, or throughput across several conversations.
- **Bounds**: whether lossy levers (turbo/skip) are allowed, whether weights may change, whether multiple services on the VM may be touched.

The agent should not lack a path to the engine, launch config, model directory, or cache location — it finds those and shows them to you before edits.

## Stop conditions (agent must stop and ask)

- engine is not installed, and the human did not consent to install and disk space for the model;
- rollback is unclear;
- baseline is unstable and the previous preset was not saved;
- host reboot, BIOS, firmware, or BAR resize is required;
- other production services live on the VM and the change would affect them;
- live config diverges from documentation and the owner of the divergence is unknown.

## End-of-series report format

- baseline vs champion: numbers and date;
- KEEP / REJECT / BASELINE table;
- path to the preset;
- what was not checked;
- risk and one-command rollback.

## Limitation of liability

The repository and agent provide a **method and examples**, not a guarantee. You make any runtime edits **at your own risk**, on your VM, under your responsibility. Authors are not liable for downtime, data loss, quality regression, hardware cost, or anything else. **Prefer running the series on a separate VM**, not on a host that already runs production.
