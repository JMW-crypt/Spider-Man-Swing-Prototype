# Test results

Last run 2026-12-15, Godot 4.7.2 stable, Windows 11, with the local character assets present.

## Automated (headless)
| Version | Normal timing | `--fixed-fps 60` |
|---|---|---|
| Before (`eb5e7c8`) | 28 of 28 passed | 27 of 28; `test_web_facing` failed with 5 of 8 |
| Stage 1 | 29 of 29 passed | 29 of 29 passed |

The new checks were also run against the old behaviour. The targeting check fails with the old `world.gd`, and the rope test fails with slipping turned off.

## Straight-out catch in the real game
Main scene, rendered, scripted: 60 units/s directly away from the anchor on a 20 unit line.

| | Before | Stage 1 |
|---|---|---|
| First tick, no drift | 48 units/s straight down | 60 units/s, still forward |
| First tick, 0.1 drift | 47 down and 9 sideways | 60 units/s, still forward |
| Largest one-tick loss while braking | n/a | 2.5 units/s |
| Speed after 20 ticks | 57 | 14 |

The last row is the trade-off: a straight-out catch now costs speed over about a third of a second.

## Ordinary swinging (40 random starts, 10 s each, main scene, headless)
| | Before | Stage 1 |
|---|---|---|
| Mean speed (standard error) | 49.0 (1.3) | 49.2 (1.5) |
| Time touching a wall | 8.2% | 8.9% |
| Time on a line | 61.1% | 64.3% |
| Time slipping | n/a | 0.33% |

No meaningful difference. Single routes diverge widely after the first different anchor, so one route is not evidence either way.

## Partially tested
- **Visuals:** recordings of both versions were sampled as still frames. Model, line and swing poses render. Animation blending, clipping and hand contact were not examined in detail.

## Not tested
- Physical controller (none connected), hand-played keyboard and mouse, audio, and how the change feels to a player.
- The whole game at 30 or 120 physics ticks. Only the isolated rope solver was compared at 30, 60 and 120 (within 5%).
