---
name: gd-world-parallax
description: Layered 2D depth (ParallaxBackdrop + BackdropLayer) from far sky to foreground leaves, with endless repeat, drifting clouds, depth-aware zoom, haze, blur, a foreground that fades over the player, and crossfades between backdrops. Invoke for side-scrollers, platformers, runners, and any game with a scrolling background.
---

# Parallax Backdrop Brick

## Setup Instructions
1. In `Main`, add a `Node2D` with `ParallaxBackdrop` (`res://features/scripts/world/ParallaxBackdrop.gd`). Place it where the **camera's centre** is at level start: with the camera there, the game shows the layers exactly as the editor does. Leave its scale and rotation alone, and keep it out of any `CanvasLayer`.
2. Per depth, add a `Node2D` child with `BackdropLayer` (`res://features/scripts/world/BackdropLayer.gd`) and set `depth`. Draw order follows from it; do not set `z_index`.
3. Inside each layer add the art as normal nodes: `Sprite2D` (texture left empty for the developer), `AnimatedSprite2D`, `GenericParticles2D`. Order art inside a layer by its place in the tree, not by `z_index`.
4. For endless layers set `repeat_size` to the size of the art, e.g. `(1920, 0)`. Keep the art within one repeat of the layer's origin. The number of copies is worked out from the view.
5. If the camera's normal zoom is not 1 (pixel art), set `design_zoom` to that zoom.

No wiring is needed: any `Camera2D` is followed, including its zoom, limits and `JuiceManager` shake.

### Typical layers
| Layer | `depth` | Notes |
|---|---|---|
| Sky, stars | `1.0` | Never moves or zooms |
| Clouds | `0.9` | `drift = (-18, 0)` + `repeat_size` |
| Mountains | `0.75` | |
| Hills | `0.5` | |
| Near trees | `0.25` | |
| Grass, leaves in front | `-0.2` to `-0.4` | Set the backdrop's `covered_alpha` |

A layer scrolls at `1 - depth` times the speed of the game: `0.75` = a quarter, `-0.3` = 1.3 times.

### Genre presets
- **Painted platformer (Ori-like):** `haze_color` alpha `0.5`, `blur` `6`, `covered_alpha` `0.3`
- **Pixel art:** `design_zoom` = the camera zoom, `blur` `0`
- **Endless runner:** `repeat_size` on every layer; sky or clouds with `drift`
- **Tall levels with short art:** `vertical_scroll` `0` to `0.3`

## Exports: ParallaxBackdrop
| Group | Variable | Default | Purpose |
|---|---|---|---|
| | `design_zoom` | `1.0` | Camera zoom the art was made for; layers have their authored size at this zoom. |
| | `zoom_depth` | `1.0` | `1` = far layers change size less than the game, `0` = all zoom alike. |
| | `vertical_scroll` | `1.0` | Vertical scrolling compared to horizontal, `0` = none. |
| Depth Look | `haze_color` | alpha `0` | Colour far layers fade towards. Alpha = strength at depth 1, `0` = off. |
| Depth Look | `blur` | `0` px | Blur radius at depth 1 and -1, less for closer layers. `0` = off. |
| Foreground Fade | `covered_alpha` | `1.0` | How visible a layer in front stays while it covers the player. `1` = off. |
| Foreground Fade | `covered_radius` | `24` px | Area around the player's position that has to stay visible. |

## Exports: BackdropLayer
| Variable | Default | Purpose |
|---|---|---|
| `depth` | `0.5` | `1` = infinitely far, `0` = level with the game, below `0` = in front. |
| `repeat_size` | `(0, 0)` | Distance after which the art repeats, `0` = once on that axis. |
| `drift` | `(0, 0)` px/s | Own movement. Combine with `repeat_size`, or the art leaves for good. |

## Changing the backdrop within a level
Add a second `ParallaxBackdrop`, hide it in the inspector, and swap. With `CameraFollow` rooms:
```gdscript
camera.room_changed.connect(func(room: CameraRoom) -> void:
	var is_cave := room == $CaveRoom
	(cave if is_cave else forest).fade_in(1.2)
	(forest if is_cave else cave).fade_out(1.2))
```
- `fade_in(time := 1.0)`, `fade_out(time := 1.0)`: a faded-out backdrop is hidden and costs nothing. Calling one during the other turns the fade around.
- Read: `opacity`.
- `haze_color`, `blur` and the other exports can be changed or tweened at runtime (day and night, weather).

## Behaviour
- The player is the first node in group `player`. Only `Sprite2D` pixels count as covering; transparent parts do not. The whole layer fades, so use separate layers for things that should fade separately.
- Haze, blur and fades draw a layer as one picture through a shader. That costs a screen copy per layer (and 24 texture reads per pixel for blur), only while in use. On mobile, prefer art that is painted soft over `blur`.
- **Compatibility renderer:** it keeps only 4 levels of transparency in that picture, so half-transparent art (mist, soft clouds) comes out wrong while haze, blur or a fade is active. Turning on `rendering/viewport/transparent_background` or `rendering/viewport/hdr_2d` fixes it. Forward+ and Mobile are not affected.
- Stops with the game during pause; `drift` also stops during hitstop.
- Not built on `Parallax2D`, because that node zooms every layer as much as the game.

## Emitted Signals
None.

## Blueprint
`tests/parallax/ParallaxTest.tscn` (template only): a forest with six layers and a cave with its own backdrop, swapped through a `CameraRoom` that also zooms out. Keys toggle haze, blur, foreground fade, zoom depth and vertical scroll.
