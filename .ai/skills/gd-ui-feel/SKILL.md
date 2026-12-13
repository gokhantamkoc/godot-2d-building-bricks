---
name: gd-ui-feel
description: UiFeel node + UiFeelProfile resource that add game feel to menus (hover/focus scale, press punch, hover/press/toggle/slide sounds) for every button and slider in a menu. Read whenever menus or HUD buttons should react with motion or UI sounds.
---

# UI Feel (`features/scripts/ui/UiFeel.gd`, `UiFeelProfile.gd`)

## What it does
One `UiFeel` node per menu enhances **every** `BaseButton` (Button, TextureButton, Art* controls, CheckButton, OptionButton) and `Slider` under its `target` (default: its parent):
- **Motion:** tweens `scale` to `hover_scale` while hovered or focused and to `press_scale` while held or dragged (pivot kept at the centre; containers are not re-laid out). Disabled controls do not react. Tweens ignore `Engine.time_scale`, so a `JuiceManager` hitstop never freezes menus.
- **Sounds** through `AudioManager.play_sfx` on the SFX bus: `hover_sound` (mouse enter, or keyboard/gamepad navigation; menus grabbing focus when they open stay quiet), `press_sound`, `toggle_sound` (check buttons; empty = press sound), `slide_sound` (slider changes, throttled).
- UI sounds always play **once**: a file imported with loop on gets a non-looping copy plus a warning (turn loop off in its Import settings). Each kind (hover, press, toggle, slide) keeps one voice, and a new one cuts the previous, so fast hovering never piles sounds up.
- A sub-tree that has its own `UiFeel` (e.g. the `SettingsPanel` inside `MainMenu`) is left to that one, so nothing plays twice.
- Controls are collected once, when the menu is ready.

## UiFeelProfile (Resource)
All settings live in a profile so menus share them. `scenes/ui_core/UiFeelProfile.tres` is used by every `ui_core` menu (`MainMenu`, `PauseOverlay`, `GameOverOverlay`, `SettingsPanel`, `SaveSlotPanel`): fill it once and they all change. **Everything is off by default** (scales 1.0, no sounds).

| Field | Default | Purpose |
|---|---|---|
| `hover_scale` | 1.0 | Scale while hovered/focused. Try 1.04–1.08. |
| `press_scale` | 1.0 | Scale while held/dragged. Try 0.92–0.96. |
| `tween_time` | 0.08 s | Time to reach the target scale. |
| `tween_transition` / `tween_ease` | BACK / OUT | Overshoot gives a springy pop; LINEAR for a calm UI. |
| `hover_sound`, `press_sound`, `toggle_sound`, `slide_sound` | empty | Audio slots (art/audio pass). |
| `slide_sound_interval` | 0.06 s | Minimum time between slider sounds. |
| `volume_db` | 0.0 | Volume of all UI sounds. |

## Suggested profiles per genre
| Genre | hover / press scale | Transition | Sounds |
|---|---|---|---|
| Arcade / casual | 1.08 / 0.92 | BACK | Bright clicks, soft hover blip |
| RPG / fantasy | 1.04 / 0.96 | SINE | Paper / wood / metal taps |
| Horror / minimal | 1.0 / 0.98 | LINEAR | Muted, low clicks, no hover sound |

## Setup
1. Add a `Node` with `UiFeel.gd` to the menu's root (or set `target`).
2. Assign `profile`: the shared `res://scenes/ui_core/UiFeelProfile.tres`, or a new `UiFeelProfile` for a menu that should feel different.
3. Leave the sound slots empty in generated games; list them in `ACTIVE_FEATURES.md` (Audio Checklist).

## Signals
None. It listens to the controls' own signals (`mouse_entered`, `focus_entered`, `button_down`, `pressed`, `toggled`, `drag_started`, `value_changed`...).

## Blueprint
`tests/ui_art/UiArtTest.tscn` (template only): its `UiFeel` uses a test profile (hover 1.06, press 0.92, sample hover/click/slide sounds) on both columns.
