@tool
class_name ObjectiveData
extends Resource
## A single task shown in the HUD / journal.
##
## Create these as .tres files under res://resources/objectives/.

@export var id: String = ""
@export var title: String = "New objective"
@export_multiline var description: String = ""
## How many times `Objectives.advance(id)` must be called to finish it.
@export var required_count: int = 1
## Hidden objectives are tracked but not shown until revealed.
@export var hidden: bool = false
## Optional objective ids unlocked when this one completes.
@export var unlocks: PackedStringArray = PackedStringArray()
## Short HUD tip shown once when this objective is added.
@export_multiline var intro_hint: String = ""
@export var intro_hint_duration: float = 4.5
## If set, `intro_hint` is skipped when the player already has this item id.
@export var intro_hint_unless_item: String = ""
