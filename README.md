# The Floor Is Lava

A 3D platforming survival game built with **Godot 4.7.2** (GDScript). Escape a series of
vertical test chambers while the lava rises beneath you.

## Play

```bash
./run.sh
```

The script auto-detects Godot. If it can't find it, point it manually:

```bash
GODOT=/path/to/godot ./run.sh
```

Or open the project directly:

```bash
godot --path .            # play
godot --path . --editor   # open in the editor (F5 to run)
```

## Controls

| Input | Action |
|-------|--------|
| `W A S D` / Arrow keys | Move (relative to the camera) |
| `Space` | Jump — press again in mid-air to **double jump** |
| Hold **right mouse button** + drag | Orbit the camera (left / right / up / down) |
| **Mouse wheel** | Zoom the camera in / out |
| Move up/down while airborne next to a brown wall | Climb (drains stamina) |

The HUD shows your remaining jumps, so you always know if a double jump is available.

## How to win a chamber

1. Climb the platforms to reach every **orange button** (they turn green when pressed).
2. When all buttons in the chamber are pressed, the **yellow exit** unlocks.
3. Touch the exit to clear the chamber.

Don't touch the **orange lava** at the bottom — it rises the whole time, and touching it
sends you back to the start of the chamber.

## HUD

Top-left shows the current level, elapsed time, buttons pressed, and remaining stamina.

## Chambers

Each chamber is a **tight, maze-like** arena with its own character, a main route plus
**side branches, dead ends, and climbable-wall routes** — so there are several ways to
reach each button and you have real room to pick your line. The camera auto-frames each
chamber and you can zoom with the mouse wheel.

| Chamber | Layout | Buttons | Saw blades | Approx. height |
|---------|--------|---------|-----------|----------------|
| 1 | Tight switchback — twin columns + a climb perch | 3 | — | ~13 m |
| 2 | Twin-column zig-zag — weave between towers, alcove + climb nook | 3 | 2 | ~20 m |
| 3 | Expansive multi-lane maze — three interwoven lanes, side routes, two climb nooks | 4 | 3 | ~23 m |
| 4 | Rising lane maze — ice patches, a bounce wall, two chasers | 4 | 3 | ~21 m |
| 5 | Wider three-lane maze — more ice, two bounce walls, three chasers | 5 | 4 | ~26 m |
| 6 | Expansive four-lane maze — lots of ice, three bounce walls, five chasers | 6 | 5 | ~28 m |

## Hazards

- **Saw blades** — patrol back and forth across the platform gaps.
- **Evil spheres** — red orbs that slowly rise and home in on you. Keep moving up.
- **Bounce walls** — bright magenta; hit one and you're launched with a big upward pop.
- **Ice floors** — pale blue platforms with almost no grip; you'll slide and keep rolling.

**Wall climbing** is a real route now — some platforms and buttons are best reached by
grabbing a wall and climbing it (or serve as a shortcut that skips tiers).

**Movement feel:** the ball rolls with **momentum** — it accelerates as you push and
coasts to a stop when you let go, so you can build up speed and carry it between
platforms. Stamina (150) is spent only while climbing.

**Lava** starts just below the arena and rises the whole time — and it climbs quickly,
so keep moving. Speed increases each chamber.

## Project layout

```
project.godot        Engine / window / main-scene config
scenes/main.tscn     Root scene (a Node3D running game_manager.gd)
scripts/game_manager.gd
                     All game logic: input, player physics, level building,
                     lava, hazards, buttons, exit, camera, HUD
run.sh               Convenience launcher
DESIGN.md            Game design document
```

Levels are built procedurally at runtime, so they're easy to tweak — see
`build_level_1/2/3()` in `scripts/game_manager.gd`.