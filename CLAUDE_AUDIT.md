# Audit + swing physics pass (2026-11-09)

## Foundation decision: WebSwingAuto

| | SwingGameOptimized | WebSwingAuto |
|---|---|---|
| Size | 1 script, ~250 lines | world.gd (2,400 lines) + 14 modular scripts |
| Rope | Constant pull toward anchor (grappling hook) | Pluggable solver (spring) + post-move constraint |
| Targeting | Center raycast, fixed fallback anchor | Scored candidates (height/forward/momentum/distance), rear shot |
| Extras | none | Wall crawl, web zip, Mixamo character, comic shading, telemetry, 8 tests |
| Git | not separately tracked (root main.gd is an identical copy) | on branch `animated-character`, 11 commits |
| Renderer | Compatibility (good) | **Forward+ (default)**: wrong for Iris Plus |

SwingGameOptimized has nothing WebSwingAuto lacks except the Compatibility
renderer setting. Its project.godot also has a corrupted section header at
the end (`[ï»¿[application]config]`), so its project name never loads.
It was left untouched.

## Problem found: the spring rope bleeds momentum

The legacy solver is a soft spring (strength 20, damping 5, force capped at
115). Holding a 20 m rope at 60 u/s needs ~180 u/s² of pull, so the spring
saturates, stretches to the 1.5 m safety limit, and then the hard correction
deletes outward velocity every tick. A Python replica of the solver showed:

- Free swing from horizontal, 10 s: **legacy loses ~84% of energy, pendulum ~0.6%**
- Fast swing at 60 u/s, 5 s: **legacy keeps ~1%, pendulum ~99.8%**

The high steering forces (30/42) were compensating for this by adding energy back.

## Changes (all in WebSwingAuto)

- `scripts/traversal/pendulum_rope_solver.gd` (new): rigid rope. Cancels
  outward velocity when taut, redirects a snap-taut into swing speed, and
  after the move puts the body back on the rope (move_and_collide, so no
  tunnelling) while rotating velocity to the tangent at full speed. It is now
  the default solver. The legacy spring solver is unchanged.
- `world.gd`
  - **F5** toggles pendulum vs legacy for side-by-side comparison (shown in F3 telemetry).
  - Rope physics uses a fixed body point (`rope_attach_height`), not the animated
    hand, so animation can't jitter the swing. The drawn web still starts at the hand.
  - Steering is applied before the rope constraint, so the rope has the final say.
  - Soft speed cap (`overspeed_deceleration`) replaces the hard clamp. Set it to 0 for the old clamp.
  - Small launch on a deliberate left-mouse release while moving fast (`release_boost_*`).
- `swing_tuning.gd`: new "Pendulum Rope" and "Swing Release" groups. All existing defaults unchanged.
- `project.godot`: added `swing_solver_toggle` (F5).
- `tests/test_pendulum_rope_solver.gd` (new):
  `Godot_v4.7.2-stable_win64.exe --headless --path WebSwingAuto -s tests/test_pendulum_rope_solver.gd`

Backups of the three edited files (including world.gd's uncommitted changes from
before this pass) are in `_claude_backup_2026-11-09/`.

## Tuning to try first

With a rope that no longer leaks energy, the old steering forces may now feel
too strong. Try lowering `swing_forward_force` and `swing_side_force` by about a third.
Also try a smaller `web_attach_yank_impulse`: a big inward yank makes the rope go
slack and then snap taut again.

## Next priorities (not done yet)

1. **Rendering for Iris Plus**: set `renderer/rendering_method="gl_compatibility"` in
   WebSwingAuto/project.godot. Turn off sun shadows (or limit them to a short distance).
   The city is around 225 buildings with about 10 unique meshes each, so roughly 2,000+
   draw calls, and comic mode adds outline copies on top. Shared BoxMesh resources or a
   MultiMesh per part type would cut that a lot.
2. **Deterministic city**: `randomize()` gives a new city every launch, which makes
   feel-tuning inconsistent. Use a fixed seed while tuning.
3. **Character assets**: the Mixamo FBX is 98 MB, with ten 0.4 to 22 MB textures that
   are duplicated across folders. VRAM-heavy for an integrated GPU, so downscale the
   textures to 1K.
4. **Targeting stickiness/hysteresis**, as described in the brief.


---

# Pass 2: USM feature pass (2026-11-09)

Researched Ultimate Spider-Man (2005) mechanics from guides and reviews, then built:

**Performance (Iris Plus)**
- Compatibility renderer, 1280x720 window, sun shadows off by default (F6 toggles them).
- The city is now `scripts/city/` (`CityLayout` + `CityStreamer`). Each chunk draws every
  building with about 6 MultiMesh draw calls; windows are drawn in the shader instead of
  around 1,500 window-band meshes. Near chunks (5x5) have collision; the far ring (to 4 chunks
  out) is visual-only and hidden by depth fog. The city is deterministic (fixed seed) and
  effectively endless.
- Ground is one shader plane (streets, sidewalks, lanes, crosswalks, plaza) that follows the
  player, with an infinite WorldBoundary collider.

**Swing**
- Tuned for the pendulum rope in `resources/default_swing_tuning.tres` (script defaults are
  unchanged, so the existing tests still pass).
- The rope auto-shortens to keep you off the street at the bottom of the arc.
- E while swinging gives a speed boost. Holding Space gives a higher jump.
- Sticky web targeting (`web_target_stickiness`) plus a world-space anchor marker.
- The web is a camera-facing ribbon, and released webs linger, droop and fade.

**Comic look**
- `comic_building.gdshader`: toon bands, halftone dots in shadow, inked floor lines,
  procedural lit/dark windows, roofs. The toon shader for characters gets halftone too.
- Comic blue sky, depth haze, thicker building outlines, onomatopoeia pop-ups, hit flashes,
  speed lines at high speed, spider-sense indicator.
- Skyline variety: districts, setback towers, supertalls with antennas, water towers,
  AC units and ledge caps.

**Animation**
- `procedural_pose_modifier.gd` (SkeletonModifier3D) layers code-driven poses over the Mixamo clips:
  the web arm reaches for the anchor, legs trail and tuck through the arc, and every combat move
  has a pose. The fallback procedural hero gets simple combat poses too.

**Combat** (`scripts/combat/`)
- USM-style punch strings, launcher, air juggles and spike, dive kick, web shot / yank-bash /
  web-dive / yank-toss, grab and throw with collateral, and dodge with a perfect-dodge
  slow-mo counter. Hitstop, combo counter, health bar with regen.
- Thugs (brawler, gunman, bruiser) telegraph attacks. At most 2 attack at once. They get
  knocked down and stand back up unless webbed while down, the core USM rule.
- `CrimeSpawner`: groups appear at intersections 60-150 m away, marked with a red "!".

**Tests added:** `test_city_layout.gd`, `test_combat.gd`. `test_comic_visual_mode.gd` was
updated for the streamed city.

Nothing in this pass was run in Godot here (there's no engine in this workspace). Run the
tests and the game, and report any errors.
