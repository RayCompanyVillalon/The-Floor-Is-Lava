# Changelog

All notable changes to **The Floor Is Lava** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Commit hashes are included in parentheses for traceability.

---

## [Unreleased]

### Added
- **Chambers 7–10** — four new chambers, each with a distinct identity: **The Pit** (a ring
  climb around a central void), **Catwalks** (long thin beams strung between four towers),
  **The Citadel** (a Fortnite-style stepped stone keep with ramps and wood towers) and
  **Sky Islands** (a Minecraft-style world of chunky grass islands floating over the lava).
  The game now has **10 chambers**.
- **Platform colour variants** — stone, grass, wood, obsidian, gold and ice, and platforms can
  now be **rotated** (used for ramps).
- **Procedural block textures** (no external files, generated at runtime with nearest-neighbour
  filtering for a blocky look) now cover **every surface**: Minecraft **grass / dirt / stone /
  wood**, Fortnite **brick / wood / metal**, plus a **ladder** texture for climbable walls, a
  molten **lava** texture, patterned **buttons**, an **exit-door** texture, a paneled **player
  ball**, hazard-striped **moving platforms**, metal **cannons**, panel **default platforms**
  and the **bounce-pad** pattern.
- **Minecraft-style pixel font** (Silkscreen) for all HUD/text, plus a **bottom-left controls
  panel** listing every control and ability (toggle with `K`).
- **Browser deployment** — the game is exported to Web and published on **GitHub Pages** at
  <https://raycompanyvillalon.github.io/The-Floor-Is-Lava/> (build output in `docs/`,
  `export_presets.cfg` + a `gl_compatibility` web renderer override).
- **Win screen** — clearing a chamber now fades in a big orange, Souls-style **"YOU WIN"**
  title (Cinzel) with a sub-line naming the chamber and its **completion time**; clearing the
  **10th** chamber shows the **end-of-game statistics screen**.
- **Main menu** — a styled title screen (orange Cinzel title, pixel-font buttons) with
  **START / STATS / CUSTOMIZATION / CREDITS / END**. `START` begins a new game (resetting run
  stats), `END` quits.
- **Cinematic credits** — a **CREDITS** option that opens a dark, movie-style scrolling
  credits sequence lasting **~2 minutes** (timing derived from the content height), listing
  **Blake** (Texture & Visual Development), **Tharuk** (Secondary Lead Development) and
  **Raymond** (Main Development) with their full role lists, plus opening/closing titles.
  `ESC` or the corner **BACK** button returns to the menu.
- **Player customization** — **R / G / B sliders (0–255)** with a **live colour preview**;
  the chosen colour tints the player's ball and is **saved to disk** so it survives level
  changes and restarts.
- **Custom PNG ball textures** — from CUSTOMIZATION you can load a **PNG** and it is wrapped
  around the sphere (equirectangular UVs). It is copied to `user://ball_texture.png` and
  persists across levels/restarts; a **CLEAR** button reverts to the RGB colour. Desktop uses a
  native file picker, and the web build uses a browser file picker.
- **Persistent statistics** — a **death counter** on the HUD that persists across levels and is
  only reset on a new game, plus **total jumps** and **total shifts (dashes)**. Progress is
  saved to `user://floor_is_lava.cfg`.
- **Level completion timer** — each chamber times your run; the time is shown on the win screen
  and recorded per level.
- **End-of-game statistics screen** — after the final chamber: **overall** deaths / jumps /
  shifts / total time, plus a **per-level table** (level, deaths, jumps, shifts, time), with
  **PLAY AGAIN / MAIN MENU / END**.
- **Run grade (rank)** — the final screen shows **S+ / A / B / C / D / F**, computed from the
  total time plus a 20-second penalty per death. A **sub-3-minute** clear is always **S+**.
  (Thresholds after the penalty: **A < 4:00**, **B < 5:00**, **C < 6:00**, **D < 7:00**,
  else **F**.)
- **Portal-style exits** — every exit is now a **Nether-style portal**: an **obsidian frame**
  around a **glowing, animated interior** (flowing UV scroll + rising particles). The interior is
  **red while the chamber is locked** and turns **blue once every button is pressed**.
  Detection/transition behaviour is unchanged.
- **Lighting & shaders** — the environment now uses **filmic tone mapping**, **HDR glow/bloom**,
  subtle **depth fog** and a gentle colour grade. Added a custom animated **lava shader**
  (`shaders/lava.gdshader`) — bright blocky molten cells with dark crust patches and small
  glowing embers, plus **lava-juice pop particles** bubbling off the surface — a warm
  **lava glow light** that rises with the lava, a coloured **portal light**, and a cinematic
  **vignette** post-process (`shaders/vignette.gdshader`).
