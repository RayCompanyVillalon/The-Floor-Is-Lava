# Game Design Document (DESIGN.md)

## The Floor Is Lava - A 3D Platforming Survival Game

---

## 1. Game Overview

The game is a 3D platforming and survival game in which the player must escape a series of vertical test chambers while avoiding rising lava.

The player controls a spherical character trapped inside a mysterious testing facility operated by an unknown organization.

Each chamber contains platforms, climbable walls, obstacles, interactive buttons, and an exit gate. The player must explore the environment, find the correct route, activate mechanisms, and reach the exit before the rising lava catches them.

The main gameplay focuses on:
- 3D movement and platforming
- Vertical level navigation
- Stamina management
- Environmental hazard avoidance
- Puzzle solving
- Time-based survival

---

## 2. Core Game Loop

The main gameplay loop follows these steps:

1. **Enter the Chamber:** The player starts inside a new test chamber.
2. **Analyse the Environment:** The player examines the room to identify platforms, climbing routes, hazards, buttons, and the exit.
3. **Navigate the Environment:** The player runs, jumps, and climbs through the chamber.
4. **Manage Stamina:** The player must monitor stamina while climbing. Running and jumping allow the player to navigate without consuming climbing stamina.
5. **Avoid Hazards:** The player must avoid cannon fire, dangerous obstacles, and other environmental threats.
6. **Activate Mechanisms:** The player locates and activates buttons or control panels to unlock the exit gate.
7. **Escape:** The player reaches the exit before the rising lava catches them.
8. **Progress:** After completing a chamber, the player advances to the next, more challenging chamber.

This gameplay loop repeats throughout the game, with each chamber introducing new challenges.

---

## 3. Game Mechanics

### 3.1 Player Movement

The player controls a spherical character in a fully 3D environment.

The movement system includes the following abilities:

**Running**
- Allows the player to move around the chamber
- Used for travelling between platforms and avoiding hazards
- Does not consume stamina

**Jumping**
- Allows the player to jump over gaps and obstacles
- Used to reach elevated platforms
- Essential for navigating the vertical level design

**Climbing**
- Allows the player to climb designated walls and ledges
- Provides access to higher platforms and alternative routes
- Consumes stamina while climbing
- Requires players to plan their climbing routes carefully

### 3.2 Stamina System

Stamina is a limited resource primarily used for climbing.

- Stamina decreases while the player is climbing
- Players must manage their stamina to avoid becoming unable to continue climbing
- Stamina regenerates when not climbing
- Players should be encouraged to find platforms where they can safely stop and plan their next move

### 3.3 Rising Lava System

Rising lava is the primary environmental threat.

- Lava begins rising as the player progresses through a chamber
- The lava continuously reduces the safe area available to the player
- Players must keep moving upwards to avoid being caught
- Touching the lava results in the player's death and restarts the attempt

### 3.4 Environmental Hazards

**Moving Platforms**
- Amber platforms that slide back and forth (or up and down), each with an explicit travel distance
- Carry the player across gaps and up shafts while they stand on them
- Add timing and route-planning to traversal

**Platforms and Ledges**
- Provide surfaces for jumping and climbing
- Form the main vertical navigation routes
- Arranged to create multiple possible paths through a chamber

**Interactive Buttons and Control Panels**
- Placed throughout the environment
- Must be activated to unlock the chamber's exit gate
- Encourage exploration and require players to reach specific locations before escaping

---

## 4. Game Structure and Level Design

The game consists of multiple vertical test chambers. Each chamber is designed as a self-contained platforming challenge.

### Level Structure

Each chamber contains:
- A starting position where the player spawns
- Multiple platforms and climbable surfaces
- Vertical routes leading towards the top of the chamber
- Moving platforms that bridge gaps and shafts
- At least one interactive button or control panel
- An exit gate that remains locked until the required mechanism is activated
- Rising lava that threatens the player from below

### Difficulty Progression

The chambers become progressively more challenging. Difficulty increases through:
- More complicated platform arrangements
- Longer climbing sections
- Increased stamina requirements
- Additional moving hazards
- More complicated button and exit mechanisms
- Faster-rising lava

