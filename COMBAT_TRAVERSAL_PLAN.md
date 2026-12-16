# Tether: combat and traversal plan

Drafted 2026-11-15. Target project: `WebSwingAuto/` (Godot 4.7, GDScript, gl_compatibility, integrated-GPU budget).

Tether is a rooftop courier with wrist-mounted cable launchers. The rope you swing on is a **line** (or cable) everywhere in the player-facing game. Internal identifiers keep their older `web` names.

Status: **Phases 1, 2 and 3 are implemented. Phases 4 to 6 are planned.**

## 1. Pillars

### Traversal and street combat (already in the build)
| Pillar | State |
|---|---|
| The line must hit real buildings; hold R2, pendulum arcs, speed boost, swing-jump | Done (`world.gd`, pendulum solver) |
| Line zip burst (L2+R2) | Done |
| Short punch/kick strings, launcher, air juggle, dive kick | Done (`combat_controller.gd`) |
| Bind a downed thug with cable or he gets back up | Done (`thug.gd`) |
| Line yank/bash/toss, grab and throw with collateral | Done |
| Reflex dodge window (slow-mo counter) | Done |
| Ambient city crime with beacons | Done (`crime_spawner.gd`) |
| Comic panel look, onomatopoeia | Done |
| Lock-on, chain strike, two forms | **Done (phases 1 and 2)** |
| Timed swing release for extra distance | **Done (phase 3)** |
| Wall sprint and swing kick | **Done (phase 3)** |
| Combat on walls and in the air | Planned (phase 4) |
| XP, upgrades, races and combat tours | Planned (phase 5) |

## 2. The idea

Two forms, one traversal rule set.

- **Flow** is the default: precise, fast, single-target. Cable shots bind thugs (three to wrap one, one to keep a downed thug down). Passive health regeneration.
- **Surge** is the heavy form on the form-switch button: slow, wide cable-whip attacks, armour through light hits, a charged leap, a ground pound, and health restored by a **siphon** on a downed, bound or held thug instead of regenerating. No cable wrap; thugs stay down by siphon or knockout.
- **Chain strike** is the connective tissue. It works from the ground, the air, a swing and a wall, in both forms, and it is what lets a fight move between the three arenas (ground, air, wall).
- **Traversal rules stay authoritative** (the line hits buildings, pendulum physics, the controller layout). New moves add only what does not fight those rules: wall sprint, swing kick, lock-on.
- **Side activities (races) feed an XP and upgrade loop.** Upgrades are stat boosts, never gates: every move is available from the start.

## 3. Controls (controller layout kept; only free buttons and free contexts are used)

| Input | Before | After |
|---|---|---|
| L3 (stick click) / Tab | unused | **Form switch** (Flow / Surge) |
| Hold L2 / V | line modifier | line modifier **and hard lock-on**; right-stick flick switches target while held |
| L2+Circle / V+F | line dive | **Chain strike**; X on contact = bounce, repeat to chain |
| Square while swinging | boost | **swing kick** if an enemy is ahead in range, else boost (phase 3) |
| L1 / Shift on a wall | nothing | **wall sprint** (hold) (phase 3) |
| L2 tap, L2+Square, L2+Circle on a wall | nothing (combat off) | line shot, yank-up, chain strike from the wall (phase 4) |
| X hold on the ground, Surge | higher jump | **charged leap** (release to launch) |
| Triangle in the air, Surge | dive kick | **ground pound** |
| R1, Surge, on a downed/bound/held thug | grab | **siphon** (defeats him, restores health) |

Tap L2 stays a line shot. Everything else is unchanged.

## 4. Phases

Each phase leaves the game playable and all headless tests green. New logic goes in new files, with pure math split out so it can be unit tested; `world.gd` only gets thin hooks.

### Phase 1: Lock-on and chain strike (implemented)
Files: `scripts/combat/lock_on.gd`, `scripts/combat/web_strike_math.gd`, `tests/test_lock_on.gd`, `tests/test_web_strike.gd`.

- **Soft lock**: the enemy the targeting would pick is shown with a reticle (one reused node).
- **Hard lock**: while `combat_web` is held the target is frozen; all targeted moves use it; a right-stick flick past 0.6 (re-arm below 0.3) moves to the next target in that screen direction. The lock drops when the target is defeated, out of `lock_break_range`, or L2 is released.
- **Camera**: with a hard lock on the ground or in the air (never while swinging) the camera yaw eases toward the line from player to target, limited to `lock_camera_yaw_rate`. Right-stick yaw is used for target switching while locked.
- **Chain strike** replaces the untimed dive:
  - Starts from the ground, the air, a swing (releases the line first) or a wall (exits wall traversal with a push off the normal).
  - Flight at `web_strike_speed`, with a cable strand to the target.
  - **Bounce window**: pressing `jump` in the last `web_strike_bounce_window` seconds before contact (or within `web_strike_bounce_grace` after) gives a bounce: hit, hitstop, short slow-mo, player launched up and back, jumps restored, `strike_chain += 1`.
  - No press: normal kick hit, small recoil, chain resets. Early press: the bounce is spent; normal hit.
  - Each consecutive bounce adds `web_strike_chain_damage_bonus` (capped). The next strike prefers a different enemy. The chain resets on landing for longer than `web_strike_chain_reset_time`, on taking a hit, or on a non-bounced strike.
  - Bruisers guard an un-bounced strike (reduced damage, no knockdown, longer recoil). A bounced strike breaks the guard.
  - HUD: "STRIKE xN" beside the combo counter while the chain is 2 or more.
