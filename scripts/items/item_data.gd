@tool
class_name ItemData
extends Resource
## Definition of an inventory item. Save as .tres in res://resources/items/.

@export var id := ""
@export var display_name := "Item"
@export_multiline var description := ""
@export var icon: Texture2D
## Optional prop shown in the first-person hand while carried.
@export var world_scene: PackedScene
## If true / when carried: first-person arms show a world_scene prop for this item.
@export var held_in_hand := true
## Preferred hand. If that hand is full, the other hand is used.
@export_enum("right", "left") var hold_hand := "right"
## When true, G (drop) can place this back in the world via `pickup_scene`.
@export var droppable := false
## World prop spawned on drop (usually the original pickup scene).
@export var pickup_scene: PackedScene
@export var stackable := false
@export var max_stack := 1
## Key items stay in the journal list; they may still be droppable if set above.
@export var key_item := false
@export_multiline var pickup_subtitle := ""
@export var pickup_sound: AudioStream

@export_group("Eating")
## Held item can be eaten with Interact when nothing else is targeted.
@export var edible := false
## Clicks needed to finish it. 0 = not edible even if `edible` is set.
@export var eat_bites := 3
## Seconds after a bite before the next click registers.
@export var eat_cooldown := 2.0
## Subtitle on each bite. Empty = generic.
@export var bite_subtitle := ""
## Subtitle on the last bite (item removed). Empty = generic.
@export var finished_subtitle := ""
