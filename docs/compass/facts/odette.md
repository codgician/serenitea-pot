# odette

## odette-battery-power-loss

A high processor load on battery can cut all power to odette, including its embedded controller. The cause is unknown. Limiting the processor to 35 W on battery is a precaution; it is not proven to prevent the power loss.

- Context: 2026-09-25; HP Elite Dragonfly Chromebook, battery at 87%, processor limits of 15 W sustained and 55 W short-term
- Evidence: in a load test on four threads the machine lost power about 2.5 s after the battery current passed 8.9 A; the last sample showed 70 W from the battery and 49 W for the processor
