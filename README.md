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
| `Shift` | **Dash** — thrust toward wherever the camera is facing |
| Hold **left mouse button** | **Grapple** — a tether flies out toward the crosshair (which follows your mouse); it attaches to walls/platforms (not lava) and you swing on it. **Keep holding** to stay tethered; release the button to let go |
| Hold **right mouse button** + drag | Orbit the camera (left / right / up / down) |
| **Mouse wheel** | Zoom the camera in / out |
| Move up/down while airborne next to a brown wall | Climb (drains stamina) |
| `K` | Toggle the on-screen instructions |
| `Y` | Toggle the **debug menu** |
| `P` | *(while the debug menu is open)* **skip to the next chamber** |

The HUD shows your remaining jumps and whether a dash is ready.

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

| # | Name | Layout | Buttons | Moving platforms | Approx. height |
|---|------|--------|---------|------------------|----------------|
| 1 | Switchback | Tight twin-column switchback + a climb perch | 3 | 1 | ~13 m |
| 2 | Twin Columns | Zig-zag towers, alcove + climb nook | 3 | 2 | ~20 m |
| 3 | Crossroads | Multi-lane maze — interwoven lanes, side routes, two climb nooks | 4 | 3 | ~23 m |
| 4 | Spiral Tower | Tall rotational climb, cannons and bounce pads | 6 | 2 | ~31 m |
| 5 | Grid Maze | Checkerboard maze in 3D, the widest routes | 5 | 3 | ~23 m |
| 6 | The Ladder | Switchback ladder — two columns to weave up, ice, cannons | 4 | 2 | ~20 m |
| 7 | Skyline | Grapple arena — tall pillars, wide climbs, cannons | 4 | 2 | ~27 m |
| 8 | Highrise | Grapple arena — taller, more pillars and hazards | 5 | 3 | ~30 m |
| 9 | Vertigo | Grapple arena — five lanes, wide open spans | 5 | 3 | ~30 m |
| 10 | The Ascent | Grapple arena — the largest, hardest climb | 6 | 4 | ~33 m |

## Hazards & mechanics

- **Grappling hook** (hold left mouse) — the crosshair **follows your mouse**; a tether
  **projectile flies out** and attaches to a wall/platform (never the lava). **Hold** to stay
  tethered and **swing on your momentum**; release the button (or jump) to let go.
- **Moving platforms** — amber platforms that slide back and forth (or up and down), each
  with its own **travel distance**. Ride them across gaps and up shafts; they carry you as
  you stand on them.
- **Cannons** — turrets mounted on platforms that fire orange balls at you. A hit
  **knocks you flying** (it doesn't kill directly, but it can launch you into lava or off a ledge).
  Balls are **stopped by platforms and walls** rather than passing through them.
- **Bounce pads** — glowing teal pads, tilted at 90° and placed at intervals. Hit one
  and you're **launched at 2× power** along the pad's facing direction.
- **Ice floors** — pale blue platforms with almost no grip; you'll slide and keep rolling.

**Wall climbing** is a real route now — some platforms and buttons are best reached by
grabbing a wall and climbing it (or serve as a shortcut that skips tiers). Near the top
edge the grip **releases** so you can climb over the lip instead of getting stuck.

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
CHANGELOG.md         Full history of changes made to the project
```

Levels are built procedurally at runtime, so they're easy to tweak — see
`build_level_1/2/3()` in `scripts/game_manager.gd`.

## Death screen

Dying shows a souls-style **"YOU DIED"** title — large, dark-red, letter-on-black, fading
in over a dimmed screen — plus a low tolling gong. The HUD hides during the death fade and
the chamber restarts a few seconds later.

## Credits & licenses

- **Font:** [Cinzel](https://fonts.google.com/specimen/Cinzel) (SIL Open Font License 1.1) — a
  Trajan-style Roman serif bundled at `assets/fonts/Cinzel.ttf`.
- **Death sound:** original, synthesized procedurally (`assets/audio/you_died.wav`) — no
  third-party audio is used.

The "YOU DIED" presentation is an homage; it does not include any FromSoftware assets.
