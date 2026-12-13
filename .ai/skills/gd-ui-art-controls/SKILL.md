---
name: gd-ui-art-controls
description: Art* UI controls (ArtButton, ArtCheckButton, ArtOptionButton, ArtSlider, ArtPanel) that give buttons, toggles, dropdowns, sliders and panels TextureButton-style per-state texture slots, plus the native TextureProgressBar for bars. Read whenever menus, HUDs or dialogs get Game UI art.
---

# Art UI Controls (`features/scripts/ui/`)

## What they are
Standard Godot controls with **TextureButton-style art slots per state**. They keep everything the base control does (text, focus, keyboard/gamepad navigation, signals), so menu scripts do not change. An empty slot falls back to the project theme (`scenes/ui_core/UiTheme.tres`, skill `gd-core-ui-theme`), so they work before the art pass. Art previews in the editor (`@tool`).

| Script | Extends | Slots |
|---|---|---|
| `ArtButton.gd` | `Button` | `texture_normal`, `texture_hover`, `texture_pressed`, `texture_focused`, `texture_disabled`, `patch_margin` |
| `ArtCheckButton.gd` | `CheckButton` | Switch: `texture_on`, `texture_off`, `texture_on_disabled`, `texture_off_disabled`. Background: the five button states (`texture_pressed` also shows while ON), `patch_margin` |
| `ArtOptionButton.gd` | `OptionButton` | The five button states (`texture_pressed` also shows while the list is open), `texture_arrow`, `patch_margin`; list: `texture_list_panel`, `texture_list_hover` |
| `ArtSlider.gd` | `HSlider` | `texture_track`, `texture_fill` (left of the grabber), `texture_fill_hover`, `texture_grabber`, `texture_grabber_hover`, `texture_grabber_disabled`, `texture_tick`, `patch_margin`. The bar is drawn as tall as the track texture |
| `ArtPanel.gd` | `PanelContainer` | `texture_frame`, `patch_margin`, `padding` (content inset while the frame is set; default 16) |
| `TextureProgressBar` (native) | `Range` | `texture_under`, `texture_progress`, `texture_over`; turn on `nine_patch_stretch` for bars that resize |

- **Fallbacks between states:** hover → normal, pressed → hover → normal, disabled → normal (grabber/fill: hover and disabled → base). Filling only `texture_normal` already skins a control.
- **`texture_focused`** is drawn **on top** of the current state (glow, outline, cursor frame) for keyboard/gamepad focus.
- **`patch_margin`**: corner size in texture pixels that never stretches (9-slice, like `NinePatchRect`). 0 stretches the whole texture.
- Slots become theme overrides on the node (`theme_override_styles/*`, `theme_override_icons/*`), saved in the scene. Clearing a slot removes its override.
- Shared code lives in `UiArt.gd` (static helpers: `make_style`, `set_style`, `set_icon`, `apply_button_states`), usable for any other Control or Window.
- Motion and UI sounds are not in these controls: add a `UiFeel` node to the menu (skill `gd-ui-feel`).

## Where they are used
Every control in `scenes/ui_core/` uses them, with empty slots: `MainMenu`, `PauseOverlay`, `GameOverOverlay` (buttons + `MenuPanel` frame), `SettingsPanel` (sliders, toggles, dropdowns, Close button, frame), `SaveSlotPanel` / `SaveSlotEntry` (buttons, frame). `LoadingScreen` has an `ArtProgressBar` (`TextureProgressBar`) that replaces the plain bar once its `texture_progress` is set (skill `gd-core-scene-loader`).

## Theme or Art control?
- **Theme** (`UiTheme.tres`): the shared look of every control of a type: fonts, default button and panel art. Fill it once.
- **Art control slots**: per-node art that differs from the theme (a big Play button, a special frame, a themed slider for one menu).

## Setup in a new UI scene
1. Add a `Button` / `CheckButton` / `OptionButton` / `HSlider` / `PanelContainer` and attach the matching `Art*.gd` script (or swap the script on an existing node: no code changes, same type).
2. Leave the slots empty in generated scenes; list them in `ACTIVE_FEATURES.md` for the art pass.
3. Bars (health, loading, XP): use `TextureProgressBar` with empty textures **next to** a fallback `ProgressBar` and show it only when `texture_progress` is set (see `LoadingScreen.gd`).

## Signals
None of their own: they emit the base control's signals (`pressed`, `toggled`, `item_selected`, `value_changed`...).

## Blueprint
`tests/ui_art/UiArtTest.tscn` (template only): the same controls twice. Left: empty slots (theme fallback). Right: every slot filled with test art, so each state shows (hover, click, Tab + arrows for focus, a disabled button, open dropdowns, an animated `TextureProgressBar`). Its `UiFeel` adds hover/press scale and sounds.
