#!/usr/bin/env bash
# Read-only hardware probe for extreme-tune journals.
# Safe to run; prints to stdout. Redirect to HARDWARE.md on the bench host.
set -euo pipefail

echo "# HARDWARE probe"
echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
# strip the host line before publishing (machine name is not part of the method)
echo "host: $(hostname 2>/dev/null || echo unknown)"
echo

echo "## CPU"
if command -v lscpu >/dev/null; then
  lscpu | grep -E 'Model name|Socket|Core|Thread|NUMA|Flags' | head -40
else
  uname -a
fi
echo

echo "## Memory"
if command -v free >/dev/null; then
  free -h
fi
grep -E 'MemTotal|MemAvailable|SwapTotal' /proc/meminfo 2>/dev/null || true
echo

echo "## GPUs (nvidia-smi)"
if command -v nvidia-smi >/dev/null; then
  nvidia-smi --query-gpu=index,name,memory.total,pci.bus_id,driver_version,compute_cap --format=csv
  echo
  echo "### Topology"
  nvidia-smi topo -m 2>/dev/null || true
  echo
  echo "### Persistence / clocks (summary)"
  nvidia-smi -q | grep -E 'Product Name|PCIe|Link Gen|Link Width|BAR1|Persistence' | head -80
else
  echo "nvidia-smi not found"
fi
echo

echo "## PCIe LnkSta (sysfs, if present)"
for d in /sys/bus/pci/devices/*/current_link_speed; do
  [ -f "$d" ] || continue
  dev=$(dirname "$d")
  # only print NVIDIA devices when class/vendor known
  if [ -f "$dev/vendor" ] && grep -qi '0x10de' "$dev/vendor" 2>/dev/null; then
    echo "$(basename "$dev"): speed=$(cat "$dev/current_link_speed" 2>/dev/null) width=$(cat "$dev/current_link_width" 2>/dev/null) max_speed=$(cat "$dev/max_link_speed" 2>/dev/null) max_width=$(cat "$dev/max_link_width" 2>/dev/null)"
  fi
done
echo

echo "## CUDA peer access (optional short probe)"
if command -v python3 >/dev/null; then
  python3 - <<'PY' 2>/dev/null || echo "skip peer probe"
try:
    import torch
except Exception as e:
    print("torch unavailable:", e)
    raise SystemExit(0)
n = torch.cuda.device_count()
print("device_count", n)
for i in range(n):
    for j in range(n):
        if i == j:
            continue
        ok = torch.cuda.can_access_peer(i, j)
        print(f"can_access_peer {i}->{j}: {ok}")
PY
fi
echo

echo "## Block devices (size only)"
lsblk -o NAME,SIZE,TYPE,MOUNTPOINT 2>/dev/null | head -40 || true
echo
echo "done."
