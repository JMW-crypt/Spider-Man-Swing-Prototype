# Development log

## Stage 1: rope catches and web targeting (2026-12-15)

Branch `feature/momentum-and-targeting`, from `animated-character` at `eb5e7c8`. Addresses issue #1.

### Rope catches (implemented, tested)
- **Cause:** a catch almost straight away from the anchor has no meaningful tangent. The old code normalized it anyway, so no drift meant a dead stop and 0.1 units/s of drift became a 48 to 60 units/s sideways launch. The pre-move step kept 80% of redirected speed and the post-move step kept 100%.
- **Change:** both steps use one function, `PendulumRopeSolver.resolve_catch()`. Within 30 degrees of straight out, the line slips: it pays out and brakes the outward speed at 150 units/s^2 while gravity and steering bend the path into a swing. Beyond 30 degrees a catch redirects along the tangent as before.
- **New tuning:** `pendulum_payout_angle_degrees` (30; 0 turns slipping off) and `pendulum_payout_deceleration` (150).
- **Changed tuning:** `pendulum_snap_tangent_retention` is now 1.0 in `default_swing_tuning.tres`. The 0.8 script default now applies to both steps, and most fast catches used to go through the 100% step, so 1.0 keeps ordinary catches feeling the same.

### Web targeting (implemented, tested)
- **Cause:** angle, distance and line of sight were measured from the animated hand. The pose moved one test anchor from 44.3 to 46.5 degrees, across the 45 degree cone edge.
- **Change:** targeting measures from the same fixed body point as the rope physics. Assisted targeting uses an anchor outside the cone only when no visible one is inside it. Aiming directly at a building still works.

### Test changes
- New: `tests/test_rope_catch.gd`.
- `test_web_facing.gd`: existing threshold untouched; added a check that moving the hand does not change the anchor.
- `test_pendulum_rope_solver.gd`: one assertion expected 100% retention after the move with tuning that says 80%. It now sets 1.0 explicitly, and a second assertion covers 0.8.

## Proposed next (not started)
1. Stage 2, combat momentum: entry-speed snapshot, directional strike rebound, buffered catch, single owner for the L2+R2 chord.
2. Stage 3, walls and rooftops: wall combat, precision point launch.
3. Stage 4, camera and building collision.