- Pure functions in `web_strike_math.gd`: `time_to_contact`, `is_in_bounce_window`, `chain_damage_multiplier`, `pick_switch_target`, `bounce_velocity`.

### Phase 2: Flow and Surge forms (implemented)
Files: `scripts/combat/suit_controller.gd` (state, switch rules, modifiers), `scripts/combat/surge_moves.gd` (move tables), `scripts/presentation/suit_tint.gd`, `scripts/presentation/hero_identity.gd` (names and palette), `tests/test_suits.gd`.

- `suit_switch` input action: joypad button 7 (L3) and Tab.
- The switch is instant, allowed in any state except `hurt` and `grab`, `suit_switch_cooldown` 0.4 s. It keeps the current string index and combo count, pushes back enemies within `suit_switch_burst_radius` with a small stagger, and the next hit within `suit_swap_bonus_window` gets `suit_swap_damage_multiplier`.
- **Surge moveset** (same dictionary format as `GROUND_STRING`):
  - Square string: 3 hits, slower startup, all `area`, longer reach, finisher is a radial whip slam with knockdown.
  - Triangle on the ground: whip uppercut that launches every enemy in the area.
  - Triangle in the air: **ground pound**. Dive straight down; on landing a shockwave knocks down everything within `ground_pound_radius`, scaled by fall height; heavy camera shake.
  - L2 tap: whip lash. Ranged damage and stagger; no cable wrap.
  - L2+Square: yank and slam (small area knockdown).
  - L2+Triangle: multi-yank, up to 3 enemies launched.
  - L2+Circle: chain strike, heavier. Bruisers do not guard it; a bounce adds a landing shockwave.
  - R1: grab as usual, plus **siphon** on a downed, bound or held thug (defeats him and restores `siphon_heal`).
- **Surge rules**: `surge_damage_multiplier` 1.3; armour against hits below `surge_armor_threshold` damage (damage still taken, no hurt stun); no passive regen; ground speed x0.9; no cable wrap.
- **Charged leap**: on the ground in Surge, holding `jump` charges up to `charged_leap_time`; release launches at `jump_force * lerp(1.0, charged_leap_max_scale, charge)` along the stick direction. A tap shorter than `charged_leap_tap_time` is a normal jump. Flow's instant jump is untouched.
- **Hard landing**: falling faster than `landing_shake_full_fall_speed` in Surge gives a small damaging shockwave.
- **Presentation**: the hero is teal with amber accents and charcoal trim in Flow. In Surge the materials tween over 0.15 s to bright electric gold with a cyan rim. The procedural fallback hero is tinted the same way. HUD: the ring-and-hook emblem beside the health bar turns teal to gold and the health fill turns gold; a short "SURGE!" / "FLOW!" pop word on switch. The line is amber in Flow and bright gold-white in Surge.

### Phase 3: Traversal blend (implemented)
Touches `world.gd`, `wall_crawl_controller.gd`, `wall_crawl_tuning.gd`, `swing_tuning.gd`, `combat_tuning.gd`, `combat_controller.gd`. New: `scripts/traversal/swing_release_math.gd`, `scripts/traversal/wall_sprint_math.gd`, `scripts/combat/swing_kick_math.gd`, `tests/test_swing_release.gd` (also covers swing kick target selection), `tests/test_wall_sprint.gd`.

Tuning: `perfect_release_min_degrees` 20, `perfect_release_max_degrees` 60, `perfect_release_boost` 9, `perfect_release_jump_hold_bonus` 0.25 (`swing_tuning.gd`); `wall_sprint_speed` 24, `wall_sprint_acceleration` 120, `wall_sprint_min_input` 0.3, `wall_sprint_vault_forward` 9, `wall_sprint_vault_min_up` 12, `wall_sprint_jump_tangent_retention` 1.0 (`wall_crawl_tuning.gd`); `swing_kick_range` 26, `swing_kick_cone_degrees` 50 (`combat_tuning.gd`). A timed release scales the boost by a 0.5 to 1.0 quality (best in the middle of the window).

