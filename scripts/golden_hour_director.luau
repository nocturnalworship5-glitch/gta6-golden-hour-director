--!strict
-- ============================================================================
-- Golden Hour & Neon Vice Lighting Director + Photo Mode Studio (GTA VI 1.0.2.1)
-- Built for VISE 0.9.10+ (C ABI 1.1) - Zero game files modified.
-- Author: nocturnalworship5-glitch
-- License: MIT (SPDX-License-Identifier: MIT)
-- Repository: https://github.com/nocturnalworship5-glitch/gta6-golden-hour-director
--
-- Features:
--   1. 8 Curated Leonida Eye-Candy Lighting Looks (with smooth weather, puddle,
--      wind, ocean wave, and optional sun-arc transitions):
--        * Miami Golden Hour      (18:35, Extra Sunny, warm low sun + sheen)
--        * Neon Vice Wet Night    (22:45, Clear sky + 0.82 mirror-wet streets,
--                                  zero rain FPS penalty!)
--        * Vice Pink Dusk         (19:25, Clouds, magenta twilight + glossy roads)
--        * Pastel Keys Sunrise    (06:20, Clear dawn, glassy sea)
--        * After-Rain Sunset      (18:10, Clouds, deep puddles + golden break)
--        * Bayou Morning Mist     (05:45, Foggy dawn, mirror water)
--        * Midnight Storm         (00:30, Thunder, Beaufort 9 + lightning)
--        * Crisp Ocean Morning    (09:15, Sunny vibrant daylight, dry streets)
--   2. Smart Golden-Hour Daylight Pacing:
--        * Naturally slows sunrise (0.35x), golden hour (0.28x), and neon nights
--          (0.55x) while gliding briskly through harsh midday (2.20x) and dead
--          late-night (1.80x), with smooth zone blending and external clock-jump
--          detection so missions & sleep never fight the clock.
--   3. Independent Wet Street Reflections Boost (Ctrl+Shift+R):
--        * Toggle mirror-wet RT asphalt reflections on any clear sky or preset
--          without rain particle cost, plus instant "Dry Streets Now".
--   4. Full 6-DoF Photo Mode Studio (Ctrl+Shift+P):
--        * Real-time steady-clock camera movement (stays silky-smooth even in
--          0.05x Photo Freeze!), freezes player ped & current vehicle safely,
--          auto-restores prior time scale & clock state on exit.
--        * Live Sun Scrubber ([ / ] or D-Pad Left/Right) to position sunbeams
--          and shadows while framing your shot.
--        * Pro Lens Presets (24mm, 35mm, 50mm, 85mm, 135mm), Roll, FOV, Speed.
--        * Full Keyboard + Gamepad (Xbox / DualSense) Photo Mode controls.
--        * Composition Overlays (Ctrl+Shift+G): Rule of Thirds, Golden Ratio, 2.39:1
--          Anamorphic Cinema Bars, Thirds + Cinema.
--        * Clean Hide HUD (Ctrl+Shift+H): hides game HUD, minimap, and our own pill.
--   5. Triple Control Surfaces:
--        * `vise-menu` -> Extensions -> "Golden Hour & Neon Director"
--        * VISE Overlay Studio Panel (`vise.ui.on_menu`) with full live sliders
--        * DLSS-G focus-safe Ctrl+Shift+... hotkeys (never triggers Windows Alt
--          WM_SYSKEYDOWN focus bounces or collides with driving/typing)
--
-- Threading Contract:
--   * ALL `vise.native.call` invocations happen strictly inside `vise.on_tick`
--     (and tick-thread `vise.on_unload` when `vise.native.available()` is true).
--   * UI callbacks (`vise.ui.on_menu` / `vise.ui.on_hud`) and event/menu
--     handlers ONLY read cached state, persist preferences, and queue flags.
--
-- Cross-script Event Bus contract:
--   Listens to "vise.mods.restore_all"       -> full clean restore
--   Emits      "golden_hour:preset_applied"  -> { id, name, hour, minute, weather, puddles }
--   Emits      "golden_hour:photo_mode"      -> { active, fov, roll }
--   Emits      "golden_hour:restored"        -> { reason }
-- ============================================================================

local World = require("world_helpers")
local ViseHelpers = require("vise_helpers")
local MenuBridge = require("menu_bridge")

