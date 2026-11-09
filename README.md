# Spider-Man Swing Prototype

A Godot-based web swinging prototype inspired by Spider-Man 2.

## Features
- Physics-based swinging
- Custom city generation
- Character movement
- Experimental traversal mechanics

## Controls
Press **H** in game to show this list.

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
- **V:** Web shot. Three shots web a thug up; web a *downed* thug and he stays down.
- **V+E:** Web yank & bash. **V+C:** Web dive kick. **V+S:** Web yank & toss.
- **F (on the ground):** Grab & throw. Thrown thugs bowl over their friends.
- **Left Shift:** Dodge. Dodge on the spider-sense warning for slow-mo and bonus counter damage.

**Other**
- **Mouse wheel:** Orbit camera. **R:** Reset. **F3:** Telemetry. **F4:** Comic / plain visuals.
- **F5:** Pendulum / legacy swing physics. **F6:** Sun shadows (off by default for integrated GPUs).

## Roadmap
- Better web physics
- Momentum system
- Building collision improvements
- Larger city
