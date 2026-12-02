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

Each chamber is a tall, wide arena built as a **spiralling main route** with **side
branches** jutting outward and short climbable walls as optional shortcuts — so you have
real room to pick your own line. The camera auto-frames each chamber and you can zoom
with the mouse wheel.

| Chamber | Buttons | Saw blades | Approx. height | Lava speed |
|---------|---------|-----------|----------------|------------|
| 1 | 2 | — | ~23 m | slow |
| 2 | 3 | 2 | ~30 m | medium |
| 3 | 4 | 3 | ~37 m | fast |

**Movement feel:** the ball rolls with **momentum** — it accelerates as you push and
coasts to a stop when you let go, so you can build up speed and carry it between
platforms. Stamina (150) is spent only while climbing.

**Lava** starts just below the arena and rises the whole time, so there's pressure from
the very first jump.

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