**Level 1 - Introduction:**
Tight switchback (~12 × 12 floor, ~13 m tall): twin columns climbed alternately, side branches and a dead end, 3 buttons (one up a climbable wall on a high perch), and lava (0.42 m/s). Teaches movement, momentum, the double jump, and wall climbing.

**Level 2 - Hazards:**
Twin-column zig-zag (~14 × 14 floor, ~20 m tall): two towers that weave in depth, bridges, an alcove and a climbable nook, 3 buttons, 2 moving platforms, and lava (0.63 m/s). Introduces hazards and vertical route choice.

**Level 3 - The Challenge:**
Expansive multi-lane maze (~20 × 20 floor, ~23 m tall): three interwoven lanes with side routes, dead ends and two climbable nooks leading to buttons, 4 buttons, 3 moving platforms, and lava (0.75 m/s). Tests all skills.

**Level 4 - The Citadel:**
Stepped brick/wood/metal keep (~30 × 30 floor, ~29 m tall): a stepped keep you climb tier by tier, ringed by wood corner towers, with ramps up the faces. 3 buttons, cannons, a bounce pad and a central elevator. Blocky, Fortnite-build-battle geometry.

**Level 5 - Sky Islands:**
Chunky grass islands (~34 × 34 floor, ~32 m tall): thick, grass-topped floating islands at mixed heights over the lava, plus stone pillars, wooden ramps, an ice island and moving platforms ferrying you between them. 3 buttons, cannons and bounce pads. A Minecraft-style floating world — the most open, non-linear chamber.

**Level 6 - The Ladder:**
Switchback ladder (~14 × 14 floor, ~20 m tall): two columns weave upward with ice patches, three bounce pads, two cannons, 4 buttons, 2 moving platforms, and lava (0.85 m/s). The final chamber of the first block.

**Level 7 - The Pit:**
Ring climb (~24 × 24 floor, ~28 m tall): a ring of platforms spiralling up around a central void, with a couple of inner stepping stones, a bounce pad, a moving platform and two cannons. 4 buttons, lava (1.15 m/s). Distinct silhouette: everything circles a hole.

**Level 8 - Catwalks:**
Precision beams (~28 × 20 floor, ~21 m tall): four corner towers connected by long, thin catwalk beams at rising heights, plus a central elevator. 4 buttons (one on each beam), two cannons, lava (1.25 m/s). Tests balance and nerve.

**Level 9 - Spiral Tower:**
Spiral tower (~16 × 16 floor, ~31 m tall): a tall rotational climb around a central axis with ice, bounce pads and cannons, 6 buttons, 2 moving platforms. Introduces bounce pads, ice floors, and cannons.

**Level 10 - Grid Maze:**
Open grid weave (~20 × 20 floor, ~23 m tall): a checkerboard of platforms forming a wide 3D maze with the most route choices, ice, bounce pads, cannons, 5 buttons, 3 moving platforms.

---

## New Hazards & Mechanics

- **Cannons** — turrets on platforms that fire balls which knock the player away on contact;
  the balls are stopped by platforms and walls.
- **Bounce pads** — glowing teal pads, tilted at 90° and placed at intervals, that launch the
  player at 2× power along the pad's facing direction.
- **Ice floors** — pale blue platforms with almost no friction, so the player slides and keeps momentum.
- **Dash** — Shift boosts the player in the direction they are already moving (falls back to the camera facing when standing still).

Double jump (Space in mid-air) and wall climbing are available in every chamber.
Climbable walls are planted beside platforms (never intersecting them); the grip releases near
the top edge so the player can climb over instead of being held in place.
A debug menu (Y) allows skipping chambers (P); K toggles the on-screen help.

All chambers use the same platform/jump scale, so every platform is reachable with a
single jump, while climbing opens extra routes. The camera auto-frames each chamber's
height and can be zoomed with the mouse wheel.

---

## Meta Systems: Menu, Customization & Stats

- **Main menu** (shown on launch) — **START / STATS / CUSTOMIZATION / CREDITS / END**, styled
  to match the game (orange Cinzel title, pixel-font buttons).
- **Credits** — a ~2-minute cinematic scrolling credits sequence (Blake, Tharuk, Raymond and
  their role lists), with a corner BACK button and `ESC` to return.
