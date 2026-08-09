@tool
class_name AnamorphicManSculpture
extends Node3D
## Driftwood / scrap that only resolves into a standing man when the player
## approaches from the sculpture's local +Z (the intended viewpoint).

@export var view_distance := 11.0
@export var eye_height := 1.65
@export var piece_count_per_point := 3
@export var rebuild: bool = false:
	set(value):
		if value:
			_build()
			rebuild = false

var _built := false


func _ready() -> void:
	if Engine.is_editor_hint() and get_node_or_null("Pieces") != null:
		return
	_build()


func _build() -> void:
	var pieces := get_node_or_null("Pieces")
	if pieces:
		pieces.free()
	pieces = Node3D.new()
	pieces.name = "Pieces"
	add_child(pieces)
	if Engine.is_editor_hint():
		pieces.owner = get_tree().edited_scene_root

	var mat := _make_material()
	var viewpoint := Vector3(0.0, eye_height, view_distance)
	var silhouette := _silhouette_points()

	var rng := RandomNumberGenerator.new()
	rng.seed = 4177

	for point in silhouette:
		for i in piece_count_per_point:
			var t := lerpf(0.38, 0.96, float(i) / float(maxi(piece_count_per_point - 1, 1)))
			t += rng.randf_range(-0.04, 0.04)
			var pos := viewpoint.lerp(point, clampf(t, 0.2, 0.99))
			var along := (point - viewpoint).normalized()
			var piece := _make_timber(rng, mat)
			pieces.add_child(piece)
			if Engine.is_editor_hint():
				piece.owner = get_tree().edited_scene_root
			piece.position = pos
			# Aim the log along the ray so foreshortening stacks into a body from the view.
			piece.look_at(pos + along, Vector3.UP)
			piece.rotate_object_local(Vector3.RIGHT, deg_to_rad(rng.randf_range(78.0, 98.0)))
			piece.rotate_object_local(Vector3.FORWARD, deg_to_rad(rng.randf_range(-18.0, 18.0)))

	_ensure_viewpoint_marker()
	_built = true


func _ensure_viewpoint_marker() -> void:
	var marker := get_node_or_null("IdealViewpoint") as Marker3D
	if marker == null:
		marker = Marker3D.new()
		marker.name = "IdealViewpoint"
		add_child(marker)
		if Engine.is_editor_hint():
			marker.owner = get_tree().edited_scene_root
	marker.position = Vector3(0.0, eye_height, view_distance)


func _silhouette_points() -> Array[Vector3]:
	# Local-space standing figure on the z=0 plane (meters). Dense enough to read as a man.
	var pts: Array[Vector3] = [
		# Legs
		Vector3(-0.14, 0.08, 0.0),
		Vector3(0.14, 0.08, 0.0),
		Vector3(-0.13, 0.35, 0.0),
		Vector3(0.13, 0.35, 0.0),
		Vector3(-0.12, 0.62, 0.0),
		Vector3(0.12, 0.62, 0.0),
		# Hips / torso
		Vector3(0.0, 0.88, 0.0),
		Vector3(-0.16, 1.05, 0.0),
		Vector3(0.16, 1.05, 0.0),
		Vector3(0.0, 1.18, 0.0),
		Vector3(-0.18, 1.32, 0.0),
		Vector3(0.18, 1.32, 0.0),
		Vector3(0.0, 1.42, 0.0),
		# Shoulders / head
		Vector3(-0.26, 1.52, 0.0),
		Vector3(0.26, 1.52, 0.0),
		Vector3(0.0, 1.62, 0.0),
		Vector3(0.0, 1.78, 0.0),
		Vector3(-0.08, 1.72, 0.0),
		Vector3(0.08, 1.72, 0.0),
		# Arms — one slightly raised (uneasy pose)
		Vector3(-0.36, 1.28, 0.0),
		Vector3(-0.42, 1.05, 0.0),
		Vector3(0.34, 1.25, 0.0),
		Vector3(0.38, 1.02, 0.0),
	]
	return pts


func _make_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.14, 0.1, 1.0)
	mat.roughness = 0.95
	mat.metallic = 0.05
	return mat


func _make_timber(rng: RandomNumberGenerator, mat: Material) -> CSGPrimitive3D:
	var use_box := rng.randf() > 0.45
	if use_box:
		var box := CSGBox3D.new()
		box.size = Vector3(
			rng.randf_range(0.05, 0.11),
			rng.randf_range(0.05, 0.1),
			rng.randf_range(0.55, 1.15)
		)
		box.material = mat
		return box
	var cyl := CSGCylinder3D.new()
	cyl.radius = rng.randf_range(0.03, 0.06)
	cyl.height = rng.randf_range(0.5, 1.2)
	cyl.sides = 6
	cyl.material = mat
	return cyl
