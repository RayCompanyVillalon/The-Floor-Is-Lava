🎮 **[▶ Play The Floor Is Lava in your browser](https://raycompanyvillalon.github.io/The-Floor-Is-Lava/?v=14)**

# The Floor Is Lava

A 3D platforming survival game built with **Godot 4.7.2** (GDScript). Escape a series of
vertical test chambers while the lava rises beneath you.

## Play

**Play online (no install):** <https://raycompanyvillalon.github.io/The-Floor-Is-Lava/?v=14>

Run it locally:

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
| `Shift` | **Dash** — boost in the **direction you're moving** (falls back to camera facing when still) |
| Hold **right mouse button** + drag | Orbit the camera (left / right / up / down) |
| **Mouse wheel** | Zoom the camera in / out |
| Move up/down while airborne next to a brown wall | Climb (drains stamina) |
| `K` | Toggle the on-screen instructions |
| `F11` | Toggle fullscreen |
| `F12` | **Pause / resume** (opens the pause menu) |
| `Y` | Toggle the **debug menu** |
| `P` | *(while the debug menu is open)* **skip to the next chamber** |
| `Esc` | **Pause** during play; go back from the **Stats** / **Customization** / **Settings** / **Credits** screens |

The HUD shows the chamber, elapsed time, buttons, **deaths**, remaining stamina and jumps.

## Main menu

Launching the game opens a styled **main menu**:

| Option | What it does |
|--------|--------------|
| **START** | Begins a **new game** (resets the run's stats) at chamber 1 |
| **STATS** | Overall **deaths / jumps / shifts / total time** plus a **per-level table** |
| **CUSTOMIZATION** | **R / G / B sliders (0–255)** + live colour preview, or apply a **PNG texture** wrapped around the ball |
| **SETTINGS** | Visual options: **black & white**, **bloom** level, and toggles for **fog / colour grade / vignette** |
| **CREDITS** | A ~2-minute cinematic scrolling credits sequence |
| **END** | Quits the game |

Your **ball colour**, **PNG texture** and **statistics** are saved to `user://floor_is_lava.cfg`
(plus `user://ball_texture.png`), so they persist across levels and restarts.

The **CREDITS** screen scrolls for about **2 minutes** and lists the team:

- **Blake** — Texture & Visual Development
- **Tharuk** — Secondary Lead Development
- **Raymond** — Main Development

## Pause & settings

Press **`F12`** during play to **pause** — the pause menu shows what's going on (chamber, time,
buttons, deaths) and **freezes the level timer**, the lava and the particles. From there you can
**RESUME**, open **SETTINGS**, or return to the **MAIN MENU** (`Esc` also resumes).

**SETTINGS** (also on the main menu) controls the look:

| Setting | Options |
|---------|---------|
| **Black & White** | On / Off — full-screen grayscale |
| **Bloom** | Normal / Low / Off |
| **Fog** | On / Off |
| **Colour Grade** | On / Off |
| **Vignette** | On / Off |
| **Surface** | **Lava** (default) / **Acid** (green) / **Water** (Minecraft-style blocky blue, no particles) |

All settings are saved to `user://floor_is_lava.cfg`.

## How to win a chamber

1. Climb the platforms to reach every **orange button** (they turn green when pressed).
2. When all buttons in the chamber are pressed, the **portal exit** lights up.
3. Touch the portal to clear the chamber — your **time** for that chamber is shown.

Don't touch the **orange lava** at the bottom — it rises the whole time, and touching it
sends you back to the start of the chamber (adding to your **death count**).

## HUD

Top-left shows the current chamber, elapsed time, buttons pressed, **deaths**, stamina and
remaining jumps.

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
| 4 | The Citadel | Fortnite-style brick/wood/metal stepped keep with ramps | 3 | 1 | ~29 m |
| 5 | Sky Islands | Minecraft-style grass-over-dirt islands floating over the lava | 3 | 2 | ~32 m |
| 6 | The Ladder | Switchback ladder — two columns to weave up, ice, cannons | 4 | 2 | ~20 m |
| 7 | The Pit | Ring climb around a central void | 4 | 1 | ~28 m |
| 8 | Catwalks | Thin beams strung between four towers | 4 | 1 | ~21 m |
| 9 | Spiral Tower | Tall rotational climb, cannons and bounce pads | 6 | 2 | ~31 m |
| 10 | Grid Maze | Checkerboard maze in 3D, the widest routes | 5 | 3 | ~23 m |

## Hazards & mechanics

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

## Lighting & effects

The scene uses a proper lighting pass on top of the flat materials:

- **HDR glow / bloom** — emissive surfaces (lava, portals, buttons, bounce pads, the player ball)
  bloom softly.
- **Filmic tone mapping** + a gentle **colour grade** for a warmer, higher-contrast look.
- **Depth fog** for atmosphere, plus a cinematic **vignette** post-process.
- **Animated lava shader** (`shaders/lava.gdshader`) — bright blocky molten cells with dark
  crust patches and small glowing embers, plus **lava-juice pop particles** bubbling off the
  surface.
- **Dynamic lights** — a warm **lava glow light** rises with the lava and tints the chamber from
  below, and each **portal** casts its own coloured light (red when locked, blue when open).

## Project layout

```
project.godot        Engine / window / main-scene config
scenes/main.tscn     Root scene (a Node3D running game_manager.gd)
scripts/game_manager.gd
                     All game logic: input, player physics, level building,
                     lava, hazards, buttons, exit, camera, HUD
shaders/lava.gdshader      Animated molten-lava surface shader
shaders/vignette.gdshader  Cinematic vignette post-process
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

## Win, timer & stats screens

Clearing a chamber fades in a big **orange**, souls-style **"YOU WIN"** title (Cinzel) over a
dimmed screen, naming the chamber and showing your **completion time**. Clearing the **10th and
final** chamber shows the **end-of-game statistics screen**: overall deaths / jumps / shifts /
total time plus a **per-level table**, with **PLAY AGAIN / MAIN MENU / END** buttons. The HUD and
controls panel hide during the win fade.

The final screen also shows a **rank** — **S+, A, B, C, D or F** — calculated from your total time
and death count (each death adds a 20-second penalty). Finish the entire game in **under 3:00**
and you earn **S+**. Time thresholds after the penalty: **A < 4:00**, **B < 5:00**, **C < 6:00**,
**D < 7:00**, otherwise **F**.

## Portal exits

Every chamber exit is a **Nether-style portal** — a dark **obsidian frame** around a **glowing
interior** that swirls and flows (animated UV scroll + rising particles). The interior is **red
while the chamber is locked** and turns **blue once all buttons are pressed**. Its trigger behaves
exactly as before: touch it to clear the chamber.

## Credits & licenses

- **Fonts:** [Cinzel](https://fonts.google.com/specimen/Cinzel) (SIL OFL 1.1) for the "YOU DIED"
  title, and [Silkscreen](https://fonts.google.com/specimen/Silkscreen) (SIL OFL 1.1) — a
  Minecraft-style pixel font — for the HUD and the controls panel.
- **Death sound:** original, synthesized procedurally (`assets/audio/you_died.wav`) — no
  third-party audio is used.

The "YOU DIED" presentation is an homage; it does not include any FromSoftware assets.