- **Timed swing release**: releasing (R2 up, or X hop) while past the bottom of the arc and rising between `perfect_release_min_degrees` and `perfect_release_max_degrees` above horizontal gives `perfect_release_boost` along the velocity, a small FX pop and a slightly longer `jump_hold` float. Outside the window the existing flat boost applies. Pure function: `release_quality(velocity, anchor_to_player) -> 0..1`.
- **Wall sprint**: on a wall, holding `combat_dodge` (L1 / Shift) with stick input moves at `wall_sprint_speed` with `wall_sprint_acceleration`. Sprinting off the top keeps the upward speed (a momentum vault bigger than the current crest hop). A wall jump out of a sprint keeps the tangent velocity. Presentation uses the wall-run clip. Dodge is not triggered while on a wall.
- **Swing kick**: Square while swinging with a targetable enemy inside `swing_kick_range` and within `swing_kick_cone_degrees` of the velocity releases the line and starts a chain strike that inherits the swing speed (minimum `web_strike_speed`). No enemy: speed boost as today.
- **Wall to chain strike**: handled in phase 1.

### Phase 4: Wall and air arena combat (planned)
- Combat input is no longer fully cancelled on walls. Allowed while wall crawling: L2 lock-on, L2 tap (line shot / whip lash), L2+Square (**yank-up**: the thug is pulled up to the wall, hit, and falls; fall damage on landing as with thrown thugs), L2+Circle (chain strike off the wall). Square and Triangle alone stay disabled on walls.
- `is_player_reachable`: gunmen keep shooting at a wall-crawling player within their range (walls stop being a free safe spot). Melee thugs still cannot reach.
- **Air chains**: a bounced chain strike on a `LAUNCHED` enemy keeps him in juggle state and counts toward the chain, so launcher into strike into strike works as an aerial combo.
- Camera: lock-on framing also applies on walls, with the existing wall camera limits.
- New test: `tests/test_wall_combat.gd`.

### Phase 5: Progression and side activities (planned)
New: `scripts/progression/progression.gd` (XP, levels, upgrade state, saved to `user://progression.cfg` the way `display_settings.gd` saves), `scripts/progression/upgrade_catalog.gd`, `scripts/activities/race_course.gd`, `scripts/activities/race_spawner.gd`, tests for each.

- **XP sources**: thug defeated, crime stopped, combo tier reached, bounce chain length, race medal.
- **Combo tiers** (shown under the hit counter): 5 / 12 / 25 / 40 hits give a tier name and an XP multiplier.
- **Upgrades** (pause menu, new "UPGRADES" page, three columns: Flow, Surge, Traversal; three ranks each; stat boosts only), for example: line shot strength, strike chain cap, reflex-dodge window, whip reach, ground pound radius, siphon heal, swing boost, wall sprint speed, charged leap height. Upgrades apply as multipliers read through one function so the tuning resources stay untouched.
- **Races**: a start marker (a distinct beacon, blue "R") appears on a rooftop 80 to 200 m away. Touching it starts a course of 8 to 12 checkpoint rings placed over streets and rooftops from `CityLayout` (deterministic per start cell). HUD timer, next-ring arrow (reuses the objective arrow), gold/silver/bronze by time, XP by medal. Leaving the course by more than 150 m or pressing reset cancels. At most one race marker exists; rings are one shared mesh with at most 3 visible at once.
- Minimap shows the race marker.

### Phase 6: Polish, docs, benchmark (planned)
- README controls, `get_controls_text()`, `input_display.gd` labels and `test_controller_layout.gd` updated for every new binding.
- `run_checks.bat` lists every new test.
- `run_benchmark.bat` before and after; no regression beyond 3% in average FPS or 1% lows.
- `CLAUDE_AUDIT.md` gets a "Pass 3" section.

## 5. Constraints for every phase

- Integrated GPU budget: no new lights, no new full-screen passes, no per-frame allocations in hot paths, reuse `comic_fx` strands/words/flashes and shared meshes and materials.
- Script defaults in `swing_tuning.gd` are test fixtures: do not change existing defaults. Add new exported values with defaults; tune feel in the `.tres` files only when needed.
- All new tuning goes in `combat_tuning.gd` (combat, forms) or the traversal tuning resources, grouped with `@export_group`.
- Existing behaviour and existing tests must keep working; a test is changed only when the plan deliberately changes that behaviour, and the change is called out.
- Keyboard and controller must both reach every new move.
- `Engine.time_scale` is owned by `CombatController._process`; new slow-mo goes through the same two timestamps.
- Hero name, form names, pop words and palette live in `scripts/presentation/hero_identity.gd` so they are easy to change.

## 6. Risks

| Risk | Mitigation |
|---|---|
| L2 as both modifier and lock makes tap line shots feel delayed | Lock engages on press, the line shot still fires on release with no combo used |
| Right stick used for target switching while L2 is held takes camera yaw away | Only yaw is taken, only while a hard lock exists; pitch stays manual |
| Surge trivialises fights | No cable wrap, no regen, slower; bruiser and gunman numbers scale with crime tiers in phase 5 if needed |
| `world.gd` keeps growing | New systems live in their own scripts; world gets hooks only |
| Charged leap latency | Surge only; Flow's jump is unchanged |
| Race rings cost draw calls | One shared mesh, 3 visible at most |
