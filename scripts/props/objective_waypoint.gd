class_name ObjectiveWaypoint
extends Marker3D
## Invisible world anchor for HUD navigation.
## Place this at a destination and set `objective_id` — the compass shows
## while that objective is active.

@export var objective_id := ""


func _ready() -> void:
	add_to_group("objective_waypoint")
