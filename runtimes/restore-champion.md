# Restore champion after stock A/B

1. Stop the inference service.
2. Restore env/unit from your saved `champion-*.env` (not the example — your filled copy).
3. If you swapped model shards for A/B, restore the champion shard and **repack** the engine pack.
4. Start service; wait for ready/health.
5. Confirm knobs: `parallel`, `RAM_SKIP`, `DRAFT_GPU`, reasoning default.
6. Run one short + one long-prefill probe before declaring restored.

Keep stock and champion presets as named files with a one-page `RESTORE.md` next to them.
