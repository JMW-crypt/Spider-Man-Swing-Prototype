# Spider-Man Swing Prototype

A Godot-based web swinging prototype inspired by Spider-Man 2.

## Features
- Physics-based swinging
- Custom city generation
- Character movement
- Experimental traversal mechanics

## Controls
Press **H** in game to show this list.

**PlayStation controller (Ultimate Spider-Man PS2 layout)**
- **Left stick:** move, relative to the camera (up = away, down = toward the camera, sideways = run across the screen). Spidey turns to face where he runs.
- **Right stick:** camera (**R3** recentres). On foot the camera only turns when you move the right stick; while swinging it follows the swing.
- **✕:** jump / double jump (hold for higher). While swinging: let go with a hop.
- **R2 (hold):** web swing; keep holding to grab the next anchor. Webs favour buildings within about 45 degrees of where you're heading and never grab one behind you. **L2+R2:** web zip, a forward burst.
- **□:** punch combo / speed boost while swinging. **△:** kick (launcher on the ground, dive kick in the air) / climb web while swinging.
- **○:** wall crawl. In a fight (thugs nearby, not on a wall): web shot, same as tapping L2.
- **L2:** web shot. **L2+□:** yank & bash. **L2+△:** yank & kick. **L2+○:** web dive. **L2 + back on the stick:** yank & toss.
- **R1:** grab the nearest thug; **R1** again (or any attack button) throws him toward the left stick, or straight ahead if the stick is centred. Thrown thugs bowl over their friends.
- **L1:** dodge. Dodge on the spider-sense warning for slow-mo and bonus counter damage.
- **Start:** pause and controls. **D-pad down:** show/hide the controller input display (D-pad up/left/right still move).

**Keyboard and mouse**

**Movement**
- **WASD:** Move, steer swings, crawl on walls.
- **Space:** Jump (hold for a higher jump), double jump, climb your web while swinging, wall jump.
- **Walls:** Grab automatically when you move into one. **F** detaches; while swinging, **F** webs you to a nearby wall.

**Web**
- **Hold / release left mouse:** Swing / let go (the web lingers and droops after release).
- **Double-click:** Web zip. **Q + click:** Web a building behind you. **Right mouse:** Emergency release.
- **E while swinging:** Speed boost (Ultimate Spider-Man style).

**Combat** (street crime appears around the city, marked by a red **!**)
- **E:** Punch combo (4 hits; the last knocks down). In the air near a thug: air juggle combo.
- **C:** Launcher kick (press **Space** right after to leap up and juggle). In the air: dive kick.
- **V** (or **F** when thugs are nearby): Web shot. Three shots web a thug up; web a *downed* thug and he stays down.
- **V+E:** Web yank & bash. **V+C:** Web yank & kick. **V+F:** Web dive. **V+S:** Web yank & toss.
- **G:** Grab a thug; **G** again (or any attack key) throws him the way you're steering. Thrown thugs bowl over their friends.
- **Left Shift:** Dodge. Dodge on the spider-sense warning for slow-mo and bonus counter damage.

**Other**
- **Mouse wheel:** Orbit camera. **R:** Reset. **F3:** Telemetry. **F4:** Comic / plain visuals. **F7:** Controller input display (for recordings).
- **Pause menu (Start / Esc):** 3D resolution (AUTO renders at most 85%) and FPS cap (60 / 30 / unlimited), saved between sessions.

**Performance tools**
- `run_benchmark.bat [label] [scale]` runs a scripted 60 s route (run, swing, wall crawl, fight) and appends FPS, 1% lows, hitches, draw calls and memory to `benchmark_log.txt`. `run_benchmark.bat soak 0.85 600` is a 10-minute leak check. `run_checks.bat bench` adds a benchmark after the tests.
- The hero's animations are cached in `%APPDATA%\Godot\app_userdata\WebSwingAuto\anim_cache\`; delete that folder to force a rebuild (it also rebuilds by itself when the clips or the presentation script change).
- **F5:** Pendulum / legacy swing physics. **F6:** Sun shadows (off by default for integrated GPUs).

## Roadmap
- Better web physics
- Momentum system
- Building collision improvements
- Larger city
