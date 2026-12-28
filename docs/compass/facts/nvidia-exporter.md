# NVIDIA exporter

## nvidia-exporter-wakes-gpu

On paimon's modified RTX 4090 D 48 GB, querying all ~190 fields with `nvidia-smi` wakes the idle GPU from P8 (~20 W) into P0 (~47 W), and it does not return on its own. Querying only the 13 selected fields leaves it in P8.

- Context: 2026-12-27; RTX 4090 D 48 GB on paimon, `prometheus-nvidia-gpu-exporter`
- Evidence: measured on 2026-10-04: 64 scrapes of the 13-field query kept P8, while the first full-field query moved the card to P0
- Probe: `nvidia-smi --query-gpu=pstate --format=csv`
