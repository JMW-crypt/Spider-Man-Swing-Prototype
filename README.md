# Tether: Swing Prototype

A Godot-based rope-swinging prototype. You play **Tether**, a rooftop courier with wrist-mounted cable launchers, swinging on a **line** between real city buildings. See `COMBAT_TRAVERSAL_PLAN.md` for the roadmap.

## Features
- Physics-based swinging
- Custom city generation
- Character movement
- Experimental traversal mechanics

## Controls
Press **H** in game to show this list.

**PlayStation controller (PS2-style layout)**
- **Left stick:** move, relative to the camera (up = away, down = toward the camera, sideways = run across the screen). Tether turns to face where they run.
- **Right stick:** camera (**R3** recentres). On foot the camera only turns when you move the right stick; while swinging it follows the swing.
- **✕:** jump / double jump (hold for higher). While swinging: let go with a hop.
- **R2 (hold):** line swing; keep holding to grab the next anchor. The line favours buildings within about 45 degrees of where you're heading and never grabs one behind you. **L2+R2:** line zip, a forward burst.
- **□:** punch combo. While swinging: speed boost, or **swing kick** if an enemy is ahead in range (releases the line and starts a Line Strike that keeps your swing speed). **△:** kick (launcher on the ground, dive kick in the air) / climb line while swinging.
- **○:** wall crawl. In a fight (thugs nearby, not on a wall): line shot, same as tapping L2.
- **L2:** line shot (tap). **Hold L2:** hard lock-on (reticle on the target; flick the right stick to switch target, the camera swings toward it). **L2+□:** yank & bash. **L2+△:** yank & kick. **L2 + back on the stick:** yank & toss.
- **L2+○:** Line Strike: zip to the locked enemy. Press **✕** just before contact to bounce off and chain to the next enemy (each bounce adds damage; "STRIKE xN" shows the chain). Bruisers guard an un-bounced strike. Works from the ground, the air, a swing and a wall.
- **L3 (click the left stick):** switch form, **Flow** or **Surge**. Flow: fast and precise, binds downed thugs with cable, passive regeneration. Surge: slow wide cable-whip attacks, 1.3x damage, armor against light hits, no passive regeneration, **L2** is a whip lash (no cable wrap), hold **✕** on the ground to charge a leap (release to launch), **△** in the air is a ground pound, **R1** on a downed, bound or held thug siphons him (defeats him and heals you).
- **R1:** grab the nearest thug; **R1** again (or any attack button) throws him toward the left stick, or straight ahead if the stick is centred. Thrown thugs bowl over their friends.
- **L1:** dodge. Dodge on the reflex warning for slow-mo and bonus counter damage. **On a wall, hold L1 with the left stick:** wall sprint (faster than a crawl; running off the top keeps your upward speed, and a wall jump out of a sprint keeps your sideways speed). Dodge does not fire on a wall.
- **Timed release:** let go of the line (R2 up, or ✕ hop) while past the bottom of the arc and still rising (roughly 20 to 60 degrees above level) for an extra burst of speed and a slightly longer float. Any other release keeps the small flat boost.
- **Start:** pause and controls. **D-pad down:** show/hide the controller input display (D-pad up/left/right still move).

**Keyboard and mouse**

**Movement**
- **WASD:** Move, steer swings, crawl on walls.
- **Space:** Jump (hold for a higher jump), double jump, climb your line while swinging, wall jump.
- **Walls:** Grab automatically when you move into one. **F** detaches; while swinging, **F** lines you to a nearby wall.

**Line**
- **Hold / release left mouse:** Swing / let go (the line lingers and droops after release).
- **Double-click:** Line zip. **Q + click:** Line a building behind you. **Right mouse:** Emergency release.
- **E while swinging:** Speed boost, or swing kick if an enemy is ahead in range. Let go of the line while rising for a timed boost.

**Combat** (street crime appears around the city, marked by a red **!**)
- **E:** Punch combo (4 hits; the last knocks down). In the air near a thug: air juggle combo.
- **C:** Launcher kick (press **Space** right after to leap up and juggle). In the air: dive kick.
- **V** (or **F** when thugs are nearby): Line shot. Three shots bind a thug in cable; bind a *downed* thug and he stays down.
- **Hold V:** hard lock-on (mouse wheel switches target while held). **V+E:** Line yank & bash. **V+C:** Line yank & kick. **V+S:** Line yank & toss.
- **V+F:** Line Strike (zip to the locked enemy; press **Space** just before contact to bounce and chain; also from a swing or a wall).
- **Tab:** switch form (Flow / Surge). Surge: slow wide cable-whip attacks, armor, **V** is a whip lash, hold **Space** on the ground = charged leap, **C** in the air = ground pound, **G** on a downed, bound or held thug = siphon (defeats him, heals you).
- **G:** Grab a thug; **G** again (or any attack key) throws him the way you're steering. Thrown thugs bowl over their friends.
- **Left Shift:** Dodge. Dodge on the reflex warning for slow-mo and bonus counter damage. On a wall, hold **Shift** while moving to wall sprint (no dodge on a wall).

**Other**
- **Mouse wheel:** Orbit camera. **R:** Reset. **F3:** Telemetry. **F4:** Comic / plain visuals. **F7:** Controller input display (for recordings).
- **Pause menu (Start / Esc):** 3D resolution (AUTO renders at most 85%) and FPS cap (60 / 30 / unlimited), saved between sessions.

**Performance tools**
- `run_benchmark.bat [label] [scale]` runs a scripted 60 s route (run, swing, wall crawl, fight) and appends FPS, 1% lows, hitches, draw calls and memory to `benchmark_log.txt`. `run_benchmark.bat soak 0.85 600` is a 10-minute leak check. `run_checks.bat bench` adds a benchmark after the tests.
- The hero's animations are cached in `%APPDATA%\Godot\app_userdata\WebSwingAuto\anim_cache\`; delete that folder to force a rebuild (it also rebuilds by itself when the clips or the presentation script change).
- **F5:** Pendulum / legacy swing physics. **F6:** Sun shadows (off by default for integrated GPUs).

## Roadmap
- Better line physics
- Momentum system
- Building collision improvements
- Larger city
