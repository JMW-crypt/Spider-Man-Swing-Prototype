# Cascadeur work folder: signature acrobatics

Author the four signature moves here in Cascadeur, bake AutoPhysics, and export
FBX to `../custom_fbx/`. Then run `tools/animation_pipeline/convert_animations.bat`
to get Godot-ready GLBs.

This folder has a `.gdignore`, so Godot never imports anything in it.
Keep `.casc` scenes here; put trial exports in `exports_staging/`.

## One-time setup

1. Install Cascadeur (free tier is fine): https://cascadeur.com
2. **File → Import → FBX** and pick `../raw_mixamo/spiderman_base_rig.fbx`
   (the Mixamo-rigged Spider-Man, T-pose, with mesh).
3. In the import dialog choose **Mixamo** as the rig preset so Cascadeur builds
   its Quick Rig controls on the `mixamorig:` bones. Don't rename bones.
4. Set the scene to **60 fps** (Scene settings) and save as
   `spiderman_rig_master.casc`. Duplicate it for each move below.
5. Optional reference: import `../raw_mixamo/spiderman_ninja_run.fbx` and
   `spiderman_skid_stop.fbx` so flips can start and end on real locomotion poses.

## Style rules (Bagley / USM comic acrobatics)

- **Silhouette first.** Every key pose should read as a clear shape in profile:
  wide knees, spread fingers, a strong line from head to toes.
- **Exaggerate the extremes, keep the in-betweens short.** Hold key poses 2–4 frames,
  snap between them in 3–5 frames. AutoPhysics fixes the arcs.
- **Head leads.** Spidey looks where he's going a few frames before the body follows.
- **Hands are expressive.** Use the classic web-shooter hand (middle and ring fingers
  curled, others extended) on at least one hand in each move.
- **In place.** Keep the root on the spot horizontally (vertical motion is fine);
  the game moves the character.

## Moves to author

### 1. `spiderman_bagley_frontflip.fbx` (one-shot, ~0.9 s / 54 frames @ 60 fps)
| Frame | Pose |
|---|---|
| 0 | Take-off: arms swept back, chest forward, one knee driving up |
| 8 | Leave ground: arms whip forward and up |
| 16 | **High tuck**: knees pulled wide to the chest (not together: wide), toes pointed, hands near shins, chin tucked |
| 16–34 | Rotate 360° in the tuck; keep it compact so the spin reads fast |
| 38 | **Snap extension**: legs shoot down, arms flare out wide, spine straight |
| 46 | Touch-down: knees bend to absorb, one hand near the ground |
| 54 | Settle into a low crouch ready to run |
- AutoPhysics: enable on the whole body for frames 8–46 (ballistic phase), pin the feet
  on frames 0 and 46+. Check the **center of mass** follows a clean parabola.

### 2. `spiderman_air_dive.fbx` (loop, ~1.0 s / 60 frames)
- Freefall hold: arms swept back along the body, spine arched, chest pushed forward,
  head up looking ahead, legs together and slightly bent, toes pointed.
- Add a slow 2–3° wobble in the arms and legs so the loop feels alive.
- Make frame 60 identical to frame 0 (copy the pose) so it loops seamlessly.
- AutoPhysics: off (it's a held pose); use it only to check the pose is balanced.

### 3. `spiderman_3point_landing.fbx` (one-shot, ~0.8 s / 48 frames)
| Frame | Pose |
|---|---|
| 0 | Falling, legs reaching down, arms up and back |
| 6 | **Impact**: deep crouch, right hand flat on the ground, left arm thrown back and up |
| 6 | Left leg extended out to the side, knee nearly straight; right knee under the chest |
| 6–14 | Small compression after impact (the hips dip 5–10 cm), head down |
| 22 | Hold the hero pose, head lifts to look forward |
| 48 | Ease the extended leg in, ready to stand |
- AutoPhysics: enable frames 0–14 with ground contact on the right hand, right foot and
  left foot; it gives a convincing weight transfer on impact.

### 4. `spiderman_wall_cling.fbx` (loop, ~2.0 s / 120 frames)
- Built on a vertical wall: in Cascadeur, rotate the whole rig 90° so the wall is the floor,
  pose it, then rotate back before export (or keep it on the floor and let the game rotate it;
  pick one and note it in the export log below).
- Splayed limbs: hands wide above the head, feet wide below, elbows and knees bent outward,
  body low and close to the surface.
- Head rotated to scan: frames 0–40 look left, 40–80 look right, 80–120 back to centre.
  Small breathing motion in the chest.
- Make the last frame match the first so it loops.

## Export checklist (each move)

- [ ] AutoPhysics **baked** onto the skeleton (Physics → Bake / "Apply AutoPhysics").
- [ ] Controls and helper objects removed from the export; skeleton only.
- [ ] **File → Export → FBX**, keep the `mixamorig:` bone names and hierarchy (Mixamo/Humanoid).
- [ ] 60 fps, frame range is exactly the move (no padding frames).
- [ ] Root stays in place horizontally.
- [ ] Mesh not needed (the converter adds a hidden skeleton anchor), but including it is fine.
- [ ] Saved as `../custom_fbx/spiderman_<move>.fbx` using the exact names above.
- [ ] Run `tools/animation_pipeline/convert_animations.bat --only=<move>` and check the
      output line says `52 bones renamed` and the right loop/one-shot mode.

## Export log

| Move | Date | Frames | Wall-cling orientation / notes |
|---|---|---|---|
| bagley_frontflip | | | |
| air_dive | | | |
| 3point_landing | | | |
| wall_cling | | | |