- **Pause menu** — press **`F12`** to pause: it shows the chamber/time/buttons/deaths, **freezes
  the level timer, lava and particles**, and offers **RESUME / SETTINGS / MAIN MENU**.
- **Settings screen** — **Black & White** (full-screen grayscale), **Bloom** (Normal / Low / Off),
  and toggles for **Fog**, **Colour Grade** and **Vignette**. Saved to `user://floor_is_lava.cfg`.
- **Surface setting** — choose the rising hazard's look: **Lava** (default), **Acid** (green, green
  acid pops) or **Water** (**Minecraft-style blocky blue**, no particles).

### Removed
- The **grappling hook** (experimental, hold-left-mouse tether) — cut before release; chambers
  7–10 were rebuilt from scratch without it.

### Fixed
- **Chamber 10 spawn** — the player spawned wedged between the ground and the first island's
  dirt block and couldn't move. The spawn now sits on top of the first island; chamber 9's
  spawn was also moved clear of its base tier.
- **Exit portals no longer clip into the floor** — each portal is now seated on the top surface
  of the platform directly beneath it (the old flat exit panel used to overlap the platform,
  which hid the issue). Detection/trigger position is unchanged.
- **Bounce pads no longer trap the player** — they now launch along the **actual contact
  normal**, so hitting a pad from underneath (or the side) pushes you away instead of wedging
  you against it.

### Changed
- **Chamber order swapped** — chambers **5 ↔ 10** and **4 ↔ 9**. The new order is:
  1 Switchback, 2 Twin Columns, 3 Crossroads, **4 The Citadel**, **5 Sky Islands**, 6 The Ladder,
  7 The Pit, 8 Catwalks, **9 Spiral Tower**, **10 Grid Maze**.
- **Chambers 9 & 10 retuned and re-themed** — buttons now sit *on top* of the blocks (they
  were hidden inside the thick islands), lava slowed, fewer cannons/buttons. Chamber 9 uses
  Fortnite **brick/wood/metal**, chamber 10 uses Minecraft **grass-over-dirt** islands.
- **`F11` toggles fullscreen.**
- **Mouse is captured during play** so the cursor can't drift onto another monitor; camera
  orbit still works with right-drag.
- **Dash speed increased** — `Shift` boost raised from 17 → **24 m/s**. (`DASH_SPEED`)
- **Dash boost doubled** — `Shift` dash `DASH_SPEED` raised 24 → **48 m/s** (2×). The dash now
  boosts in the **direction you're moving** (it falls back to the camera facing only when still).
- **Cannons now aim** — each cannon's barrel rotates to **track the player** and fires along
  the barrel's facing (was static, firing from a fixed pose).

### Planned
- Additional chambers beyond 10
- More cannon/pad placement variety (circular and timed paths)
- Optional: souls-style chamber-name title card on entry

---

## [0.10.0] - 2026-12-02 — Hazards, obstacles & polish

### Fixed
- **Moving platforms** repositioned so their **full swept path** clears all geometry — no
  intersections or near-contacts (checked against platforms and other movers). (`c880b40`)
- **Moving platforms** no longer sit flush/inside platforms; the checker now sweeps the whole
  travel volume instead of sampling three points. (`c880b40`)
- **Climb walls** released near the top edge so you can climb over instead of getting stuck
  (grip now has no hitbox on the top "short edge"), plus a vault assist. (`fef871e`)
- **Cannon balls** are now stopped by platforms and walls (raycast per frame) instead of
  passing through them. (`02a14d8`)
- **Climb walls** are planted beside platforms (verified no overlap) rather than phasing into
  them. (`02a14d8`)

### Added
- **Vertical (up/down) moving platforms** — elevators in clear shafts across chambers 2–6,
  mixed with the horizontal ones. (`dee9dbe`)
- **Per-platform travel distances** — every moving platform now has an explicit distance
  (e.g. 8 m sweeps 4 m each way), verified at travel extremes. (`2a1a3ff`)
- **Moving platforms** replace saw blades — rideable amber platforms (AnimatableBody3D) that
  carry the player across gaps and up shafts. Placed in all six chambers. (`dd35ab4`)
- **Bounce pads**: vivid **violet** colour and a **rising wind particle effect** off the pad
  face. (`4978f03`)
- **Named chambers** shown in the HUD (Switchback, Twin Columns, Crossroads, Spiral Tower,
  Grid Maze, The Ladder). (`48464dd`)
