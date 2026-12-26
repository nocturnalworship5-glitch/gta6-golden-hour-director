<p align="center">
  <img src="assets/banner.jpg" alt="Golden Hour &amp; Neon Vice Lighting Director Banner" width="100%">
</p>

# Golden Hour & Neon Vice Lighting Director + Photo Mode Studio

[![VISE 0.9.10+](https://img.shields.io/badge/VISE-0.9.10%2B-ff6b35?style=flat-square)](https://github.com/letilav0/VISE)
[![GTA VI 1.0.2.1](https://img.shields.io/badge/GTA%20VI-1.0.2.1-c84bff?style=flat-square)]()
[![Luau --!strict](https://img.shields.io/badge/Luau---!strict-00b4d8?style=flat-square)]()
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e?style=flat-square)](LICENSE)

A sleek, **zero-game-file-edit** cinematic lighting director, smart daylight pacer, wet-street ray-tracing enhancer, and **full 6-DoF Photo Mode Studio** for **GTA VI (1.0.2.1)** powered by **VISE** (works seamlessly on **VODKA**, **LARP**, and other VISE-compatible runners).

> **Make Leonida look like a trailer 100% of the time - without tanking your FPS.**

---

## Highlights

- **8 Handcrafted Leonida Looks** with smoothstep weather, puddle, ocean wave, wind, and optional sun-arc sweep transitions.
- **Neon Wet Streets Reflections Boost (`Ctrl+Shift+R`)** - get mirror-wet ray-traced neon reflections on clear skies with **zero rain particle FPS penalty** (ideal for 8 GB GPUs and high-FPS setups).
- **Opt-In Smart Golden-Hour Daylight Pacing (`Ctrl+Shift+K`)** - off by default for 100% untouched stock RTGI; when enabled, gently stretches **Golden Hour (~3.5x longer)**, **Sunrise (~2.8x longer)**, and **Neon Nights (~1.8x longer)** while gliding briskly past flat midday and dead late-night.
- **Full 6-DoF Photo Mode Studio (`Ctrl+Shift+P`)** - real-time steady-clock camera movement that stays silky-smooth even when action is frozen at `0.05x`, freezes both player ped and active vehicle cleanly for mid-drift shots, and automatically restores your exact prior time scale & clock state on exit.
- **Live Sun Scrubber (`[` / `]` or D-Pad Left/Right)** - move sunbeams and shadows in real time while framing inside Photo Mode.
- **Pro Lenses & Composition Overlays (`Ctrl+Shift+G`)** - `24mm`, `35mm`, `50mm`, `85mm`, `135mm` FOV presets, **Rule of Thirds**, **Golden Ratio (Phi)**, and **2.39:1 Anamorphic Cinema Bars** (defaults to `Off`).
- **Clean Hide HUD (`Ctrl+Shift+H`)** - hides the game HUD, minimap, director pill, and composition grids for spotless screenshots.
- **DLSS Frame Generation Focus-Safe & Zero Idle Overhead** - uses `Ctrl+Shift+...` hotkeys (never triggers Windows `Alt` focus bounces or resets DLSS-G) with **0 native calls per frame when idle**.

---

## Visual Look Showcase

*Illustrative visual concept previews showing the target mood of the lighting looks and wet-street ray-traced reflection boost (zero rain particle FPS penalty).*

| Default Midday vs. Golden Hour & Neon Vice | Miami Golden Hour (`18:35`) |
| :---: | :---: |
| ![Before vs After Lighting](assets/gallery/01_before_after.jpg) | ![Miami Golden Hour](assets/gallery/02_miami_golden_hour.jpg) |
| **Neon Vice Wet Night (`22:45`, Clear Sky + Mirror RT Streets)** | **Vice Pink Dusk (`19:25`, Keys Causeway)** |
| ![Neon Vice Wet Night](assets/gallery/03_neon_wet_night.jpg) | ![Vice Pink Dusk](assets/gallery/04_vice_pink_dusk.jpg) |

---

## The 8 Curated Looks (`Ctrl+Shift+L` cycles + Natural Live)

| # | Look | Time | Sky | Wet Roads | Ocean Waves | Vibe |
|---|---|---|---|---|---|---|
| 1 | **Miami Golden Hour** | `18:35` | Extra Sunny | `16%` sheen | Beaufort 2 | Warm low-angle amber sun & long dramatic shadows |
| 2 | **Neon Vice Wet Night** | `22:45` | Clear | `82%` mirror | Beaufort 2 | Clear starry sky + RT neon street reflections (0 rain FPS cost) |
| 3 | **Vice Pink Dusk** | `19:25` | Clouds | `45%` glossy | Beaufort 2 | Magenta-violet twilight as city neon ignites |
| 4 | **Pastel Keys Sunrise** | `06:20` | Clear | `24%` dew | Beaufort 1 | Rose-gold dawn over glassy coastal water |
| 5 | **After-Rain Sunset** | `18:10` | Clouds | `90%` soaked | Beaufort 3 | Golden sun breaking through clouds over freshly soaked asphalt |
| 6 | **Bayou Morning Mist** | `05:45` | Foggy | `34%` damp | Beaufort 0 | Atmospheric morning fog with soft dawn shafts & mirror water |
| 7 | **Midnight Tropical Storm** | `00:30` | Thunder | `100%` storm | Beaufort 9 | Moody tropical storm + periodic lightning flashes |
| 8 | **Crisp Ocean Morning** | `09:15` | Sunny | `0%` dry | Beaufort 2 | Vibrant tropical morning with clean dry streets |

---

## Installation

### Requirements
- **GTA VI `1.0.2.1`** on **VODKA** or another VISE-compatible runner
- **[VISE `0.9.10+`](https://github.com/letilav0/VISE/releases)** installed in your runner directory

### Option 1: Drop-In Install (Easiest - 10 Seconds)
1. Download `golden_hour_director.luau` from the **[Latest Release](https://github.com/nocturnalworship5-glitch/gta6-golden-hour-director/releases/latest)** (or from [`scripts/golden_hour_director.luau`](scripts/golden_hour_director.luau)).
2. Copy it into your runner's `scripts\` folder (for example, `E:\VODKA\scripts\golden_hour_director.luau`).
3. Launch the game - VISE loads it automatically!

### Option 2: Official VISE `.vmod` Package Install
1. Download `golden-hour-director-1.0.1.vmod` from the **[Latest Release](https://github.com/nocturnalworship5-glitch/gta6-golden-hour-director/releases/latest)**.
2. Install with `vise-manage`:
   ```powershell
   python tools/vise-manage.py mod install golden-hour-director-1.0.1.vmod --target "E:\VODKA"
   ```

### Uninstall / Disable
- Toggle it off anytime in **VODKA Launcher -> Mods -> VISE -> Scripts**, or delete `scripts\golden_hour_director.luau` (or run `vise-manage.py mod remove golden-hour-director --target "E:\VODKA"`).
- Every world override, camera, HUD visibility flag, and clock state restores automatically on unload or with `Ctrl+Shift+0`.

---

## Controls

All global shortcuts use DLSS Frame Generation focus-safe `Ctrl+Shift` combinations (never triggers Windows `Alt` system-menu focus bounces or interrupts normal driving, combat, or typing).

### Global Hotkeys
| Shortcut | Action |
|---|---|
| `Ctrl + Shift + L` | Cycle through all **8 Looks** -> **Natural Live** |
| `Ctrl + Shift + P` | Toggle **6-DoF Photo Mode Studio** |
| `Ctrl + Shift + H` | Toggle **Clean Hide HUD** (game HUD, minimap, pill & grids) |
| `Ctrl + Shift + R` | Toggle **Neon Wet Streets Reflections Boost** |
| `Ctrl + Shift + K` | Toggle **Smart Golden-Hour Daylight Pacing** (opt-in, off by default) |
| `Ctrl + Shift + C` | Toggle **Freeze Sun & Clock** |
| `Ctrl + Shift + G` | Cycle **Composition Guides / 2.39:1 Cinema Bars** |
| `Ctrl + Shift + 9` | Cycle **Slow-Motion** (`1.00x -> 0.50x -> 0.25x -> 0.05x`) |
| `Ctrl + Shift + 0` | **Full Clean Restore** (camera, HUD, dynamic weather, stock clock, `1.00x`) |

### Inside Photo Mode (`Ctrl + Shift + P`)
| Control | Keyboard | Controller (Xbox / PlayStation) |
|---|---|---|
| Fly Forward / Strafe | `W A S D` | `Left Stick` |
| Ascend / Descend | `Space` / `Ctrl` | `RT` / `LT` (`R2` / `L2`) |
| Look (Pitch / Yaw) | `Arrow Keys` | `Right Stick` |
| Roll Camera | `Q` / `E` | `LB` / `RB` (`L1` / `R1`) |
| Zoom FOV | `Z` / `C` | `D-Pad Up` / `D-Pad Down` |
| **Live Sun Scrubber (±15m)** | `[` / `]` | `D-Pad Left` / `D-Pad Right` |
| Speed Boost (3x) | Hold `Shift` | Hold `L3` |
| Precision Micro-Framing | Hold `Tab` (`Tab+Q/E` adjusts speed) | Light stick tilt |
| Reset Lens (35mm / Roll 0) | `R` | - |
| Clean Hide HUD | `Ctrl + Shift + H` | `Y` / `Triangle` |
| Cycle Composition Guides | `Ctrl + Shift + G` | `X` / `Square` |
| Exit Photo Mode | `Ctrl + Shift + P` | `B` / `Circle` |

### In-Game Menus
- **`vise-menu` -> Extensions -> Golden Hour & Neon Director**: Quick toggles and 1-click looks.
- **VISE Overlay Studio Panel**: Full live sliders for Sun Hour/Minute, Wet Street Intensity, Ocean Waves, Wind/Palm Sway, Lens Presets, FOV, Roll, Flight Speed, Transition Duration, City Blackout, and Clean Capture options.

---

## Technical Engineering & Safety

- **`--!strict` Luau** validated with `vise-manage.py validate --strict` (**0 errors, 0 warnings**).
- **100% binary-verified GTA VI `1.0.2.1` natives** - uses VISE's `world_helpers`, `vise_helpers`, and `menu_bridge` libraries with exact verified ABIs (time scale strictly clamped to `[0.05, 1.0]` to avoid the `0.0` `g_TimeScaleLocked` trap; camera angles properly converted to radians).
- **Strict VISE threading contract** - zero `vise.native.call` invocations outside `vise.on_tick`; render callbacks (`vise.ui.on_menu` / `vise.ui.on_hud`) only read cached state and queue flags.
- **Multi-mod friendly** - clean `menu_bridge` ID (`golden_hour_director`), non-overlapping overlay position alongside `discord_rpc.luau`, and listens to VISE's cross-script `vise.mods.restore_all` event bus.
- **Zero game files touched** - pure sandboxed Luau script with settings stored strictly in `scripts/.data/golden_hour_director.json`.

---

## Building the `.vmod` Package

```powershell
python tools/build_vmod.py --vise-manage "path\to\VISE\tools\vise-manage.py"
```

---

## License & Credits

- Released under the **[MIT License](LICENSE)** by **[nocturnalworship5-glitch](https://github.com/nocturnalworship5-glitch)**.
- Built on the **[VISE](https://github.com/letilav0/VISE)** Luau SDK (`world_helpers`, `vise_helpers`, `menu_bridge`).
- Contains zero copyrighted game assets or proprietary binaries.
