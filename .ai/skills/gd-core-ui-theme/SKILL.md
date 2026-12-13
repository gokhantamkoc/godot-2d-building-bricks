---
name: gd-core-ui-theme
description: Reference for the shared UI Theme (scenes/ui_core/UiTheme.tres) that styles every menu, overlay, settings panel, HUD and loading screen. Read whenever a game's UI gets 2D art (button, panel and slider textures, fonts, icons) or a new UI scene is added. Per-node art: gd-ui-art-controls; motion and UI sounds: gd-ui-feel.
---

# Shared UI Theme (Pre-installed — Do Not Recreate)

## Rule
The shared UI look lives in **one** resource: `scenes/ui_core/UiTheme.tres`. It is the project theme (`project.godot` → `gui/theme/custom`), so every `Control` in the game uses it with no per-scene setup. Fill it once and the main menu, pause, game over, settings, HUD and loading screen all change together.
- The theme is the **shared** look. Art that differs per node (a big Play button, one special frame) goes into the node's Art* control slots (skill `gd-ui-art-controls`), never into hand-made `theme_override_*` properties.
- Scripts never depend on the theme: an empty slot falls back to Godot's default look.
- The texture slots stay **empty** in the template (art pass). Only the neutral defaults below are set.

## Type variations (already used by `ui_core` scenes)
| Variation | Base type | Used by | Default in the template |
|---|---|---|---|
| `MenuPanel` | `PanelContainer` | The frame around the button column of `MainMenu`, `PauseOverlay`, `GameOverOverlay`, `SettingsPanel`, `SaveSlotPanel` | Flat dark panel, 16 px padding |
| `TitleLabel` | `Label` | Menu titles ("Game Title", pause title, "Game Over") | Same as `Label` |
| `CountdownLabel` | `Label` | The big step text of `CountdownOverlay` | 96 px, black outline 12 |
| `OverlayBackdrop` | `Panel` | Full-screen dimmer behind `PauseOverlay` / `GameOverOverlay` | Flat grey, 50 % alpha |

New UI scenes reuse them by setting `theme_type_variation` on the node (e.g. a shop window = `PanelContainer` + `MenuPanel`). Add a new variation only for a genuinely different look.

## Skinning with 2D assets (open `UiTheme.tres` in the Theme editor)
- **Frames and buttons:** replace a `StyleBoxFlat` with a `StyleBoxTexture`, assign the texture and set `texture_margin_*` (9-slice: corners stay sharp at any size) and `content_margin_*` (padding).
- **States:** give `Button` (and `OptionButton`, `CheckButton`) its own style per state so it reacts to the player: `normal`, `hover`, `pressed`, `focus` (keyboard/gamepad), `disabled`.
- **Fonts:** the theme's `default_font` / `default_font_size` set the whole game; `TitleLabel` can get its own font and size.

| Type | Slots worth filling for game feel |
|---|---|
| *(theme root)* | `default_font`, `default_font_size` |
| `Button` | styles `normal` `hover` `pressed` `focus` `disabled`; colors `font_color` `font_hover_color` `font_pressed_color`; `font`, `font_size` |
| `Label` / `TitleLabel` | `font`, `font_size`, `font_color`, `font_outline_color` + `outline_size`, `font_shadow_color` |
| `MenuPanel` | style `panel` (9-slice window frame) |
| `OverlayBackdrop` | style `panel` (dim colour, or a vignette texture) |
| `HSlider` (volume) | style `slider` (track), `grabber_area` / `grabber_area_highlight` (filled part); icons `grabber`, `grabber_highlight` |
| `CheckButton` (fullscreen, VSync) | icons `checked`, `unchecked` (+ `_disabled`); button styles |
| `OptionButton` (FPS, quality, MSAA) | button styles; icon `arrow` |
| `PopupMenu` (open dropdown list) | styles `panel`, `hover`; `font_color`, `font_hover_color` |
| `ProgressBar` (loading screen) | styles `background`, `fill` |

The editor reads `gui/theme/custom` at startup: restart it once after pointing the setting at another theme file.

## Per-game checklist (`ACTIVE_FEATURES.md`)
List the empty slots above that the game's UI uses as `- [ ]` items (at least: font, `Button` states, `MenuPanel` frame, `HSlider` grabber and track).