- **Customization** — R/G/B sliders (0–255) with a live preview; the chosen colour tints the
  player's ball and is persisted to `user://floor_is_lava.cfg`. You can also load a **PNG** that
  is wrapped around the ball (saved to `user://ball_texture.png`; CLEAR reverts to the colour).
- **Statistics** — a persistent **death counter** on the HUD (reset only on a new game),
  plus **total jumps** and **total shifts (dashes)**. Each chamber's completion **time** is
  recorded individually.
- **Pause** — `F12` opens a pause menu (chamber/time/buttons/deaths) and freezes the timer, lava
  and particles; options are Resume / Settings / Main Menu.
- **Settings** — Black & White, Bloom (Normal/Low/Off), **Surface** (Lava / Acid / Water), and
  toggles for Fog, Colour Grade and Vignette; persisted to the save file.
- **End-of-game screen** — after the final chamber, shows overall deaths/jumps/shifts/total
  time and a per-level breakdown.
- **Grade / rank** — the end screen shows **S+, A, B, C, D or F**, from total time and deaths
  (20 s penalty per death). A sub-3-minute clear is always **S+**.
- **Portal exits** — every exit is a Nether-style portal (obsidian frame, glowing animated
  interior, rising particles). Its interior is **red while locked** and turns **blue** once the
  chamber's buttons are all pressed; touching it clears the chamber exactly as before.

---

## 5. Setting and Story

### Setting

The game takes place inside a mysterious enclosed testing facility. The facility contains multiple vertical chambers designed to test the player's movement, survival, and problem-solving abilities.

The player does not initially know:
- Who created the facility
- Why they have been placed inside it
- What awaits them at the end

### Main Character

The player controls a spherical character. The character must use movement, jumping, and climbing abilities to navigate the testing facility and escape.

### Main Objective

The ultimate objective is to survive every test chamber and escape the facility.

---

## 6. Technology

Built with **Godot Engine 4.7.2** using GDScript.

The game uses Godot's 3D physics system with:
- `CharacterBody3D` for the spherical player character
- `Area3D` with `CollisionShape3D` for platforms, walls, and hazards
- `Camera3D` for third-person perspective
- `BoxShape3D`, `SphereShape3D`, `CylinderShape3D` for collision geometry
- Custom GDScript for game logic, input handling, level data, and state management

### Lighting & shaders

- **Environment**: filmic tone mapping, **HDR glow/bloom**, subtle depth **fog**, and a gentle
  colour grade; a directional sun with shadows.
- **Custom shaders**: `shaders/lava.gdshader` (blocky molten cells with glowing embers and
  lava-juice pop particles) and `shaders/vignette.gdshader` (cinematic vignette/grain).
- **Dynamic lights**: a warm lava glow light that rises with the lava, and a coloured light on
  each exit portal.

---

## 7. Important Information for Development

These are the main systems an AI game-development assistant should understand when helping build the game:

| System | Purpose |
|--------|---------|
| Player Controller | Controls the spherical character in 3D |
| Movement System | Handles running and movement |
| Jump System | Handles jumping and landing |
| Climbing System | Allows climbing on designated surfaces using stamina |
| Stamina System | Tracks and manages climbing energy |
| Lava System | Controls the continuously rising lava |
| Hazard System | Handles moving platforms, cannon fire, and other obstacles |
| Interaction System | Allows players to activate buttons and control panels |
| Door System | Controls locked and unlocked exit gates |
| Level System | Loads and manages individual test chambers |
| Death/Restart System | Handles player death and restarting a chamber |

---

## 8. Initial Paper Prototype

### Prototype Concept

The initial paper prototype was inspired by the board game Snakes and Ladders. Instead of using a fully 3D environment, the prototype uses a grid-based board to represent the test chamber. Each grid space represents a position the player can occupy.

### Prototype Rules
- All players begin at the START position
- Players roll a six-sided dice to determine how many spaces they can move
- Players can move horizontally or vertically: up, down, left, or right
- Certain spaces contain obstacles that prevent movement or apply special effects
- After all players have completed their turns, the lava rises by one row
- Players caught by the lava lose their current life

### Prototype Objective

The prototype tested: movement through limited space, obstacle placement, route selection, the pressure created by rising lava, and the overall objective of reaching an exit before being caught.

The final game expands this concept into a fully 3D platforming experience with real-time movement instead of dice-based grid movement.