extends Node
## Headless sanity check for the core systems.
##
## Run it from the editor (F6 on scenes/test/smoke_test.tscn) or from a shell:
##   godot --headless --path . res://scenes/test/smoke_test.tscn --quit-after 120

var _failures := 0


func _ready() -> void:
	_check_input_actions()
	_check_audio_buses()
	_check_data_resources()
	_check_objectives()
	_check_inventory()
	_check_flags_and_saves()

	if _failures == 0:
		print("SMOKE TEST: all checks passed")
	else:
		printerr("SMOKE TEST: %d check(s) failed" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("  ok    %s" % message)
	else:
		_failures += 1
		printerr("  FAIL  %s" % message)


func _check_input_actions() -> void:
	print("input actions")
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint",
			"crouch", "jump", "interact", "flashlight", "camcorder", "journal", "drop", "pause"]:
		_expect(InputMap.has_action(action), "action '%s' exists" % action)


func _check_audio_buses() -> void:
	print("audio buses")
	for bus in ["Master", "Music", "SFX", "Ambience", "Voice", "UI"]:
		_expect(AudioServer.get_bus_index(bus) >= 0, "bus '%s' exists" % bus)


func _check_data_resources() -> void:
	print("data resources")
	_expect(ItemDatabase.get_item("batteries") != null, "item 'batteries' loads")
	_expect(Objectives.get_objective("check_the_lines") != null, "objective 'check_the_lines' loads")
	for path in ["res://scenes/player/player.tscn", "res://scenes/ui/hud.tscn",
			"res://scenes/ui/main_menu.tscn", "res://scenes/test/greybox_lakeshore.tscn"]:
		_expect(ResourceLoader.exists(path), "scene %s exists" % path)


func _check_objectives() -> void:
	print("objective tracker")
	Objectives.clear()
	Objectives.add("check_the_lines")
	_expect(Objectives.get_current() != null, "objective becomes current")
	Objectives.advance("check_the_lines", 3)
	_expect(Objectives.is_completed("check_the_lines"), "objective completes after 3 advances")
	_expect(Objectives.get_current() == null, "no follow-up objective after cabin removal")
	Objectives.clear()


func _check_inventory() -> void:
	print("inventory")
	var inventory := Inventory.new()
	add_child(inventory)
	var batteries := ItemDatabase.get_item("batteries")
	_expect(inventory.add_item(batteries, 2), "item can be added")
	_expect(inventory.has_item("batteries"), "item is present after adding")
	_expect(inventory.get_count("batteries") == 2, "stackable item count is correct")
	_expect(inventory.remove_item("batteries", 2), "item can be removed")
	_expect(not inventory.has_item("batteries"), "item is gone after removal")
	inventory.queue_free()


func _check_flags_and_saves() -> void:
	print("flags and saves")
	GameManager.set_flag("smoke_test_flag")
	_expect(GameManager.has_flag("smoke_test_flag"), "story flag round-trips")

	var slot := 99
	_expect(SaveManager.save_game(slot), "save file writes")
	_expect(SaveManager.has_save(slot), "save file exists on disk")
	var peeked := SaveManager.peek_save(slot)
	_expect(peeked.has("game") and peeked.has("objectives"), "save file has the expected sections")
	SaveManager.delete_save(slot)
	_expect(not SaveManager.has_save(slot), "save file can be deleted")
	GameManager.flags.erase("smoke_test_flag")
