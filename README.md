# gureev-gpu-extreme-tune

**v1.0.0** · 2026-11-29

**Squeeze the most out of the hardware you already have — and hand that lever to others.**

By [gureev.ai](https://gureev.ai) · Dmitry Gureev, author of *Digital Thinking: The Hidden Artifacts Method for Capturing Expert Work and Scaling It with AI* (English edition coming soon on Amazon). Russian editions: [*Цифровое мышление в бизнесе*](https://www.mann-ivanov-ferber.ru/catalog/product/cifrovoe-myslenie-v-biznese/) and the follow-up [*Цифровое знание в бизнесе*](https://www.mann-ivanov-ferber.ru/catalog/product/cifrovoe-znanie-v-biznese/) (Russian only).

## Benchmark (OpenCode, 2026-11-29)

Runtime tuning on DeepSeek + Maya, without changing the model or weights. speed-svc report over OpenCode steps:

| measurement | before (base) | after (turbo) | gain |
|---|---|---|---|
| controlled streaming | ~74 tok/s | ~94–96 tok/s | **+27…+30%** |
| paired A/B, short / medium / long | — | — | **+25…+33%** |
| paired A/B, reasoning | — | — | **~+58%** |
| live OpenCode sessions (median) | ~60 tok/s | ~89 tok/s | rough (~+48%; period volumes differ) |

One-rig reference, not a promise for yours. Method below.

## Two levers, not one

People usually chase inference speed in the **weights**: LoRA, quant, merge, abliteration, another checkpoint. That is the first lever, and everyone sees it.

There is a second lever almost nobody touches — **the runtime itself**. Where to place layers and the draft model, how many slots and prefix caches to keep in RAM and on fast disk, how MoE experts rotate, how many parallel conversations to allow, what chunk size to use for long prefill, which order cards enter tensor-parallel. A stock engine is universal and gives “good out-of-the-box speed”, but your box is specific: VRAM, card count and generation, PCIe, host RAM, CPU, P2P matrix. A specialized stack such as [Project Maya](https://github.com/mw00/project-maya) is already faster than a typical llama.cpp / vLLM profile, yet there is still headroom once you tune it for *this* topology.

**How do you give that second lever to people?** Not “here is a flag, try it” and not “trust a benchmark on someone else’s GPU”. You need a repeatable loop an agent can run on any heterogeneous GPU box:

1. **Goal** — set by a human: how many tok/s on their benchmark.
2. **Hardware** — agent inventories cards, VRAM, PCIe fact, P2P, RAM.
3. **Baseline** — the same benchmark you will use later; without it you cannot measure gain.
4. **Experiment journal** — hypothesis → implementation → check → reflection, one lever at a time.
5. **Champion** — best stable preset plus one-line rollback.

This repository is that loop turned into a repeatable method: **100+** approaches and levers, run by an agent against a numeric goal.

## What it was proven on, and how to reuse on another model

The series ran on **DeepSeek Maya** — Project Maya (`maya-ds4`), MoE GGUF Maya-class, heterogeneous multi-GPU. The method itself is model-agnostic: it is the **second lever** on top of an already working engine.

How to repeat:

1. First a **base model** already works on your engine — dense or MoE, GGUF / EXL3 / any format. `/health` is ok, one short prompt returns an answer.
2. Take a **baseline** on your benchmark — without it you cannot measure gain.
3. Then take levers from [`docs/APPROACHES.md`](docs/APPROACHES.md) **by analogy**: each row is a lever *class*; the concrete flag is in the portability table. On a dense model some MoE/DSpark levers simply do not exist — that is fine.

Where to get an engine and a model — [`docs/RELATED.md`](docs/RELATED.md).

## Why this helps people

- **Speed without retraining weights.** Runtime levers do not change the model, quant, or pack — only how the engine runs them.
- **Measurable baseline vs champion.** Every step is compared on one benchmark, so “faster” is a number, not a feeling.
- **Presets for your hardware.** The same method yields different champions for different cards and topologies; you transfer the procedure, not the flags.
- **Safe rollback.** Every experiment keeps the previous preset and a restore command; prod is not left on an experiment.
- **Reusable journal.** HIR format and the approaches catalogue survive the series; the next team learns from your KEEP and REJECT.

## Already proven in this series

- [`docs/CASE-DS4-PREFILL-STALL.md`](docs/CASE-DS4-PREFILL-STALL.md) — long cold prefill: the client disconnects on timeout before the engine finishes reading the prompt; stage pauses and evidence boundaries.
- [`docs/PLAN-SLOT-CHAIN.md`](docs/PLAN-SLOT-CHAIN.md) — conversation-chain cache policy: **implemented and live** in an engine fork. Disk keeps the first link (system + tools) and the last full slot of the chain; mid-chain snapshots are deleted when a new one is written. The policy is general — repeatable on any engine with a similar slot cache.

---

## Install Maya first, then run this repository

This series is an **overlay on a working engine**. Nothing works until the VM has Project Maya of the required version up: the agent tunes a running engine; it does not build Maya from scratch for you.

Order:

1. **Install Project Maya** on the VM using its own docs and confirm the service comes up and answers `/health`.
   - Repo: [github.com/mw00/project-maya](https://github.com/mw00/project-maya)
   - Releases/tags: [releases](https://github.com/mw00/project-maya/releases) — this series used **v1.1.85** (early runs on v1.1.70); take at least that
   - Engine settings: [docs/SETTINGS.md](https://github.com/mw00/project-maya/blob/main/docs/SETTINGS.md) — all `MAYA_*` / `DS4_*` levers
   - Install and first start: `README.md` and `setup.py` in that repo
2. **Download a model** in a pack format the engine reads (for DeepSeek — Maya-GGUF, e.g. [peasantsmith/DeepSeek-V4.1-Flash-1017-Maya-GGUF](https://huggingface.co/peasantsmith/DeepSeek-V4.1-Flash-1017-Maya-GGUF)), and check one short-prompt reply.
3. **Take a baseline**: one short generation and one long cold prompt; write the numbers down.
4. **Only then clone this repository** onto the same VM (next section — one prompt to the agent).
5. If you plan an engine patch (as in [`docs/PLAN-SLOT-CHAIN.md`](docs/PLAN-SLOT-CHAIN.md)), build a fork from sources — patches live in the Maya tree, not in this repo.

The agent must record the engine version in the journal first: levers and defaults move between tags; you cannot compare series across tags blindly.

## How to use this

Best shape: **do not paste a long prompt**. Clone the repo on the inference VM, open an agent in that directory, and tell it to read [`TASK.md`](TASK.md) and run it. `TASK.md` already contains the full brief (read docs → probe → baseline → HIR series → champion + rollback). If Maya is missing, the task tells the agent to propose install and wait for your consent.

```bash
git clone https://github.com/dvgureev/gureev-gpu-extreme-tune.git
cd gureev-gpu-extreme-tune
```

Then **one** agent goal (prefer Goal / long-running goal mode, not a one-shot chat):

| tool | how |
|---|---|
| Cursor | New **Goal** → `Read TASK.md and follow it.` |
| Claude Code | `claude "Read TASK.md and follow it."` |

That is enough. In goal mode the agent keeps the series alive across steps. It loads `TASK.md`, then `AGENT.md`, methodology, approaches, and DONT on its own — you do not assemble the task text by hand.

The `+50%` goal inside `TASK.md` is **pressure**, not a guarantee. On an already finely tuned stack the ceiling may be lower; the journal is still valuable: it shows where you hit the wall and why.

---

## What’s inside

| path | why |
|---|---|
| [`TASK.md`](TASK.md) | ready agent task: what to clone, what to run, what we need from you |
| [`docs/RELATED.md`](docs/RELATED.md) | where to get the engine and model before this series |
| [`AGENT.md`](AGENT.md) | agent contract: goal, metrics, stop conditions |
| [`docs/METHODOLOGY.md`](docs/METHODOLOGY.md) | HIR: hypothesis / implementation / result / reflection |
| [`docs/APPROACHES.md`](docs/APPROACHES.md) | lever catalogue: what to change, how to check, portability, gaps |
| [`docs/DONT.md`](docs/DONT.md) | where not to go and how to re-check (series antipatterns) |
| [`docs/CASE-DS4-PREFILL-STALL.md`](docs/CASE-DS4-PREFILL-STALL.md) | case study: long cold prefill, stage pauses, client timeout |
| [`docs/PLAN-SLOT-CHAIN.md`](docs/PLAN-SLOT-CHAIN.md) | DS4 chain cache: first link + last slot, no mid-chain on disk |
| [`runtimes/`](runtimes/) | preset examples (champion / stock) without secrets or host paths; stand numbers in [`runtimes/PRESETS.md`](runtimes/PRESETS.md) |
| [`templates/EXPERIMENTS.md`](templates/EXPERIMENTS.md) | empty journal for your series |
| [`scripts/probe-hardware.sh`](scripts/probe-hardware.sh) | hardware and GPU topology probe |
| `LICENSE` | MIT — free use, forks, and commercial use with notice preserved |

## Principles

1. **One lever at a time** (or an explicit package with one hypothesis).
2. **Same benchmark** before and after (same prompt, T, max tokens, warmup protocol).
3. **KEEP only if** the median rises *and* quality/parity stay within your goal bounds (lossy turbo ≠ bit-exact).
4. **Always rollback** — previous preset / git tag / backup.
5. **No secrets in git** — API keys, tokens, personal absolute host paths stay local.
6. **Heterogeneous GPU** — card roles (TP / draft / spare) beat “everything in one `--tensor-parallel`”.
7. **REJECT is as valuable as KEEP** — it shrinks the search space for the next team.

## Disclaimer

README numbers are a reference from one stand and one model. Your gain depends on quants, PCIe, P2P, driver, and how good the baseline already is out of the box. This repository teaches a *method*; it does not sell a magic flag.

**No liability.** You make all runtime changes and experiments **at your own risk**: downtime, service crashes, cache loss, quality regression, or hardware cost are possible. Authors and contributors give no warranties and accept no responsibility for outcomes.

**Prefer a separate VM**, not a host with production load: the agent restarts the engine and changes its config, and the service may be unavailable during the series.

## License

MIT, see [`LICENSE`](LICENSE). By using the repository you accept the disclaimer above: everything at your own risk, no warranties.