-- Binary-verified GTA VI 1.0.2.1 global HUD enable flag (same verified hash used
-- by VISE's official `photo_mode_director.luau`). Signature: "b->" (true = show).
local HASH_SET_HUD_ENABLED = "0xE51744387071BD00"
local DEFAULT_CAM_HASH = vise.joaat("DEFAULT_SCRIPTED_CAMERA")
local ROT_ORDER_ZYX = 2
local SECONDS_PER_DAY = 86400.0
local DEFAULT_MS_PER_GAME_MINUTE = 5000.0

-- ---------------------------------------------------------------------------
-- 1. Types & Curated Presets
-- ---------------------------------------------------------------------------
type RGB = { number }

type LookPreset = {
    id: string,
    name: string,
    short_name: string,
    tagline: string,
    hour: number,
    minute: number,
    weather: string,
    puddles: number, -- 0.0..1.0 override, or -1.0 for natural
    beaufort: number, -- 0..12, or -1 for Auto
    wind: number, -- m/s floor, or -1.0 for natural
    lightning_s: number, -- > 0 triggers periodic flashes
    accent: RGB,
}

type LensPreset = {
    label: string,
    fov: number,
}

local LOOK_PRESETS: { LookPreset } = {
    {
        id = "miami_golden_hour",
        name = "Miami Golden Hour",
        short_name = "Golden Hour",
        tagline = "Warm low-angle amber sun, long shadows & subtle street sheen",
        hour = 18,
        minute = 35,
        weather = "extrasunny",
        puddles = 0.16,
        beaufort = 2,
        wind = 3.0,
        lightning_s = 0.0,
        accent = { 0.99, 0.64, 0.24 },
    },
    {
        id = "neon_wet_night",
        name = "Neon Vice Wet Night",
        short_name = "Neon Wet Night",
        tagline = "Clear starry sky + mirror-wet RT neon streets (zero rain FPS hit)",
        hour = 22,
        minute = 45,
        weather = "clear",
        puddles = 0.82,
        beaufort = 2,
        wind = 2.4,
        lightning_s = 0.0,
        accent = { 0.92, 0.30, 0.96 },
    },
    {
        id = "vice_pink_dusk",
        name = "Vice Pink Dusk",
        short_name = "Pink Dusk",
        tagline = "Magenta-violet twilight clouds as city neon lights ignite",
        hour = 19,
        minute = 25,
        weather = "clouds",
        puddles = 0.45,
        beaufort = 2,
        wind = 3.5,
        lightning_s = 0.0,
        accent = { 0.98, 0.40, 0.68 },
    },
    {
        id = "pastel_keys_sunrise",
        name = "Pastel Keys Sunrise",
        short_name = "Keys Sunrise",
        tagline = "Rose-gold dawn light over calm glassy coastal water",
        hour = 6,
        minute = 20,
        weather = "clear",
        puddles = 0.24,
        beaufort = 1,
        wind = 1.8,
        lightning_s = 0.0,
        accent = { 0.99, 0.78, 0.46 },
    },
    {
        id = "after_rain_sunset",
        name = "After-Rain Sunset",
        short_name = "After-Rain",
        tagline = "Golden sun breaking through clouds over freshly soaked asphalt",
        hour = 18,
        minute = 10,
        weather = "clouds",
        puddles = 0.90,
        beaufort = 3,
        wind = 4.6,
        lightning_s = 0.0,
        accent = { 0.98, 0.52, 0.32 },
    },
    {
        id = "bayou_morning_mist",
        name = "Bayou Morning Mist",
        short_name = "Bayou Mist",
        tagline = "Atmospheric early mist with soft dawn rays & mirror water",
        hour = 5,
        minute = 45,
        weather = "foggy",
        puddles = 0.34,
        beaufort = 0,
        wind = 1.2,
        lightning_s = 0.0,
        accent = { 0.60, 0.84, 0.88 },
    },
    {
        id = "midnight_storm",
        name = "Midnight Tropical Storm",
        short_name = "Night Storm",
        tagline = "Heavy thunderstorm, towering waves & periodic lightning flashes",
        hour = 0,
        minute = 30,
        weather = "thunder",
        puddles = 1.00,
        beaufort = 9,
        wind = 18.0,
        lightning_s = 6.5,
        accent = { 0.34, 0.76, 0.99 },
    },
    {
        id = "crisp_ocean_morning",
        name = "Crisp Ocean Morning",
        short_name = "Ocean Morning",
        tagline = "Vibrant tropical daylight with clean dry roads & gentle breeze",
        hour = 9,
        minute = 15,
        weather = "sunny",
        puddles = 0.00,
        beaufort = 2,
        wind = 3.0,
        lightning_s = 0.0,
        accent = { 0.24, 0.88, 0.78 },
    },
}

local SLOWMO_STEPS: { number } = { 1.0, 0.5, 0.25, 0.05 }

local LENS_PRESETS: { LensPreset } = {
    { label = "24mm", fov = 72.0 },
    { label = "35mm", fov = 55.0 },
    { label = "50mm", fov = 40.0 },
    { label = "85mm", fov = 26.0 },
    { label = "135mm", fov = 18.0 },
}

local GUIDE_MODES: { string } = {
    "Off",
    "Rule of Thirds",
    "Golden Ratio",
    "2.39:1 Cinema",
    "Thirds + Cinema",
}

local NATURAL_ACCENT: RGB = { 0.42, 0.78, 0.98 }

-- ---------------------------------------------------------------------------
-- 2. Pure Math & Formatting Helpers (zero native calls; safe anywhere)
-- ---------------------------------------------------------------------------
local function clamp(v: number, lo: number, hi: number): number
    if v ~= v then
        return lo
    end
    if v < lo then
        return lo
    end
    if v > hi then
        return hi
    end
    return v
end

local function clamp_int(v: number, lo: number, hi: number): number
    return math.floor(clamp(v, lo, hi) + 0.5)
end

local function lerp(a: number, b: number, t: number): number
    return a + (b - a) * t
end

local function smoothstep(t: number): number
    local x = clamp(t, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)
end

local function wrap_day_sec(sec: number): number
    local s = sec % SECONDS_PER_DAY
    if s < 0.0 then
        s += SECONDS_PER_DAY
    end
    return s
end

local function hms_to_day_sec(h: number, m: number, s: number): number
    return wrap_day_sec(h * 3600.0 + m * 60.0 + s)
end

local function day_sec_to_hms(sec: number): (number, number, number)
    local wrapped = math.floor(wrap_day_sec(sec))
    local h = math.floor(wrapped / 3600) % 24
    local m = math.floor((wrapped % 3600) / 60) % 60
    local s = wrapped % 60
    return h, m, s
end

-- Shortest signed delta (in seconds) around a 24h clock from `from_s` to `to_s`.
local function shortest_day_delta(from_s: number, to_s: number): number
    local d = wrap_day_sec(to_s) - wrap_day_sec(from_s)
    if d > SECONDS_PER_DAY * 0.5 then
        d -= SECONDS_PER_DAY
    elseif d < -SECONDS_PER_DAY * 0.5 then
        d += SECONDS_PER_DAY
    end
    return d
end

-- Smooth daylight pacing multiplier by hour-of-day (0..24):
--   Sunrise (05:30..08:00)     : ~0.35x (2.8x longer dawn)
--   Morning (08:00..10:30)     : ~1.00x (natural)
--   Midday  (10:30..15:30)     : ~2.20x (glides past harsh overhead sun)
--   Late Afternoon (15:30..16:45): ~1.00x -> 0.28x smooth ramp
--   Golden Hour (16:45..19:45) : ~0.28x (3.5x longer golden hour & sunset!)
--   Neon Night (19:45..02:30)  : ~0.55x (1.8x longer neon Vice City night)
--   Late Night (02:30..05:30)  : ~1.80x (glides briskly toward dawn)
type PacingKnot = { hour: number, mult: number }
local PACING_KNOTS: { PacingKnot } = {
    { hour = 0.00, mult = 0.55 },
    { hour = 2.00, mult = 0.60 },
    { hour = 3.00, mult = 1.80 },
    { hour = 4.75, mult = 1.80 },
    { hour = 5.50, mult = 0.35 },
    { hour = 7.75, mult = 0.35 },
    { hour = 8.75, mult = 1.00 },
    { hour = 10.25, mult = 1.00 },
    { hour = 11.25, mult = 2.20 },
    { hour = 15.00, mult = 2.20 },
    { hour = 16.25, mult = 0.85 },
    { hour = 17.00, mult = 0.28 },
    { hour = 19.60, mult = 0.28 },
    { hour = 20.50, mult = 0.55 },
    { hour = 24.00, mult = 0.55 },
}

local function smart_pacing_multiplier(day_sec: number): (number, string)
    local h = wrap_day_sec(day_sec) / 3600.0
    local mult = 1.0
    for i = 1, #PACING_KNOTS - 1 do
        local a = PACING_KNOTS[i]
        local b = PACING_KNOTS[i + 1]
        if h >= a.hour and h <= b.hour then
            local span = math.max(0.001, b.hour - a.hour)
            local u = smoothstep((h - a.hour) / span)
            mult = lerp(a.mult, b.mult, u)
            break
        end
    end
    local phase = "Day"
    if h >= 5.25 and h < 8.0 then
        phase = "Dawn"
    elseif h >= 16.5 and h < 20.0 then
        phase = "Golden Hour"
    elseif h >= 20.0 or h < 2.5 then
        phase = "Neon Night"
    elseif h >= 2.5 and h < 5.25 then
        phase = "Late Night"
    elseif h >= 10.75 and h < 15.5 then
        phase = "Midday"
    end
    return mult, phase
end

local function basis_from_euler(rx_deg: number, rz_deg: number): (number, number, number, number, number, number)
    local rx = math.rad(rx_deg)
    local rz = math.rad(rz_deg)
    local cos_x = math.cos(rx)
    local sin_x = math.sin(rx)
    local cos_z = math.cos(rz)
    local sin_z = math.sin(rz)

    -- RAGE world axes: +Y is north (yaw = 0), +X is east, +Z is up.
    local fx = -sin_z * cos_x
    local fy = cos_z * cos_x
    local fz = sin_x

    local rx_v = cos_z
    local ry_v = sin_z
    local rz_v = 0.0
    return fx, fy, fz, rx_v, ry_v, rz_v
end

local function real_clock_now(): number
    if type(vise.time) == "table" and type(vise.time.clock) == "function" then
        local ok, t = pcall(vise.time.clock)
        if ok and type(t) == "number" and t == t then
            return t
        end
    end
    return 0.0
end

-- ---------------------------------------------------------------------------
-- 3. Persistent User Preferences (`vise.storage`)
-- ---------------------------------------------------------------------------
local function load_bool(key: string, fallback: boolean): boolean
    local v = vise.storage.get(key)
    return if type(v) == "boolean" then v else fallback
end

local function load_num(key: string, fallback: number, lo: number, hi: number): number
    local v = vise.storage.get(key)
    if type(v) == "number" and v == v then
        return clamp(v, lo, hi)
    end
    return fallback
end

local function load_int(key: string, fallback: number, lo: number, hi: number): number
    return clamp_int(load_num(key, fallback, lo, hi), lo, hi)
end

-- Lighting & atmosphere preferences
local preset_index: number = load_int("preset_index", 1, 1, #LOOK_PRESETS)
local smart_pacing: boolean = load_bool("smart_pacing", false)
local smooth_transitions: boolean = load_bool("smooth_transitions", true)
local transition_duration_s: number = load_num("transition_duration_s", 2.5, 0.5, 10.0)
local sweep_sun_on_preset: boolean = load_bool("sweep_sun_on_preset", true)
local wet_streets_boost: boolean = load_bool("wet_streets_boost", false)
local wet_streets_level: number = load_num("wet_streets_level", 0.80, 0.0, 1.0)
local freeze_clock: boolean = load_bool("freeze_clock", false)
local blackout_mode: boolean = load_bool("blackout_mode", false)
local show_hud_pill: boolean = load_bool("show_hud_pill", true)
local use_12h_clock: boolean = load_bool("use_12h_clock", false)

-- Photo Mode preferences
local photo_auto_freeze: boolean = load_bool("photo_auto_freeze", true)
local photo_hide_player: boolean = load_bool("photo_hide_player", false)
local photo_keep_bars_clean: boolean = load_bool("photo_keep_bars_clean", false)
local guide_mode: number = load_int("guide_mode", 1, 1, #GUIDE_MODES) -- default Off for spotless gameplay
local cam_base_speed: number = load_num("cam_base_speed", 16.0, 2.0, 100.0)
local cam_boost_mult: number = load_num("cam_boost_mult", 3.0, 1.5, 6.0)
local cam_smoothing: number = load_num("cam_smoothing", 11.0, 3.0, 22.0)

-- ---------------------------------------------------------------------------
-- 4. Runtime Cached State & Pending Queues (render thread NEVER calls natives)
-- ---------------------------------------------------------------------------
local director_look_active = false
local active_look_name = "Natural Live"
local active_weather_key = "clear"
local active_accent: RGB = NATURAL_ACCENT
local active_puddle_level = -1.0 -- -1.0 = natural simulation
local active_beaufort = World.AUTO_BEAUFORT
local active_wind_speed = -1.0 -- -1.0 = natural simulation
local active_lightning_interval = 0.0
local lightning_accum_s = 0.0

local live_hour = 12
local live_minute = 0
local live_second = 0
local has_live_clock = false
local live_phase_label = "Day"
local live_pacing_mult = 1.0
local base_ms_per_game_min = DEFAULT_MS_PER_GAME_MINUTE
local ms_per_min_sampled = false

-- Smart pacing virtual clock
local pacing_initialized = false
local pacing_paused_by_us = false
local virtual_day_sec = hms_to_day_sec(12, 0, 0)
local last_written_day_sec = -1
local clock_poll_accum_s = 0.0
local pacing_write_accum_s = 0.0
local world_ready_cached = false
local world_ready_accum_s = 0.0
local bridge_poll_accum_s = 0.0

-- Smooth transition interpolator
type TransitionState = {
    active: boolean,
    elapsed: number,
    duration: number,
    from_weather: string,
    to_weather: string,
    from_day_sec: number,
    delta_day_sec: number,
    sweep_clock: boolean,
    from_puddles: number,
    to_puddles: number,
    from_wind: number,
    to_wind: number,
    from_beaufort: number,
    to_beaufort: number,
    last_beaufort: number,
    target_preset_idx: number,
}

local transition: TransitionState = {
    active = false,
    elapsed = 0.0,
    duration = 2.5,
    from_weather = "clear",
    to_weather = "extrasunny",
    from_day_sec = 0.0,
    delta_day_sec = 0.0,
    sweep_clock = false,
    from_puddles = 0.0,
    to_puddles = 0.16,
    from_wind = 2.0,
    to_wind = 3.0,
    from_beaufort = 2,
    to_beaufort = 2,
    last_beaufort = -1,
    target_preset_idx = 1,
}

-- Slow-motion & Clean Hide HUD state
local slowmo_index = 1
local active_time_scale = 1.0
local hide_game_hud = false

-- Photo Mode & 6-DoF Free Camera state
local photo_active = false
local cam_handle: number? = nil
local frozen_ped: string? = nil
local frozen_veh: string? = nil
local cam_x, cam_y, cam_z = 0.0, 0.0, 0.0
local vel_x, vel_y, vel_z = 0.0, 0.0, 0.0
local cam_pitch, cam_roll, cam_yaw = 0.0, 0.0, 0.0
local cam_fov = 55.0
local cam_look_speed = 82.0
local cam_roll_speed = 58.0
local cam_fov_speed = 36.0
local saved_scale_before_photo = 1.0
local saved_freeze_before_photo = false
local photo_did_auto_freeze = false
local photo_hid_player = false
local initial_prefs_applied = false

-- Pending action queues (consumed exclusively in vise.on_tick)
local pending_preset_idx: number? = nil
local pending_natural_weather = false
local pending_clock_set: { h: number, m: number, immediate: boolean }? = nil
local pending_clock_nudge_min = 0
local pending_freeze_sync = false
local pending_pacing_sync = false
local pending_wet_sync = false
local pending_dry_now = false
local pending_puddle_manual: number? = nil
local pending_beaufort_manual: number? = nil
local pending_wind_manual: number? = nil
local pending_blackout_sync = false
local pending_lightning = false
local pending_slowmo_scale: number? = nil
local pending_hud_sync = false
local pending_photo_toggle = false
local pending_photo_freeze_sync = false
local pending_photo_reset_lens = false
local pending_photo_hide_player_sync = false
local pending_restore_reason: string? = nil

-- Toast banner state
local toast_text: string? = nil
local toast_timer_id: number? = nil

-- Real-time steady clock tracker
local last_real_clock = real_clock_now()
local last_menu_sync_s = 0.0

local function show_toast(msg: string, duration_ms: number?)
    toast_text = msg
    if toast_timer_id ~= nil then
        pcall(vise.timer.cancel, toast_timer_id)
        toast_timer_id = nil
    end
    toast_timer_id = vise.timer.after(duration_ms or 2200, function()
        toast_text = nil
        toast_timer_id = nil
    end)
end

local function cancel_timers()
    if toast_timer_id ~= nil then
        pcall(vise.timer.cancel, toast_timer_id)
        toast_timer_id = nil
    end
    toast_text = nil
end

-- ---------------------------------------------------------------------------
-- 5. Hot-Reload State Preservation (`vise.hot`)
-- ---------------------------------------------------------------------------
if type(vise.hot) == "table" and type(vise.hot.take) == "function" then
    local prev = vise.hot.take()
    if type(prev) == "table" then
        if type(prev.director_look_active) == "boolean" then
            director_look_active = prev.director_look_active
        end
        if type(prev.active_look_name) == "string" then
            active_look_name = prev.active_look_name
        end
        if type(prev.active_weather_key) == "string" then
            active_weather_key = prev.active_weather_key
        end
    end
end

if type(vise.hot) == "table" and type(vise.hot.keep) == "function" then
    vise.hot.keep(function()
        return {
            director_look_active = director_look_active,
            active_look_name = active_look_name,
            active_weather_key = active_weather_key,
        }
    end)
end

-- ---------------------------------------------------------------------------
-- 6. `vise-menu` Extensions Bridge (`menu_bridge`)
-- ---------------------------------------------------------------------------
local bridge = MenuBridge.new()
local menu_page = bridge:add_menu(
    "golden_hour_director",
    "Golden Hour & Neon Director",
    "Eye-candy lighting looks, smart golden-hour pacing, wet RT reflections & 6-DoF Photo Mode."
)

local function sync_menu_state()
    menu_page:set_toggle("smart_pacing", smart_pacing)
    menu_page:set_toggle("wet_streets", wet_streets_boost)
    menu_page:set_toggle("photo_mode", photo_active)
    menu_page:set_toggle("hide_hud", hide_game_hud)
    menu_page:set_toggle("freeze_clock", freeze_clock)
    menu_page:set_toggle("smooth_transitions", smooth_transitions)
    menu_page:set_toggle("blackout", blackout_mode)
    menu_page:set_toggle("show_hud_pill", show_hud_pill)
    menu_page:set_label("cycle_look", "Cycle Look (" .. active_look_name .. ") [Ctrl+Shift+L]")
    menu_page:set_label("cycle_guides", "Photo Guides (" .. GUIDE_MODES[guide_mode] .. ") [Ctrl+Shift+G]")
    menu_page:set_label("cycle_slowmo", "Slow-Motion (" .. World.format_time_scale(active_time_scale) .. ") [Ctrl+Shift+9]")
end

local function queue_look_preset(idx: number)
    local wrapped = ((idx - 1) % #LOOK_PRESETS) + 1
    preset_index = wrapped
    vise.storage.set("preset_index", preset_index)
    local preset = LOOK_PRESETS[wrapped]
    active_look_name = preset.short_name
    active_accent = preset.accent
    pending_natural_weather = false
    pending_preset_idx = wrapped
    sync_menu_state()
    show_toast(
        string.format("%s  (%s)", preset.name, World.format_clock(preset.hour, preset.minute, nil, use_12h_clock)),
        2300
    )
end

local function queue_cycle_look()
    if not director_look_active then
        queue_look_preset(preset_index)
    elseif preset_index >= #LOOK_PRESETS then
        -- After the last look, cycle smoothly back to Natural Live World!
        preset_index = 1
        vise.storage.set("preset_index", preset_index)
        pending_preset_idx = nil
        pending_natural_weather = true
        active_look_name = "Natural Live"
        active_accent = NATURAL_ACCENT
        sync_menu_state()
        show_toast("Natural Live Weather & Sky", 2000)
    else
        queue_look_preset(preset_index + 1)
    end
end

local function set_smart_pacing(enabled: boolean)
    smart_pacing = enabled
    vise.storage.set("smart_pacing", smart_pacing)
    pending_pacing_sync = true
    sync_menu_state()
    show_toast(
        if smart_pacing then "Smart Golden-Hour Pacing ON" else "Smart Pacing OFF (Stock Clock)",
        1900
    )
end

local function set_freeze_clock(enabled: boolean)
    freeze_clock = enabled
    vise.storage.set("freeze_clock", freeze_clock)
    pending_freeze_sync = true
    sync_menu_state()
    show_toast(if freeze_clock then "Sun & Clock Frozen" else "Sun & Clock Running", 1700)
end

local function set_wet_streets(enabled: boolean)
    wet_streets_boost = enabled
    vise.storage.set("wet_streets_boost", wet_streets_boost)
    pending_wet_sync = true
    sync_menu_state()
    show_toast(
        if wet_streets_boost
            then string.format("Neon Wet Streets ON (%.0f%%)", wet_streets_level * 100.0)
            else "Wet Street Override OFF",
        1800
    )
end

local function set_hide_hud(enabled: boolean)
    hide_game_hud = enabled
    pending_hud_sync = true
    sync_menu_state()
    if not hide_game_hud then
        show_toast("Game HUD Restored", 1500)
    end
end

local function set_blackout(enabled: boolean)
    blackout_mode = enabled
    vise.storage.set("blackout_mode", blackout_mode)
    pending_blackout_sync = true
    sync_menu_state()
    show_toast(if blackout_mode then "City Blackout ON" else "City Lights Restored", 1700)
end

local function set_smooth_transitions(enabled: boolean)
    smooth_transitions = enabled
    vise.storage.set("smooth_transitions", smooth_transitions)
    sync_menu_state()
end

local function set_show_hud_pill(enabled: boolean)
    show_hud_pill = enabled
    vise.storage.set("show_hud_pill", show_hud_pill)
    sync_menu_state()
end

local function cycle_guide_mode()
    guide_mode = (guide_mode % #GUIDE_MODES) + 1
    vise.storage.set("guide_mode", guide_mode)
    sync_menu_state()
    show_toast("Guides: " .. GUIDE_MODES[guide_mode], 1600)
end

local function queue_slowmo_scale(scale: number)
    local clamped = World.clamp_time_scale(scale)
    active_time_scale = clamped
    pending_slowmo_scale = clamped
    sync_menu_state()
    show_toast("Time Scale: " .. World.format_time_scale(clamped), 1500)
end

local function cycle_slowmo()
    slowmo_index = (slowmo_index % #SLOWMO_STEPS) + 1
    queue_slowmo_scale(SLOWMO_STEPS[slowmo_index])
end

-- Register `vise-menu` toggles & actions (compact footprint for 32 KiB shared budget)
menu_page:add_action("cycle_look", "Cycle Look (Natural Live) [Ctrl+Shift+L]", "Step through 8 curated Leonida lighting looks and Natural Live.", queue_cycle_look)
menu_page:add_toggle("photo_mode", "Photo Mode 6-DoF Camera [Ctrl+Shift+P]", "Enter/exit smooth 6-DoF Free Camera with live sun scrub & lens controls.", false, function(on: boolean)
    if on ~= photo_active then
        pending_photo_toggle = true
    end
end)
menu_page:add_toggle("hide_hud", "Clean Hide HUD [Ctrl+Shift+H]", "Hide game HUD, minimap, and status pill for spotless screenshots.", false, set_hide_hud)
menu_page:add_toggle("smart_pacing", "Smart Golden-Hour Pacing [Ctrl+Shift+K]", "Opt-in: slows sunrise, golden hour & neon nights (updates clock gently every 2s).", smart_pacing, set_smart_pacing)
menu_page:add_toggle("wet_streets", "Neon Wet Streets Boost [Ctrl+Shift+R]", "Mirror-wet RT reflections on clear skies with zero rain FPS penalty.", wet_streets_boost, set_wet_streets)
menu_page:add_toggle("freeze_clock", "Freeze Sun & Clock [Ctrl+Shift+C]", "Lock the sun at the exact current angle.", freeze_clock, set_freeze_clock)
menu_page:add_action("look_golden_hour", "Look: Miami Golden Hour (18:35)", LOOK_PRESETS[1].tagline, function() queue_look_preset(1) end)
menu_page:add_action("look_neon_wet", "Look: Neon Vice Wet Night (22:45)", LOOK_PRESETS[2].tagline, function() queue_look_preset(2) end)
menu_page:add_action("look_pink_dusk", "Look: Vice Pink Dusk (19:25)", LOOK_PRESETS[3].tagline, function() queue_look_preset(3) end)
menu_page:add_action("look_keys_sunrise", "Look: Pastel Keys Sunrise (06:20)", LOOK_PRESETS[4].tagline, function() queue_look_preset(4) end)
menu_page:add_action("look_after_rain", "Look: After-Rain Sunset (18:10)", LOOK_PRESETS[5].tagline, function() queue_look_preset(5) end)
menu_page:add_action("look_bayou_mist", "Look: Bayou Morning Mist (05:45)", LOOK_PRESETS[6].tagline, function() queue_look_preset(6) end)
menu_page:add_action("look_night_storm", "Look: Midnight Storm (00:30)", LOOK_PRESETS[7].tagline, function() queue_look_preset(7) end)
menu_page:add_action("look_ocean_morning", "Look: Crisp Ocean Morning (09:15)", LOOK_PRESETS[8].tagline, function() queue_look_preset(8) end)
menu_page:add_action("cycle_guides", "Photo Guides (Off) [Ctrl+Shift+G]", "Cycle Off, Rule of Thirds, Golden Ratio, and 2.39:1 Anamorphic Cinema Bars.", cycle_guide_mode)
menu_page:add_action("cycle_slowmo", "Slow-Motion (1.00x) [Ctrl+Shift+9]", "Step time scale: 1.00x -> 0.50x -> 0.25x -> 0.05x.", cycle_slowmo)
menu_page:add_toggle("smooth_transitions", "Smooth Look Transitions", "Blend weather, puddles, ocean & sun sweep smoothly when switching looks.", smooth_transitions, set_smooth_transitions)
menu_page:add_toggle("blackout", "City Blackout (Starry Sky)", "Disable distant city LOD lights for dramatic night photography.", blackout_mode, set_blackout)
menu_page:add_toggle("show_hud_pill", "Show Director Pill", "Toggle compact status pill (always auto-hides when Clean Hide HUD is ON).", show_hud_pill, set_show_hud_pill)
menu_page:add_action("lightning_now", "Trigger Lightning Flash", "Fire an instant lightning bolt across the sky.", function()
    pending_lightning = true
    show_toast("Lightning Flash!", 1200)
end)
menu_page:add_action("restore_all", "Restore Natural World [Ctrl+Shift+0]", "Exit Photo Mode, restore HUD, dynamic weather, natural clock & 1.00x.", function()
    pending_restore_reason = "menu_reset"
end)

sync_menu_state()
bridge:sync(true)

-- DLSS-G focus-safe Ctrl+Shift hotkeys (never triggers Windows Alt menu focus bounce!)
local key_cycle_look = MenuBridge.bind_key("L", { ctrl = true, shift = true })
local key_photo_mode = MenuBridge.bind_key("P", { ctrl = true, shift = true })
local key_hide_hud = MenuBridge.bind_key("H", { ctrl = true, shift = true })
local key_wet_streets = MenuBridge.bind_key("R", { ctrl = true, shift = true })
local key_smart_pacing = MenuBridge.bind_key("K", { ctrl = true, shift = true })
local key_freeze_clock = MenuBridge.bind_key("C", { ctrl = true, shift = true })
local key_cycle_slowmo = MenuBridge.bind_key("9", { ctrl = true, shift = true })
local key_cycle_guides = MenuBridge.bind_key("G", { ctrl = true, shift = true })
local key_restore_all = MenuBridge.bind_key("0", { ctrl = true, shift = true })

-- Photo Mode in-camera rising-edge keys (only polled while Photo Mode is active)
local key_sun_back = MenuBridge.bind_key("LBRACKET")
local key_sun_fwd = MenuBridge.bind_key("RBRACKET")
local key_cam_reset = MenuBridge.bind_key("R")

-- Cross-script clean restore event
vise.events.on("vise.mods.restore_all", function()
    pending_restore_reason = "restore_all"
end)

-- ---------------------------------------------------------------------------
-- 7. Native Execution Layer (STRICTLY called inside `vise.on_tick`)
-- ---------------------------------------------------------------------------
local function is_world_ready_for_clock(): boolean
    local ped = ViseHelpers.player_ped()
    if ped == nil then
        return false
    end
    if ViseHelpers.is_player_switch_in_progress() then
        return false
    end
    local ok_fade, faded_out = pcall(vise.native.call, "CAMERA::IS_SCREEN_FADED_OUT", "->b")
    if ok_fade and faded_out == true then
        return false
    end
    return true
end

local function apply_hud_visibility_native(hidden: boolean)
    local visible = not hidden
    pcall(vise.native.call, HASH_SET_HUD_ENABLED, "b->", visible)
    pcall(vise.native.call, "MAP::_SET_SHOW_MINIMAP_OVERRIDE", "b->", visible)
end

local function apply_puddle_native(level: number)
    active_puddle_level = level
    if level < 0.0 then
        ViseHelpers.set_puddle_level_override(-1.0)
    else
        ViseHelpers.set_puddle_level_override(clamp(level, 0.0, 1.0))
    end
end

local function apply_wind_native(speed: number)
    active_wind_speed = speed
    ViseHelpers.set_wind_speed(speed)
end

local function apply_blackout_native(enabled: boolean)
    pcall(vise.native.call, "GRAPHICS::DISABLE_LODLIGHTS", "b->", enabled)
end

local function set_clock_native(day_sec: number, immediate: boolean)
    local h, m, s = day_sec_to_hms(day_sec)
    World.set_clock(h, m, s, immediate)
    live_hour = h
    live_minute = m
    live_second = s
    has_live_clock = true
    virtual_day_sec = wrap_day_sec(day_sec)
    last_written_day_sec = math.floor(virtual_day_sec)
    local mult, phase = smart_pacing_multiplier(virtual_day_sec)
    live_pacing_mult = mult
    live_phase_label = phase
end

local function sync_clock_pause_native()
    -- Keep clock paused if user explicitly froze it, OR Photo Mode froze it, OR Smart Pacing drives it.
    local want_paused = freeze_clock or (photo_active and photo_did_auto_freeze) or (smart_pacing and pacing_initialized)
    World.pause_clock(want_paused)
    pacing_paused_by_us = want_paused
end

local function apply_preset_immediately_native(idx: number)
    local preset = LOOK_PRESETS[idx]
    if preset == nil then
        return
    end

    transition.active = false
    director_look_active = true
    active_look_name = preset.short_name
    active_weather_key = preset.weather
    active_accent = preset.accent
    active_lightning_interval = preset.lightning_s
    lightning_accum_s = 0.0

    local target_sec = hms_to_day_sec(preset.hour, preset.minute, 0)
    set_clock_native(target_sec, true)
    World.set_weather(preset.weather, true)

    local eff_puddles = if wet_streets_boost then math.max(preset.puddles, wet_streets_level) else preset.puddles
    apply_puddle_native(eff_puddles)
    if eff_puddles == 0.0 then
        ViseHelpers.remove_wetness()
    end

    active_beaufort = preset.beaufort
    World.set_ocean_beaufort(preset.beaufort, preset.beaufort >= 0)
    apply_wind_native(preset.wind)
    sync_clock_pause_native()
    sync_menu_state()

    vise.events.emit("golden_hour:preset_applied", {
        id = preset.id,
        name = preset.name,
        hour = preset.hour,
        minute = preset.minute,
        weather = preset.weather,
        puddles = eff_puddles,
    })
    vise.log(string.format(
        "golden_hour_director: applied '%s' (%02d:%02d, %s, puddles=%.2f, B%d)",
        preset.name,
        preset.hour,
        preset.minute,
        preset.weather,
        eff_puddles,
        preset.beaufort
    ))
end

local function start_preset_transition_native(idx: number)
    local preset = LOOK_PRESETS[idx]
    if preset == nil then
        return
    end

    if not smooth_transitions or transition_duration_s <= 0.1 then
        apply_preset_immediately_native(idx)
        return
    end

    local ok_clk, ch, cm, cs = World.get_clock()
    local cur_sec = if ok_clk then hms_to_day_sec(ch, cm, cs) else virtual_day_sec
    local target_sec = hms_to_day_sec(preset.hour, preset.minute, 0)

    local eff_to_puddles = if wet_streets_boost then math.max(preset.puddles, wet_streets_level) else preset.puddles
    local cur_puddles = if active_puddle_level >= 0.0 then active_puddle_level else 0.0
    local cur_wind = if active_wind_speed >= 0.0 then active_wind_speed else 2.5
    local cur_beaufort = if active_beaufort >= 0 then active_beaufort else 2

    transition.active = true
    transition.elapsed = 0.0
    transition.duration = clamp(transition_duration_s, 0.5, 10.0)
    transition.from_weather = active_weather_key
    transition.to_weather = preset.weather
    transition.from_day_sec = cur_sec
    transition.delta_day_sec = shortest_day_delta(cur_sec, target_sec)
    transition.sweep_clock = sweep_sun_on_preset
    transition.from_puddles = cur_puddles
    transition.to_puddles = eff_to_puddles
    transition.from_wind = cur_wind
    transition.to_wind = if preset.wind >= 0.0 then preset.wind else 2.5
    transition.from_beaufort = cur_beaufort
    transition.to_beaufort = if preset.beaufort >= 0 then preset.beaufort else 2
    transition.last_beaufort = -1
    transition.target_preset_idx = idx

    director_look_active = true
    active_look_name = preset.short_name
    active_accent = preset.accent
    active_lightning_interval = preset.lightning_s
    lightning_accum_s = 0.0

    if not sweep_sun_on_preset then
        set_clock_native(target_sec, true)
    end
    sync_menu_state()
end

local function tick_preset_transition_native(real_dt: number)
    if not transition.active then
        return
    end

    transition.elapsed += real_dt
    local raw_t = clamp(transition.elapsed / transition.duration, 0.0, 1.0)
    local u = smoothstep(raw_t)

    -- Smoothly blend weather states
    World.set_weather(transition.from_weather, true, transition.to_weather, u)

    -- Smoothly blend puddles & wind
    local p = lerp(transition.from_puddles, transition.to_puddles, u)
    apply_puddle_native(p)
    local w = lerp(transition.from_wind, transition.to_wind, u)
    apply_wind_native(w)

    -- Smoothly step ocean Beaufort scale when integer value changes
    local b_int = clamp_int(lerp(transition.from_beaufort, transition.to_beaufort, u), 0, 12)
    if b_int ~= transition.last_beaufort then
        transition.last_beaufort = b_int
        active_beaufort = b_int
        World.set_ocean_beaufort(b_int, true)
    end

    -- Optional cinematic sun-arc sweep
    if transition.sweep_clock then
        local sweep_sec = wrap_day_sec(transition.from_day_sec + transition.delta_day_sec * u)
        set_clock_native(sweep_sec, false)
    end

    if raw_t >= 1.0 then
        transition.active = false
        local preset = LOOK_PRESETS[transition.target_preset_idx]
        active_weather_key = transition.to_weather
        if preset ~= nil then
            World.set_weather(preset.weather, true)
            if transition.to_puddles == 0.0 then
                ViseHelpers.remove_wetness()
            end
            set_clock_native(hms_to_day_sec(preset.hour, preset.minute, 0), false)
            sync_clock_pause_native()
            vise.events.emit("golden_hour:preset_applied", {
                id = preset.id,
                name = preset.name,
                hour = preset.hour,
                minute = preset.minute,
                weather = preset.weather,
                puddles = transition.to_puddles,
            })
        end
    end
end

local function clear_weather_look_native()
    transition.active = false
    director_look_active = false
    active_look_name = "Natural Live"
    active_accent = NATURAL_ACCENT
    active_lightning_interval = 0.0
    lightning_accum_s = 0.0

    World.reset_weather()
    World.reset_ocean_beaufort()
    active_beaufort = World.AUTO_BEAUFORT
    apply_wind_native(-1.0)
    if wet_streets_boost then
        apply_puddle_native(wet_streets_level)
    else
        apply_puddle_native(-1.0)
    end
    sync_menu_state()
end

-- ---------------------------------------------------------------------------
-- 8. 6-DoF Photo Mode Camera Engine (strictly called inside `vise.on_tick`)
-- ---------------------------------------------------------------------------
local function exit_photo_mode_native(reason: string, skip_restore_world: boolean?)
    if cam_handle ~= nil then
        local cam = cam_handle
        pcall(vise.native.call, "CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, true, 220, true, false, 0)
        local ok_ex, exists = pcall(vise.native.call, "CAMERA::DOES_CAM_EXIST", "i32->b", cam)
        if ok_ex and exists then
            pcall(vise.native.call, "CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, false)
            pcall(vise.native.call, "CAMERA::DESTROY_CAM", "i32,b->", cam, false)
        end
        cam_handle = nil
    end

    pcall(vise.native.call, "STREAMING::CLEAR_FOCUS", "->")

    if frozen_veh ~= nil then
        if ViseHelpers.entity_exists(frozen_veh) then
            pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", frozen_veh, false)
        end
        frozen_veh = nil
    end

    local ped = frozen_ped or ViseHelpers.player_ped()
    if ped ~= nil and ViseHelpers.entity_exists(ped) then
        pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
        if photo_hid_player then
            pcall(vise.native.call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
        end
    end
    frozen_ped = nil
    photo_hid_player = false

    local was_active = photo_active
    local did_freeze = photo_did_auto_freeze
    photo_active = false
    photo_did_auto_freeze = false
    vel_x, vel_y, vel_z = 0.0, 0.0, 0.0

    if was_active and skip_restore_world ~= true then
        if did_freeze then
            local _, applied = World.set_time_scale(saved_scale_before_photo)
            active_time_scale = applied
            freeze_clock = saved_freeze_before_photo
            sync_clock_pause_native()
        end
        sync_menu_state()
        show_toast("Photo Mode OFF", 1500)
        vise.events.emit("golden_hour:photo_mode", { active = false, fov = cam_fov, roll = cam_roll })
        vise.log("golden_hour_director: Photo Mode OFF (" .. reason .. ")")
    end
end

local function enter_photo_mode_native()
    local ped = ViseHelpers.player_ped()
    if ped == nil then
        show_toast("Photo Mode unavailable right now", 1800)
        return
    end

    local ok_c, gx, gy, gz = pcall(vise.native.call, "CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    if ok_c then
        cam_x, cam_y, cam_z = gx, gy, gz
    else
        local ok_p, px, py, pz = ViseHelpers.entity_coords(ped)
        if not ok_p then
            show_toast("Photo Mode: coords unavailable", 1800)
            return
        end
        cam_x, cam_y, cam_z = px, py, pz + 1.5
    end

    -- GTA VI 1.0.2.1 CAMERA::GET_GAMEPLAY_CAM_ROT returns Euler angles in RADIANS.
    local ok_r, rx, ry, rz = pcall(vise.native.call, "CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", ROT_ORDER_ZYX)
    if ok_r then
        cam_pitch = clamp(math.deg(rx), -89.0, 89.0)
        cam_roll = clamp(math.deg(ry), -85.0, 85.0)
        cam_yaw = math.deg(rz) % 360.0
    else
        cam_pitch, cam_roll, cam_yaw = 0.0, 0.0, 0.0
    end

    local ok_f, gfov = pcall(vise.native.call, "CAMERA::GET_GAMEPLAY_CAM_FOV", "->f32")
    cam_fov = if ok_f and type(gfov) == "number" and gfov >= 15.0 and gfov <= 120.0 then gfov else 55.0

    local ok_cam, cam = pcall(
        vise.native.call,
        "CAMERA::CREATE_CAMERA_WITH_PARAMS",
        "u32,v3,v3,f32,b,i32->i32",
        DEFAULT_CAM_HASH,
        cam_x,
        cam_y,
        cam_z,
        math.rad(cam_pitch),
        math.rad(cam_roll),
        math.rad(cam_yaw),
        cam_fov,
        true,
        ROT_ORDER_ZYX
    )
    if not ok_cam or type(cam) ~= "number" or cam == 0 then
        show_toast("Photo Mode: camera creation failed", 1800)
        return
    end

    cam_handle = cam
    pcall(vise.native.call, "CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
    pcall(vise.native.call, "CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, true, 220, true, false, 0)

    -- Freeze ped AND current vehicle (if driving) so motion shots stay rock-solid.
    frozen_ped = ped
    pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
    local veh = ViseHelpers.current_vehicle()
    if veh ~= nil and veh ~= ped then
        frozen_veh = veh
        pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", veh, true)
    else
        frozen_veh = nil
    end

    if photo_hide_player then
        pcall(vise.native.call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, false)
        photo_hid_player = true
    else
        photo_hid_player = false
    end

    -- Snapshot prior time scale & clock freeze so exiting restores gameplay seamlessly.
    saved_scale_before_photo = active_time_scale
    saved_freeze_before_photo = freeze_clock
    photo_active = true
    photo_did_auto_freeze = false
    vel_x, vel_y, vel_z = 0.0, 0.0, 0.0

    if photo_auto_freeze then
        -- 0.05x avoids the GTA VI 1.0.2.1 0.0 g_TimeScaleLocked engine trap!
        photo_did_auto_freeze = true
        local _, applied = World.set_time_scale(0.05)
        active_time_scale = applied
        sync_clock_pause_native()
    end

    sync_menu_state()
    show_toast("Photo Mode ON  |  [ / ] Sun Scrub  |  Ctrl+Shift+H Clean Capture", 2600)
    vise.events.emit("golden_hour:photo_mode", { active = true, fov = cam_fov, roll = cam_roll })
    vise.log(string.format("golden_hour_director: Photo Mode ON at (%.1f, %.1f, %.1f)", cam_x, cam_y, cam_z))
end

local function step_photo_camera_native(real_dt: number)
    if not photo_active or cam_handle == nil then
        return
    end

    local ok_ex, exists = pcall(vise.native.call, "CAMERA::DOES_CAM_EXIST", "i32->b", cam_handle)
    if not ok_ex or not exists then
        cam_handle = nil
        exit_photo_mode_native("camera released by game")
        return
    end

    local pad = vise.input.pad_connected()

    -- Gamepad Photo Mode quick actions (only while Photo Mode is active)
    if pad then
        if vise.input.pad_just_pressed("B") then
            exit_photo_mode_native("gamepad exit")
            return
        end
        if vise.input.pad_just_pressed("Y") then
            set_hide_hud(not hide_game_hud)
        end
        if vise.input.pad_just_pressed("X") then
            cycle_guide_mode()
        end
        if vise.input.pad_just_pressed("DPAD_LEFT") then
            pending_clock_nudge_min -= 15
        elseif vise.input.pad_just_pressed("DPAD_RIGHT") then
            pending_clock_nudge_min += 15
        end
    end

    -- Keyboard quick actions inside Photo Mode
    if key_sun_back() then
        pending_clock_nudge_min -= 15
    elseif key_sun_fwd() then
        pending_clock_nudge_min += 15
    end

    if key_cam_reset() or pending_photo_reset_lens then
        pending_photo_reset_lens = false
        cam_roll = 0.0
        cam_fov = 55.0
        show_toast("Lens Reset (35mm / Roll 0)", 1400)
    end

    -- Look (Arrow keys + Right Stick)
    local look_x = 0.0
    local look_y = 0.0
    if vise.input.is_down("UP") then look_y += 1.0 end
    if vise.input.is_down("DOWN") then look_y -= 1.0 end
    if vise.input.is_down("LEFT") then look_x += 1.0 end
    if vise.input.is_down("RIGHT") then look_x -= 1.0 end
    if pad then
        look_x -= vise.input.pad_axis("RX")
        look_y += vise.input.pad_axis("RY")
    end

    local fine_down = vise.input.is_down("TAB")
    local fine_mult = if fine_down then 0.30 else 1.0
    cam_pitch = clamp(cam_pitch + look_y * cam_look_speed * fine_mult * real_dt, -89.0, 89.0)
    cam_yaw = (cam_yaw + look_x * cam_look_speed * fine_mult * real_dt) % 360.0

    -- Roll (Q/E or LB/RB) and Speed Tuning (Tab+Q/E) - zero Alt usage so DLSS-G stays locked!
    if fine_down then
        if vise.input.is_down("Q") then
            cam_base_speed = clamp(cam_base_speed - 22.0 * real_dt, 2.0, 100.0)
        end
        if vise.input.is_down("E") then
            cam_base_speed = clamp(cam_base_speed + 22.0 * real_dt, 2.0, 100.0)
        end
    else
        local roll_in = 0.0
        if vise.input.is_down("Q") then roll_in -= 1.0 end
        if vise.input.is_down("E") then roll_in += 1.0 end
        if pad then
            if vise.input.pad_is_down("LB") then roll_in -= 1.0 end
            if vise.input.pad_is_down("RB") then roll_in += 1.0 end
        end
        if roll_in ~= 0.0 then
            cam_roll = clamp(cam_roll + roll_in * cam_roll_speed * real_dt, -85.0, 85.0)
        end
    end

    -- FOV Zoom (Z/C or D-Pad Up/Down)
    local fov_in = 0.0
    if vise.input.is_down("Z") then fov_in -= 1.0 end
    if vise.input.is_down("C") then fov_in += 1.0 end
    if pad then
        if vise.input.pad_is_down("DPAD_UP") then fov_in -= 1.0 end
        if vise.input.pad_is_down("DPAD_DOWN") then fov_in += 1.0 end
    end
    if fov_in ~= 0.0 then
        cam_fov = clamp(cam_fov + fov_in * cam_fov_speed * fine_mult * real_dt, 14.0, 115.0)
    end

    -- 6-DoF Movement (WASD + Space/Ctrl + Left Stick + RT/LT)
    local fx, fy, fz, rx, ry, rz = basis_from_euler(cam_pitch, cam_yaw)
    local move_f = 0.0
    local move_r = 0.0
    local move_u = 0.0

    if vise.input.is_down("W") then move_f += 1.0 end
    if vise.input.is_down("S") then move_f -= 1.0 end
    if vise.input.is_down("D") then move_r += 1.0 end
    if vise.input.is_down("A") then move_r -= 1.0 end
    if vise.input.is_down("SPACE") then move_u += 1.0 end
    if vise.input.is_down("CTRL") then move_u -= 1.0 end

    if pad then
        move_f += vise.input.pad_axis("LY")
        move_r += vise.input.pad_axis("LX")
        move_u += vise.input.pad_axis("RT") - vise.input.pad_axis("LT")
    end

    local speed = cam_base_speed * fine_mult
    if vise.input.is_down("SHIFT") or (pad and vise.input.pad_is_down("LS")) then
        speed *= cam_boost_mult
    end

    local tvx = (fx * move_f + rx * move_r) * speed
    local tvy = (fy * move_f + ry * move_r) * speed
    local tvz = (fz * move_f + rz * move_r + move_u) * speed

    local alpha = clamp(1.0 - math.exp(-cam_smoothing * real_dt), 0.0, 1.0)
    vel_x += (tvx - vel_x) * alpha
    vel_y += (tvy - vel_y) * alpha
    vel_z += (tvz - vel_z) * alpha

    cam_x += vel_x * real_dt
    cam_y += vel_y * real_dt
    cam_z += vel_z * real_dt

    local cam = cam_handle :: number
    pcall(vise.native.call, "CAMERA::SET_CAM_COORD", "i32,v3,b->", cam, cam_x, cam_y, cam_z, false)
    pcall(
        vise.native.call,
        "CAMERA::SET_CAM_ROT",
        "i32,v3,i32,b->",
        cam,
        math.rad(cam_pitch),
        math.rad(cam_roll),
        math.rad(cam_yaw),
        ROT_ORDER_ZYX,
        false
    )
    pcall(vise.native.call, "CAMERA::SET_CAM_FOV", "i32,f32->", cam, cam_fov)
    pcall(vise.native.call, "STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", cam_x, cam_y, cam_z, vel_x, vel_y, vel_z)
end

-- ---------------------------------------------------------------------------
-- 9. Clean Full Restore & Unload Lifecycle
-- ---------------------------------------------------------------------------
local function restore_everything_native(reason: string, is_unload: boolean?)
    transition.active = false
    director_look_active = false
    active_look_name = "Natural Live"
    active_accent = NATURAL_ACCENT
    active_lightning_interval = 0.0
    lightning_accum_s = 0.0
    active_puddle_level = -1.0
    active_beaufort = World.AUTO_BEAUFORT
    active_wind_speed = -1.0
    slowmo_index = 1
    active_time_scale = 1.0
    hide_game_hud = false
    freeze_clock = false
    wet_streets_boost = false
    blackout_mode = false
    pacing_initialized = false
    pacing_paused_by_us = false

    if is_unload then
        cancel_timers()
    else
        smart_pacing = false
        vise.storage.set("smart_pacing", false)
        vise.storage.set("freeze_clock", false)
        vise.storage.set("wet_streets_boost", false)
        vise.storage.set("blackout_mode", false)
    end

    pending_preset_idx = nil
    pending_natural_weather = false
    pending_clock_set = nil
    pending_clock_nudge_min = 0
    pending_freeze_sync = false
    pending_pacing_sync = false
    pending_wet_sync = false
    pending_dry_now = false
    pending_puddle_manual = nil
    pending_beaufort_manual = nil
    pending_wind_manual = nil
    pending_blackout_sync = false
    pending_lightning = false
    pending_slowmo_scale = nil
    pending_hud_sync = false
    pending_photo_toggle = false
    pending_photo_freeze_sync = false
    pending_photo_reset_lens = false
    pending_photo_hide_player_sync = false
    pending_restore_reason = nil

    if reason ~= "shutdown" and vise.native.available() then
        if photo_active or cam_handle ~= nil or frozen_ped ~= nil or frozen_veh ~= nil then
            exit_photo_mode_native(reason, true)
        end
        pcall(vise.native.call, "CAMERA::_RESET_GAMEPLAY_CAM_HEADING_AND_PITCH", "->")
        apply_hud_visibility_native(false)
        World.reset_all()
        ViseHelpers.set_puddle_level_override(-1.0)
        ViseHelpers.set_wind_speed(-1.0)
        apply_blackout_native(false)
    else
        photo_active = false
        photo_did_auto_freeze = false
        cam_handle = nil
        frozen_ped = nil
        frozen_veh = nil
    end

    sync_menu_state()
    if not is_unload then
        bridge:sync(true)
        show_toast("Restored Natural World, HUD & Camera", 2200)
    elseif reason ~= "reload" then
        pcall(function()
            bridge:sync(true)
        end)
    end
    vise.log("golden_hour_director: clean restore complete (" .. reason .. ")")
    pcall(vise.events.emit, "golden_hour:restored", { reason = reason })
end

if type(vise.on_unload) == "function" then
    pcall(vise.on_unload, function(reason: string?)
        restore_everything_native(reason or "unload", true)
    end)
end

if not vise.native.available() then
    vise.log("golden_hour_director: loaded in offline mode (natives unavailable)")
else
    vise.log("golden_hour_director: ready (Ctrl+Shift+L Looks | Ctrl+Shift+P Photo | Ctrl+Shift+R Wet | Ctrl+Shift+K Pacing | Ctrl+Shift+H HUD | Ctrl+Shift+0 Restore)")
end

-- ---------------------------------------------------------------------------
-- 10. Main Tick Loop (all `vise.native.call` work runs here)
-- ---------------------------------------------------------------------------
vise.on_tick(function(dt: number)
    -- Compute real wall-clock delta so Photo Mode camera & smooth transitions stay
    -- silky-smooth even while simulation is slowed to 0.05x!
    local now_clk = real_clock_now()
    local real_dt = if last_real_clock > 0.0 and now_clk > last_real_clock
        then clamp(now_clk - last_real_clock, 0.001, 0.1)
        else clamp(if dt > 0.0 then dt else (1.0 / 60.0), 0.001, 0.1)
    if now_clk > 0.0 then
        last_real_clock = now_clk
    end

    -- 1) Poll `vise-menu` Extensions commands at 2 Hz (avoids per-frame disk I/O!)
    bridge_poll_accum_s += real_dt
    if bridge_poll_accum_s >= 0.5 then
        bridge_poll_accum_s = 0.0
        bridge:poll()
    end

    -- 2) Rising-edge DLSS-G focus-safe Ctrl+Shift hotkeys
    if key_restore_all() then
        pending_restore_reason = "hotkey"
    elseif key_freeze_clock() then
        set_freeze_clock(not freeze_clock)
    elseif key_cycle_look() then
        queue_cycle_look()
    elseif key_photo_mode() then
        pending_photo_toggle = true
    elseif key_hide_hud() then
        set_hide_hud(not hide_game_hud)
    elseif key_wet_streets() then
        set_wet_streets(not wet_streets_boost)
    elseif key_smart_pacing() then
        set_smart_pacing(not smart_pacing)
    elseif key_cycle_slowmo() then
        cycle_slowmo()
    elseif key_cycle_guides() then
        cycle_guide_mode()
    end

    -- 3) Sync dirty `custom_menu.json` at most 4 Hz
    last_menu_sync_s += real_dt
    if bridge:is_dirty() and last_menu_sync_s >= 0.25 then
        last_menu_sync_s = 0.0
        bridge:sync(false)
    end

    -- 4) Handle full restore request
    if pending_restore_reason ~= nil then
        local reason = pending_restore_reason
        pending_restore_reason = nil
        restore_everything_native(reason, false)
        return
    end

    if not vise.native.available() then
        return
    end

    -- 5) Fast-path idle exit: ZERO native calls per frame when idle!
    local has_pending = pending_photo_toggle
        or pending_photo_freeze_sync
        or pending_photo_hide_player_sync
        or pending_hud_sync
        or pending_natural_weather
        or pending_preset_idx ~= nil
        or pending_clock_set ~= nil
        or pending_clock_nudge_min ~= 0
        or pending_wet_sync
        or pending_puddle_manual ~= nil
        or pending_dry_now
        or pending_beaufort_manual ~= nil
        or pending_wind_manual ~= nil
        or pending_blackout_sync
        or pending_lightning
        or pending_slowmo_scale ~= nil
        or pending_freeze_sync
        or pending_pacing_sync

    local needs_active_loop = has_pending
        or photo_active
        or transition.active
        or smart_pacing
        or (director_look_active and active_lightning_interval > 0.0)
        or (not initial_prefs_applied and (wet_streets_boost or blackout_mode or freeze_clock))

    if not needs_active_loop then
        -- Only poll clock at 0.5 Hz when the HUD pill is visible; otherwise 0 natives/sec!
        if show_hud_pill then
            clock_poll_accum_s += real_dt
            if clock_poll_accum_s >= 2.0 then
                clock_poll_accum_s = 0.0
                local ok_c, ch, cm, cs = World.get_clock()
                if ok_c then
                    live_hour, live_minute, live_second = ch, cm, cs
                    has_live_clock = true
                    local sec = hms_to_day_sec(ch, cm, cs)
                    local mult, phase = smart_pacing_multiplier(sec)
                    live_pacing_mult = mult
                    live_phase_label = phase
                end
            end
        end
        return
    end

    -- Poll world readiness at 1 Hz (or immediately while uninitialized)
    world_ready_accum_s += real_dt
    if world_ready_accum_s >= 1.0 or not world_ready_cached then
        world_ready_accum_s = 0.0
        world_ready_cached = is_world_ready_for_clock()
    end
    local world_ready = world_ready_cached

    if not ms_per_min_sampled and world_ready then
        local ok_ms, ms = ViseHelpers.get_ms_per_game_minute()
        if ok_ms and type(ms) == "number" and ms >= 500 and ms <= 60000 then
            base_ms_per_game_min = ms
            ms_per_min_sampled = true
        end
    end
    if not initial_prefs_applied and world_ready then
        initial_prefs_applied = true
        if wet_streets_boost then
            pending_wet_sync = true
        end
        if blackout_mode then
            pending_blackout_sync = true
        end
        if freeze_clock then
            pending_freeze_sync = true
        end
    end

    -- 6) Flush queued native actions
    if pending_photo_toggle then
        pending_photo_toggle = false
        if photo_active then
            exit_photo_mode_native("toggled off")
        else
            enter_photo_mode_native()
        end
    end

    if pending_photo_freeze_sync then
        pending_photo_freeze_sync = false
        if photo_active then
            if photo_auto_freeze and not photo_did_auto_freeze then
                saved_scale_before_photo = active_time_scale
                saved_freeze_before_photo = freeze_clock
                photo_did_auto_freeze = true
                local _, applied = World.set_time_scale(0.05)
                active_time_scale = applied
                sync_clock_pause_native()
            elseif not photo_auto_freeze and photo_did_auto_freeze then
                photo_did_auto_freeze = false
                local _, applied = World.set_time_scale(saved_scale_before_photo)
                active_time_scale = applied
                freeze_clock = saved_freeze_before_photo
                sync_clock_pause_native()
            end
            sync_menu_state()
        end
    end

    if pending_photo_hide_player_sync then
        pending_photo_hide_player_sync = false
        if photo_active and frozen_ped ~= nil and ViseHelpers.entity_exists(frozen_ped) then
            pcall(vise.native.call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", frozen_ped, not photo_hide_player)
            photo_hid_player = photo_hide_player
        end
    end

    if pending_hud_sync then
        pending_hud_sync = false
        apply_hud_visibility_native(hide_game_hud)
    end

    if pending_natural_weather then
        pending_natural_weather = false
        clear_weather_look_native()
    end

    if pending_preset_idx ~= nil then
        local idx = pending_preset_idx
        pending_preset_idx = nil
        start_preset_transition_native(idx)
    end

    if pending_clock_set ~= nil then
        local req = pending_clock_set
        pending_clock_set = nil
        transition.sweep_clock = false
        set_clock_native(hms_to_day_sec(req.h, req.m, 0), req.immediate)
    end

    if pending_clock_nudge_min ~= 0 then
        local delta_min = pending_clock_nudge_min
        pending_clock_nudge_min = 0
        transition.sweep_clock = false
        local ok_c, ch, cm, cs = World.get_clock()
        local base_sec = if ok_c then hms_to_day_sec(ch, cm, cs) else virtual_day_sec
        local next_sec = wrap_day_sec(base_sec + delta_min * 60.0)
        set_clock_native(next_sec, true)
        show_toast("Sun: " .. World.format_clock(live_hour, live_minute, nil, use_12h_clock), 1200)
    end

    if pending_wet_sync then
        pending_wet_sync = false
        if wet_streets_boost then
            apply_puddle_native(wet_streets_level)
        elseif director_look_active then
            local p = LOOK_PRESETS[preset_index]
            apply_puddle_native(if p ~= nil then p.puddles else -1.0)
        else
            apply_puddle_native(-1.0)
        end
    end

    if pending_puddle_manual ~= nil then
        local lvl = pending_puddle_manual
        pending_puddle_manual = nil
        apply_puddle_native(lvl)
    end

    if pending_dry_now then
        pending_dry_now = false
        wet_streets_boost = false
        vise.storage.set("wet_streets_boost", false)
        apply_puddle_native(0.0)
        ViseHelpers.remove_wetness()
        sync_menu_state()
        show_toast("Streets Dried", 1500)
    end

    if pending_beaufort_manual ~= nil then
        local b = pending_beaufort_manual
        pending_beaufort_manual = nil
        active_beaufort = b
        World.set_ocean_beaufort(b, b >= 0)
    end

    if pending_wind_manual ~= nil then
        local w = pending_wind_manual
        pending_wind_manual = nil
        apply_wind_native(w)
    end

    if pending_blackout_sync then
        pending_blackout_sync = false
        apply_blackout_native(blackout_mode)
    end

    if pending_lightning then
        pending_lightning = false
        World.trigger_lightning()
    end

    if pending_slowmo_scale ~= nil then
        local s = pending_slowmo_scale
        pending_slowmo_scale = nil
        local _, applied = World.set_time_scale(s)
        active_time_scale = applied
    end

    if pending_freeze_sync or pending_pacing_sync then
        pending_freeze_sync = false
        pending_pacing_sync = false
        if not smart_pacing and pacing_paused_by_us and not freeze_clock and not (photo_active and photo_did_auto_freeze) then
            World.pause_clock(false)
            pacing_paused_by_us = false
            pacing_initialized = false
        else
            sync_clock_pause_native()
        end
    end

    -- 7) Advance smooth lighting transition (weather / puddles / ocean / sun sweep)
    tick_preset_transition_native(real_dt)

    -- 8) Periodic lightning flashes during stormy look
    if director_look_active and active_lightning_interval > 0.0 and not (photo_active and photo_did_auto_freeze) then
        lightning_accum_s += real_dt
        if lightning_accum_s >= active_lightning_interval then
            lightning_accum_s = 0.0
            World.trigger_lightning()
        end
    end

    -- 9) Step 6-DoF Photo Mode Camera
    if photo_active then
        step_photo_camera_native(real_dt)
    end

    -- 10) Smart Golden-Hour Daylight Pacing + Live Clock Telemetry
    if smart_pacing and world_ready and not freeze_clock and not (photo_active and photo_did_auto_freeze) and not (transition.active and transition.sweep_clock) then
        if not pacing_initialized then
            local ok_c, ch, cm, cs = World.get_clock()
            if ok_c then
                virtual_day_sec = hms_to_day_sec(ch, cm, cs)
                last_written_day_sec = math.floor(virtual_day_sec)
                live_hour, live_minute, live_second = ch, cm, cs
                has_live_clock = true
                pacing_initialized = true
                sync_clock_pause_native()
            end
        else
            -- Check once per second whether a mission or sleep jumped the game clock externally
            clock_poll_accum_s += real_dt
            if clock_poll_accum_s >= 1.0 then
                clock_poll_accum_s = 0.0
                local ok_c, ch, cm, cs = World.get_clock()
                if ok_c then
                    local engine_sec = hms_to_day_sec(ch, cm, cs)
                    if math.abs(shortest_day_delta(virtual_day_sec, engine_sec)) > 120.0 then
                        virtual_day_sec = engine_sec
                        last_written_day_sec = math.floor(virtual_day_sec)
                    end
                end
            end

            -- Advance virtual clock smoothly, writing SET_CLOCK_TIME at most once
            -- every 2.0 real seconds so hardware RTGI & sun shadows never flicker!
            local game_secs_per_real_sec = 60000.0 / math.max(500.0, base_ms_per_game_min)
            local mult, phase = smart_pacing_multiplier(virtual_day_sec)
            live_pacing_mult = mult
            live_phase_label = phase

            virtual_day_sec = wrap_day_sec(virtual_day_sec + real_dt * active_time_scale * game_secs_per_real_sec * mult)
            pacing_write_accum_s += real_dt
            local cur_int_sec = math.floor(virtual_day_sec)
            if pacing_write_accum_s >= 2.0 and cur_int_sec ~= last_written_day_sec then
                pacing_write_accum_s = 0.0
                set_clock_native(virtual_day_sec, false)
            end
        end
    else
        -- Poll live in-game clock at 0.5 Hz when Smart Pacing is idle
        clock_poll_accum_s += real_dt
        if clock_poll_accum_s >= 2.0 then
            clock_poll_accum_s = 0.0
            local ok_c, ch, cm, cs = World.get_clock()
            if ok_c then
                live_hour, live_minute, live_second = ch, cm, cs
                has_live_clock = true
                local sec = hms_to_day_sec(ch, cm, cs)
                local mult, phase = smart_pacing_multiplier(sec)
                live_pacing_mult = mult
                live_phase_label = phase
            end
        end
    end
end)

-- ---------------------------------------------------------------------------
-- 11. Overlay Studio Panel (`vise.ui.on_menu` - ZERO native calls)
-- ---------------------------------------------------------------------------
vise.ui.on_menu(function()
    local ar, ag, ab = active_accent[1], active_accent[2], active_accent[3]
    vise.ui.push_color("title_bg", 0.12, 0.08, 0.20, 0.96)
    vise.ui.push_color("border", ar, ag, ab, 0.90)
    vise.ui.push_color("button", 0.18, 0.13, 0.28, 0.92)
    vise.ui.push_color("button_hover", ar, ag, ab, 0.92)

    vise.ui.window("Golden Hour & Neon Vice Director", function()
        local clk_str = if has_live_clock
            then World.format_clock(live_hour, live_minute, nil, use_12h_clock)
            else "OFFLINE"
        local pacing_str = if freeze_clock
            then "FROZEN"
            elseif smart_pacing then string.format("SMART %.2fx (%s)", live_pacing_mult, live_phase_label)
            else "STOCK"

        vise.ui.text(string.format("Look: %s  |  Clock: %s  |  %s", active_look_name, clk_str, pacing_str))
        vise.ui.text(string.format(
            "Photo Cam: %s  |  FOV %.0f  |  Scale %s  |  HUD: %s",
            if photo_active then "ACTIVE" else "OFF",
            cam_fov,
            World.format_time_scale(active_time_scale),
            if hide_game_hud then "HIDDEN" else "VISIBLE"
        ))
        vise.ui.separator()

        -- Look Presets Grid (2 rows of 4)
        vise.ui.text("Lighting & Atmosphere Looks (Ctrl+Shift+L cycles):")
        if vise.ui.button("Golden Hour") then queue_look_preset(1) end
        vise.ui.same_line()
        if vise.ui.button("Neon Wet Night") then queue_look_preset(2) end
        vise.ui.same_line()
        if vise.ui.button("Pink Dusk") then queue_look_preset(3) end
        vise.ui.same_line()
        if vise.ui.button("Keys Sunrise") then queue_look_preset(4) end

        if vise.ui.button("After-Rain") then queue_look_preset(5) end
        vise.ui.same_line()
        if vise.ui.button("Bayou Mist") then queue_look_preset(6) end
        vise.ui.same_line()
        if vise.ui.button("Night Storm") then queue_look_preset(7) end
        vise.ui.same_line()
        if vise.ui.button("Ocean Morning") then queue_look_preset(8) end

        if vise.ui.button("Natural Live Sky") then
            pending_natural_weather = true
            show_toast("Natural Live Weather & Sky", 1800)
        end
        vise.ui.same_line()
        if vise.ui.button("Dry Streets Now") then
            pending_dry_now = true
        end
        vise.ui.same_line()
        if vise.ui.button("Lightning") then
            pending_lightning = true
            show_toast("Lightning Flash!", 1200)
        end

        vise.ui.separator()
        -- Sun & Atmosphere Fine Controls
        local next_hour, h_changed = vise.ui.slider_int("Sun Hour", live_hour, 0, 23)
        if h_changed then
            live_hour = next_hour
            pending_clock_set = { h = next_hour, m = live_minute, immediate = true }
        end

        local next_min, m_changed = vise.ui.slider_int("Sun Minute", live_minute, 0, 59)
        if m_changed then
            live_minute = next_min
            pending_clock_set = { h = live_hour, m = next_min, immediate = true }
        end

        local next_wet_on, wet_on_changed = vise.ui.checkbox("Neon Wet Streets Reflections (Ctrl+Shift+R)", wet_streets_boost)
        if wet_on_changed then
            set_wet_streets(next_wet_on)
        end

        local next_wet_lvl, wet_lvl_changed = vise.ui.slider_float("Wet Street Intensity", wet_streets_level, 0.0, 1.0)
        if wet_lvl_changed then
            wet_streets_level = clamp(next_wet_lvl, 0.0, 1.0)
            vise.storage.set("wet_streets_level", wet_streets_level)
            if wet_streets_boost then
                pending_puddle_manual = wet_streets_level
            end
        end

        local next_bf, bf_changed = vise.ui.slider_int("Ocean Waves (-1 Auto .. 12 Hurricane)", active_beaufort, -1, 12)
        if bf_changed then
            active_beaufort = next_bf
            pending_beaufort_manual = next_bf
        end

        local next_wind, wind_changed = vise.ui.slider_float("Wind / Palm Sway (-1 Auto .. 30 m/s)", active_wind_speed, -1.0, 30.0)
        if wind_changed then
            active_wind_speed = clamp(next_wind, -1.0, 30.0)
            pending_wind_manual = if active_wind_speed < 0.0 then -1.0 else active_wind_speed
        end

        local next_pace, pace_changed = vise.ui.checkbox("Smart Golden-Hour Daylight Pacing (Ctrl+Shift+K)", smart_pacing)
        if pace_changed then
            set_smart_pacing(next_pace)
        end

        local next_freeze, freeze_changed = vise.ui.checkbox("Freeze Sun & Clock (Ctrl+Shift+C)", freeze_clock)
        if freeze_changed then
            set_freeze_clock(next_freeze)
        end

        local next_smooth, smooth_changed = vise.ui.checkbox("Smooth Look Transitions", smooth_transitions)
        if smooth_changed then
            set_smooth_transitions(next_smooth)
        end
        vise.ui.same_line()
        local next_sweep, sweep_changed = vise.ui.checkbox("Cinematic Sun Sweep", sweep_sun_on_preset)
        if sweep_changed then
            sweep_sun_on_preset = next_sweep
            vise.storage.set("sweep_sun_on_preset", sweep_sun_on_preset)
        end

        local next_dur, dur_changed = vise.ui.slider_float("Transition Duration (sec)", transition_duration_s, 0.5, 10.0)
        if dur_changed then
            transition_duration_s = clamp(next_dur, 0.5, 10.0)
            vise.storage.set("transition_duration_s", transition_duration_s)
        end

        local next_blk, blk_changed = vise.ui.checkbox("City Blackout (Starry Sky)", blackout_mode)
        if blk_changed then
            set_blackout(next_blk)
        end

        vise.ui.separator()
        -- Photo Mode Studio Controls
        vise.ui.text("Photo Mode Studio (Ctrl+Shift+P Camera | Ctrl+Shift+H Clean Capture):")
        if vise.ui.button(if photo_active then "Exit Photo Mode (Ctrl+Shift+P)" else "Enter Photo Mode (Ctrl+Shift+P)") then
            pending_photo_toggle = true
        end
        vise.ui.same_line()
        if vise.ui.button("Guides: " .. GUIDE_MODES[guide_mode]) then
            cycle_guide_mode()
        end
        vise.ui.same_line()
        if vise.ui.button("Reset Lens (R)") then
            pending_photo_reset_lens = true
        end

        -- Pro Lens Buttons
        for i, lens in ipairs(LENS_PRESETS) do
            if i > 1 then
                vise.ui.same_line()
            end
            if vise.ui.button(lens.label) then
                cam_fov = lens.fov
                show_toast(string.format("Lens: %s (FOV %.0f)", lens.label, lens.fov), 1200)
            end
        end

        local next_fov, fov_changed = vise.ui.slider_float("Camera FOV", cam_fov, 14.0, 115.0)
        if fov_changed then
            cam_fov = clamp(next_fov, 14.0, 115.0)
        end

        local next_roll, roll_changed = vise.ui.slider_float("Camera Roll (deg)", cam_roll, -85.0, 85.0)
        if roll_changed then
            cam_roll = clamp(next_roll, -85.0, 85.0)
        end

        local next_spd, spd_changed = vise.ui.slider_float("Camera Speed (m/s)", cam_base_speed, 2.0, 100.0)
        if spd_changed then
            cam_base_speed = clamp(next_spd, 2.0, 100.0)
            vise.storage.set("cam_base_speed", cam_base_speed)
        end

        local next_scale, scale_changed = vise.ui.slider_float("Time Scale (Ctrl+Shift+9)", active_time_scale, 0.05, 1.0)
        if scale_changed then
            queue_slowmo_scale(next_scale)
        end

        local next_af, af_changed = vise.ui.checkbox("Auto-Freeze Action in Photo Mode", photo_auto_freeze)
        if af_changed then
            photo_auto_freeze = next_af
            vise.storage.set("photo_auto_freeze", photo_auto_freeze)
            pending_photo_freeze_sync = true
        end
        vise.ui.same_line()
        local next_hp, hp_changed = vise.ui.checkbox("Hide Player Ped", photo_hide_player)
        if hp_changed then
            photo_hide_player = next_hp
            vise.storage.set("photo_hide_player", photo_hide_player)
            pending_photo_hide_player_sync = true
        end

        local next_hud, hud_changed = vise.ui.checkbox("Clean Hide HUD (Ctrl+Shift+H)", hide_game_hud)
        if hud_changed then
            set_hide_hud(next_hud)
        end
        vise.ui.same_line()
        local next_pill, pill_changed = vise.ui.checkbox("Show Status Pill", show_hud_pill)
        if pill_changed then
            set_show_hud_pill(next_pill)
        end

        local next_bars, bars_changed = vise.ui.checkbox("Keep 2.39:1 Bars During Clean Hide HUD", photo_keep_bars_clean)
        if bars_changed then
            photo_keep_bars_clean = next_bars
            vise.storage.set("photo_keep_bars_clean", photo_keep_bars_clean)
        end
        vise.ui.same_line()
        local next_12h, h12_changed = vise.ui.checkbox("12-Hour Clock", use_12h_clock)
        if h12_changed then
            use_12h_clock = next_12h
            vise.storage.set("use_12h_clock", use_12h_clock)
        end

        vise.ui.separator()
        if vise.ui.button("Restore Natural World & Camera (Ctrl+Shift+0)") then
            pending_restore_reason = "studio_reset"
        end
    end, {
        x = 404,
        y = 40,
        w = 472,
        auto_resize = true,
        bg = { 0.05, 0.04, 0.09, 0.93 },
    })

    vise.ui.pop_color(4)
end)

-- ---------------------------------------------------------------------------
-- 12. HUD Overlay: Composition Guides, Cinema Bars & Sleek Pill (ZERO natives)
-- ---------------------------------------------------------------------------
local function draw_composition_overlays(vw: number, vh: number)
    local show_bars = (guide_mode == 4 or guide_mode == 5)
    local show_thirds = (guide_mode == 2 or guide_mode == 5)
    local show_phi = (guide_mode == 3)

    -- 2.39:1 Anamorphic Cinema Bars (optionally kept during Clean Capture if requested)
    if show_bars and (not hide_game_hud or photo_keep_bars_clean) then
        local active_h = vw / 2.39
        if active_h < vh then
            local bar_h = math.floor((vh - active_h) * 0.5)
            if bar_h > 0 then
                vise.ui.draw_rect(0, 0, vw, bar_h, 0.0, 0.0, 0.0, 1.0, 0.0)
                vise.ui.draw_rect(0, vh - bar_h, vw, bar_h, 0.0, 0.0, 0.0, 1.0, 0.0)
            end
        end
    end

    -- Grid lines never appear during Clean Hide HUD so screenshots stay spotless!
    if hide_game_hud then
        return
    end

    if show_thirds then
        local x1, x2 = vw / 3.0, (vw * 2.0) / 3.0
        local y1, y2 = vh / 3.0, (vh * 2.0) / 3.0
        vise.ui.draw_line(x1, 0, x1, vh, 1.0, 1.0, 1.0, 0.28, 1.0)
        vise.ui.draw_line(x2, 0, x2, vh, 1.0, 1.0, 1.0, 0.28, 1.0)
        vise.ui.draw_line(0, y1, vw, y1, 1.0, 1.0, 1.0, 0.28, 1.0)
        vise.ui.draw_line(0, y2, vw, y2, 1.0, 1.0, 1.0, 0.28, 1.0)
        -- Subtle center crosshair
        local cx, cy = vw * 0.5, vh * 0.5
        vise.ui.draw_line(cx - 10, cy, cx + 10, cy, 1.0, 1.0, 1.0, 0.35, 1.0)
        vise.ui.draw_line(cx, cy - 10, cx, cy + 10, 1.0, 1.0, 1.0, 0.35, 1.0)
    elseif show_phi then
        local x1, x2 = vw * 0.381966, vw * 0.618034
        local y1, y2 = vh * 0.381966, vh * 0.618034
        vise.ui.draw_line(x1, 0, x1, vh, 0.99, 0.78, 0.42, 0.32, 1.0)
        vise.ui.draw_line(x2, 0, x2, vh, 0.99, 0.78, 0.42, 0.32, 1.0)
        vise.ui.draw_line(0, y1, vw, y1, 0.99, 0.78, 0.42, 0.32, 1.0)
        vise.ui.draw_line(0, y2, vw, y2, 0.99, 0.78, 0.42, 0.32, 1.0)
    end
end

vise.ui.on_hud(function()
    local vw, vh = vise.ui.viewport_size()
    if vw <= 0 or vh <= 0 then
        vw, vh = 1920, 1080
    end

    -- Draw composition guides / cinema bars whenever Photo Mode is active (or cinema bars are explicitly picked)
    if photo_active or guide_mode == 4 or guide_mode == 5 then
        draw_composition_overlays(vw, vh)
    end

    -- Spotless capture mode: never draw pills or toasts when Clean Hide HUD is ON
    if hide_game_hud then
        return
    end

    -- Show pill if user enabled it, OR while Photo Mode is active, OR while a short toast is visible
    if not show_hud_pill and not photo_active and toast_text == nil then
        return
    end

    local ar, ag, ab = active_accent[1], active_accent[2], active_accent[3]
    local x, y = 24, 24
    local w = if photo_active then 386 else 348
    local h = if photo_active then 90 else 68

    local drew_grad = vise.ui.draw_rect_gradient(
        x,
        y,
        w,
        h,
        0.07,
        0.05,
        0.12,
        0.88,
        0.04,
        0.04,
        0.08,
        0.78,
        0
    )
    if not drew_grad then
        vise.ui.draw_rect(x, y, w, h, 0.06, 0.05, 0.10, 0.85, 8.0)
    end
    vise.ui.draw_rect(x, y, 4, h, ar, ag, ab, 0.98, 2.0)
    vise.ui.draw_rect_outline(x, y, w, h, ar, ag, ab, 0.32, 8.0, 1.0)

    local clk = if has_live_clock
        then World.format_clock(live_hour, live_minute, nil, use_12h_clock)
        else "OFFLINE"
    local mode_tag = if photo_active
        then "PHOTO STUDIO"
        elseif smart_pacing and not freeze_clock then string.format("LIGHTING %.2fx", live_pacing_mult)
        elseif freeze_clock then "LIGHTING FROZEN"
        else "LIGHTING DIRECTOR"

    local wet_tag = if wet_streets_boost then " | WET" else ""
    vise.ui.draw_text(
        x + 14,
        y + 8,
        string.format("%s  |  %s  |  %s%s", mode_tag, active_look_name, clk, wet_tag),
        ar,
        ag,
        ab,
        1.0
    )

    if photo_active then
        local line2 = if toast_text ~= nil
            then toast_text
            else string.format(
                "FOV %.0f  |  Roll %.0f  |  Speed %.0f m/s  |  Guides: %s",
                cam_fov,
                cam_roll,
                cam_base_speed,
                GUIDE_MODES[guide_mode]
            )
        vise.ui.draw_text(x + 14, y + 30, line2, 0.96, 0.97, 1.0, 1.0)
        vise.ui.draw_text(
            x + 14,
            y + 50,
            "WASD/Stick Fly | Arrows Look | Q/E Roll | Z/C Zoom | [ / ] Sun",
            0.74,
            0.80,
            0.90,
            0.95
        )
        vise.ui.draw_text(
            x + 14,
            y + 68,
            "Tab Fine | Shift Boost | Ctrl+Shift+H Clean | Ctrl+Shift+P Exit",
            0.66,
            0.74,
            0.86,
            0.90
        )
    else
        local line2 = if toast_text ~= nil
            then toast_text
            else string.format(
                "%s  |  Scale %s  |  Ctrl+Shift+L Look | R Wet | P Photo",
                live_phase_label,
                World.format_time_scale(active_time_scale)
            )
        vise.ui.draw_text(x + 14, y + 30, line2, 0.94, 0.95, 0.98, 1.0)
        vise.ui.draw_text(
            x + 14,
            y + 48,
            "Ctrl+Shift+K Pacing  |  H Clean HUD  |  0 Restore",
            0.70,
            0.76,
            0.86,
            0.90
        )
    end
end)
