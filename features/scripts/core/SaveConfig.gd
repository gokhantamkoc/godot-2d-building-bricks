class_name SaveConfig
extends Resource
## Settings of the SaveManager autoload. Edit `features/scripts/core/SaveConfig.tres` in the inspector.

enum FileFormat {
	BINARY,    ## Small and fast.
	ENCRYPTED, ## Binary behind `password`: players cannot edit it with ordinary tools.
	JSON,      ## Readable and editable in a text editor.
}

## Saves the player can keep side by side. 1 = no slot panel: the main menu only gets Continue.
@export_range(1, 20) var slot_count: int = 1
## How new files are written. Old files stay loadable after a change, except that ENCRYPTED
## refuses unencrypted ones (they could have been edited).
@export var file_format: FileFormat = FileFormat.BINARY
## For ENCRYPTED. Changing it makes the existing saves unreadable. It ships inside the exported game, so
## it keeps out casual cheaters, not determined ones.
@export var password: String = ""
