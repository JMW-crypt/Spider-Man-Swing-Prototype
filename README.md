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
- **Left stick:** move. **Right stick:** camera (**R3** recentres).
- **✕:** jump / double jump (hold for higher). While swinging: let go with a hop.
- **R2 (hold):** web swing; keep holding to grab the next anchor. **L2+R2:** web zip to the building ahead (rooftop edges vault you over), or a forward burst in open air.
- **□:** punch combo / speed boost while swinging. **△:** kick (launcher on the ground, dive kick in the air) / climb web while swinging. **○:** wall crawl, grab, throw.
- **L2:** web shot. **L2+□:** yank & bash. **L2+△:** yank & kick. **L2+○:** web dive. **L2 + back on the stick:** yank & toss.
- Extras not in the original game: **R1** dodge, **L1 + R2** web behind you. **Start:** show controls. **Select:** reset.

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
- **V:** Web shot. Three shots web a thug up; web a *downed* thug and he stays down.
- **V+E:** Web yank & bash. **V+C:** Web yank & kick. **V+F:** Web dive. **V+S:** Web yank & toss.
- **F (on the ground):** Grab & throw. Thrown thugs bowl over their friends.
- **Left Shift:** Dodge. Dodge on the spider-sense warning for slow-mo and bonus counter damage.

**Other**
- **Mouse wheel:** Orbit camera. **R:** Reset. **F3:** Telemetry. **F4:** Comic / plain visuals. **F7:** Controller input display (for recordings).
- **F5:** Pendulum / legacy swing physics. **F6:** Sun shadows (off by default for integrated GPUs).

## Roadmap
- Better web physics
- Momentum system
- Building collision improvements
- Larger city
