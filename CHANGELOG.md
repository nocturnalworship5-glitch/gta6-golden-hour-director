# Changelog

All notable changes to **Golden Hour & Neon Vice Lighting Director** will be documented in this file.

## [1.0.1] - 2026-12-26

### Fixed & Improved
- **Zero-Glitch RTGI Default (`smart_pacing = false`)**: Smart Daylight Pacing is now opt-in instead of enabled on boot, stopping continuous `CLOCK::SET_CLOCK_TIME` calls that could cause hardware Ray-Traced GI / shadow re-stepping and stutters on spawn. When enabled, clock steps are gently rate-limited to at most once every 2.0 real seconds.
- **DLSS Frame Generation Focus-Safe Hotkeys (`Ctrl+Shift+...`)**: Replaced all `Alt+...` shortcuts (and Photo Mode `Alt` fine-move -> `Tab`) with `Ctrl+Shift+...` combos so Windows `WM_SYSKEYDOWN` never bounces window focus or resets DLSS Frame Generation (`2x/3x/4x`).
- **True Zero-Idle Native Path & Throttled Menu Polling**: Throttled `bridge:poll()` from every frame to 2 Hz and bypassed all world/clock native calls on idle frames (`0` native calls/frame while idle).
- **Spotless Startup**: Composition Guides now default to `Off` until enabled (`Ctrl+Shift+G`).

## [1.0.0] - 2026-12-25

### Added
- **8 Handcrafted Leonida Lighting & Atmosphere Looks**:
  - *Miami Golden Hour* (`18:35`), *Neon Vice Wet Night* (`22:45`, mirror-wet RT streets with zero rain FPS penalty), *Vice Pink Dusk* (`19:25`), *Pastel Keys Sunrise* (`06:20`), *After-Rain Sunset* (`18:10`), *Bayou Morning Mist* (`05:45`), *Midnight Tropical Storm* (`00:30` + periodic lightning), and *Crisp Ocean Morning* (`09:15`).
- **Smooth Cinematic Transitions**: Smoothstep blending across weather states, puddle wetness, wind speed, ocean Beaufort waves, and optional shortest-arc sun sweep.
- **Smart Golden-Hour Daylight Pacing**: Stretches sunrise (`0.35x`), golden hour (`0.28x`), and neon nights (`0.55x`) while gliding briskly past harsh midday (`2.20x`) and dead late-night (`1.80x`), with automatic detection of external mission/sleep clock jumps.
- **Independent Neon Wet Streets Boost (`Alt+R`)**: Toggle ray-traced reflective wet streets on clear skies or any look preset without rain particle overhead, plus live `0.00-1.00` wetness intensity slider and instant *Dry Streets Now*.
- **Full 6-DoF Photo Mode Studio (`Alt+P`)**:
  - Real-time steady-clock camera movement (`vise.time.clock()`) that stays silky-smooth even when action is frozen at `0.05x` (safely clamped above `0.0` to avoid GTA VI 1.0.2.1's time-scale lock).
  - Safely freezes both player ped and active vehicle for mid-drift action captures, automatically restoring prior time scale and clock state on exit.
  - Live Sun Scrubber (`[` / `]` or D-Pad Left/Right), pro lens presets (`24mm`, `35mm`, `50mm`, `85mm`, `135mm`), roll/FOV/speed controls, full Keyboard & Xbox/DualSense gamepad support, Hide Player Ped toggle, and Composition Overlays (*Rule of Thirds*, *Golden Ratio*, *2.39:1 Anamorphic Cinema Bars*).
- **Clean Hide HUD (`Alt+H`)**: Hides game HUD, minimap, status pill, and composition grids for spotless screenshots.
- **Triple Control Surfaces**: `vise-menu` Extensions integration (`menu_bridge`), full VISE Overlay Studio panel (`vise.ui.on_menu`), and non-overlapping `Alt+...` hotkeys with persistent `vise.storage` preferences and full unload/restore teardown.
