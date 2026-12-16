# Known issues

## Open
- **No webs at spawn.** The spawn plaza is 140 units wide and webs reach 60, so nothing is in range until you leave the middle. This explains the zero-attach spawn runs in issue #1. It is a level design question, not a targeting bug.
- **Two of the eight headings in `test_web_facing.gd` cannot pass.** A scan of 744 rays on each found no legal anchor in the cone; both fly toward the plaza. 6 of 8 is the maximum for those positions.
- **Straight-out catches lose speed.** This is deliberate, but the 30 degree angle and 150 braking are untested by a player.
- **Air drag after release (from reading the code).** With the stick neutral, air control pulls horizontal speed toward zero at 14 units/s^2 per axis, and toward 28 units/s with the stick held. This probably costs more momentum than any catch.
- **L2+R2 can fire a stray line shot (from reading the code, not reproduced).** It needs both pressed on the same physics tick and R2 released by the next one.
- **Strike contact zeroes velocity,** so a timed bounce ignores the speed you arrived with. Planned for Stage 2.
- **Two small textures leak on exit.** Present before Stage 1.

## Missing from GitHub on purpose
Character models and converted animations stay local. A fresh clone uses the procedural fallback hero, so visual checks need the local machine.
