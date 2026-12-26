# ⛄️ Odette

HP Elite Dragonfly Chromebook, running NixOS.

## Deployment

```bash
sudo nixos-rebuild switch --flake .#odette
```

When the SOF firmware, its topology or the audio UCM changes, install for the next boot and restart instead:

```bash
sudo nixos-rebuild boot --flake .#odette
sudo reboot
```

## Test audio processing

These checks need no audio hardware:

```bash
nix build --no-link -L \
  .#nixosConfigurations.odette.pkgs.redrix.cras-dsp \
  .#nixosConfigurations.odette.pkgs.redrix.check-graphs
```