- **Souls-style "YOU DIED" death screen** — Cinzel (OFL Roman serif) title, dark-red on a
  dimming overlay, fading in, with an original synthesized tolling-gong SFX. (`ea2a444`)
- Automated self-tests for **moving platforms**, **bounce pads**, **climb grip**, **ice**,
  **dash**, **cannons**, jump/double-jump and mouse-look.

### Changed
- **Chambers 4 and 6 swapped** — chamber 4 is now the Spiral Tower, chamber 6 is The Ladder. (`48464dd`)
- **Bounce walls → bounce pads** (tilted at 90°, placed at intervals, 2× launch). (`fef871e`)
- **Evil spheres → cannons** that fire knock-back balls. (`134ec48`)
- **Saw blades removed** entirely, replaced by moving platforms. (`dd35ab4`)
- **Level 3 climb walls** relocated to the isolated side platforms. (`48464dd`)
- **Levels 4–6** rebuilt as three distinct layouts: switchback ladder / grid weave / spiral
  tower, verified overlap-free and reachable. (`02a14d8`)
- Documentation updated to reflect all of the above (`README.md`, `DESIGN.md`).

### Removed
- Saw blades and their contact-kill behaviour. (`dd35ab4`)
- Homing "evil spheres". (`134ec48`)
- Bounce **walls** (superseded by bounce pads). (`fef871e`)

---

## [0.9.0] - 2026-12-02 — Chambers 4–6 & new mechanics

### Added
- **Chambers 4, 5 and 6** with increasing size, difficulty and expansion. (`19d0d8b`)
- **Dash** on `Shift` — thrusts the player toward wherever the camera is facing (never straight
  down); HUD shows when it's ready. (`134ec48`)
- **Debug menu** on `Y`, with `P` to **skip chambers**. (`134ec48`)
- **K** toggles the on-screen instructions. (`134ec48`)
- Initial obstacles: homing evil spheres, bounce walls, and **ice floors** (very low friction). (`19d0d8b`)

### Changed
- All lava rise speeds increased **1.5×**. (`56a25e2`)
- Level 3 became an expansive multi-lane maze; Level 2 touched up (zig-zag towers, alcove +
  climb nook). (`56a25e2`)
- All three original chambers redesigned as distinct tighter mazes — switchback / twin-column
  lattice / gauntlet — with branching routes and climbable-wall routes. (`351bdb1`)

---

## [0.5.0] - 2026-12-02 — Feel, scale & camera

### Added
- **Double jump** (Space in mid-air) on every level; HUD jump counter. (`1f09dde`)
- **Mouse-wheel camera zoom** and **per-chamber auto pull-back**. (`280ff60`)
- Walls climbable along their full height; shorter climb-wall hitboxes. (`280ff60`, `1e30e63`)

### Changed
- **Higher single jump** and a **right-click-drag orbit camera**; movement is now
  **camera-relative**. (`1f09dde`)
- All chambers expanded to roughly **2× size** (taller + wider) with branching paths. (`280ff60`)
- **Momentum-based rolling** for the player sphere (accelerates, coasts, carries speed). (`1e30e63`)
- **Lava starts closer** to the player; stamina, fall limit and climb timing retuned. (`1e30e63`)

---

## [0.3.0] - 2026-12-02 — Playable prototype

### Added
- Working **3D platformer**: visible geometry, meshes/materials, lighting, a follow camera and
  an on-screen HUD. (`74f9660`)
- **Three test chambers** with requesting buttons and an exit gate. (`1a065b3`)
- `run.sh` launcher and `README.md` with controls. (`a22ad26`)
- **Rising lava** with a **grace period** — it only starts rising once you first move. (`185423c`)

### Changed
- Rewrote the initial project from invisible/no-physics stubs into a real, playable
  `CharacterBody3D` game (WASD + Space controls). (`74f9660`)

---

## [0.1.0] - 2026-11-18 / 2026-11-20 — Design

### Added
- **Game Design Document** (`DESIGN.md`) — game loop, mechanics, structure, setting, and the
  initial paper prototype (a Snakes-and-Ladders-inspired grid with rising lava). (`2ee4072`, `a60d0bc`)
- Initial repository contents. (`cfa0f2c`)

---

## Credits & licenses

- **Font:** [Cinzel](https://fonts.google.com/specimen/Cinzel) — SIL Open Font License 1.1
  (`assets/fonts/Cinzel.ttf`).
- **Death sound:** original, synthesized procedurally (`assets/audio/you_died.wav`).
- The "YOU DIED" presentation is an homage and includes no third-party (FromSoftware) assets.

## Repository

<https://github.com/RayCompanyVillalon/The-Floor-Is-Lava>
