@tool
class_name ItemData
extends Resource
## Definition of an inventory item. Save as .tres in res://resources/items/.

@export var id := ""
@export var display_name := "Item"
@export_multiline var description := ""
@export var icon: Texture2D
## Optional prop spawned when the item is dropped or equipped.
@export var world_scene: PackedScene
@export var stackable := false
@export var max_stack := 1
## Key items cannot be dropped and are listed separately in the journal.
@export var key_item := false
@export_multiline var pickup_subtitle := ""
@export var pickup_sound: AudioStream
