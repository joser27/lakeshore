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
	_expect(ItemDatabase.get_item("hand_drill") != null, "item 'hand_drill' loads")
	_expect(ItemDatabase.get_item("firewood") != null, "item 'firewood' loads")
	_expect(ItemDatabase.get_item("knife") != null, "item 'knife' loads")
	_expect(ItemDatabase.get_item("fishing_rod") != null, "item 'fishing_rod' loads")
	_expect(ItemDatabase.get_item("boot") != null, "item 'boot' loads")
	_expect(ItemDatabase.get_item("severed_arm") != null, "item 'severed_arm' loads")
	_expect(ItemDatabase.get_item("lake_fish") != null, "item 'lake_fish' loads")
	_expect(ItemDatabase.get_item("cooked_fish") != null, "item 'cooked_fish' loads")
	_expect(ItemDatabase.get_item("cooked_fish").edible, "cooked_fish is edible")
	_expect(ItemDatabase.get_item("cooked_fish").eat_bites == 3, "cooked_fish takes 3 bites")
	_expect(is_equal_approx(ItemDatabase.get_item("cooked_fish").eat_cooldown, 2.0), "cooked_fish bite cooldown is 2s")
	_expect(Objectives.get_objective("unpack_camp") != null, "objective 'unpack_camp' loads")
	_expect(Objectives.get_objective("drill_the_hole") != null, "objective 'drill_the_hole' loads")
	_expect(Objectives.get_objective("listen_to_radio") != null, "objective 'listen_to_radio' loads")
	_expect(Objectives.get_objective("get_firewood") != null, "objective 'get_firewood' loads")
	_expect(Objectives.get_objective("feed_stove") != null, "objective 'feed_stove' loads")
	_expect(Objectives.get_objective("start_fishing") != null, "objective 'start_fishing' loads")
	_expect(Objectives.get_objective("cook_dinner") != null, "objective 'cook_dinner' loads")
	_expect(Objectives.get_objective("weather_the_storm") != null, "objective 'weather_the_storm' loads")
	_expect(Objectives.get_objective("check_the_lines") != null, "objective 'check_the_lines' loads")
	for path in ["res://scenes/player/player.tscn", "res://scenes/ui/hud.tscn",
			"res://scenes/ui/main_menu.tscn", "res://scenes/test/greybox_lakeshore.tscn",
			"res://scenes/props/backpack.tscn", "res://scenes/props/hand_drill.tscn",
			"res://scenes/props/drill_spot.tscn", "res://scenes/props/radio.tscn",
			"res://scenes/props/firewood_pile.tscn", "res://scenes/props/camp_knife.tscn",
			"res://scenes/props/fishing_rod.tscn", "res://scenes/props/fishing_hole.tscn",
			"res://scenes/props/objective_waypoint.tscn",
			"res://scenes/ui/objective_compass.tscn", "res://scenes/ui/fishing_minigame.tscn",
			"res://scenes/ui/cooking_minigame.tscn"]:
		_expect(ResourceLoader.exists(path), "scene %s exists" % path)


func _check_objectives() -> void:
	print("objective tracker")
	Objectives.clear()
	Objectives.add("unpack_camp")
	_expect(Objectives.get_current() != null, "unpack objective becomes current")
	_expect(Objectives.get_current().id == "unpack_camp", "current objective is unpack_camp")
	Objectives.complete("unpack_camp")
	_expect(Objectives.is_completed("unpack_camp"), "unpack objective completes")
	_expect(Objectives.get_current() != null, "drill objective unlocks after unpack")
	_expect(Objectives.get_current().id == "drill_the_hole", "current objective is drill_the_hole")
	Objectives.complete("drill_the_hole")
	_expect(Objectives.is_completed("drill_the_hole"), "drill objective completes")
	_expect(Objectives.get_current() != null, "radio objective unlocks after drill")
	_expect(Objectives.get_current().id == "listen_to_radio", "current objective is listen_to_radio")
	Objectives.complete("listen_to_radio")
	_expect(Objectives.is_completed("listen_to_radio"), "radio objective completes")
	_expect(Objectives.get_current() != null, "firewood objective unlocks after radio")
	_expect(Objectives.get_current().id == "get_firewood", "current objective is get_firewood")
	_expect(Objectives.is_active("get_firewood"), "get_firewood is active")
	Objectives.advance("get_firewood")
	_expect(Objectives.is_completed("get_firewood"), "firewood objective completes")
	_expect(Objectives.get_current().id == "feed_stove", "feed_stove unlocks after gathering")
	Objectives.complete("feed_stove")
	_expect(Objectives.is_completed("feed_stove"), "feed_stove completes")
	_expect(Objectives.get_current() != null, "fishing objective unlocks after stove")
	_expect(Objectives.get_current().id == "start_fishing", "current objective is start_fishing")
	Objectives.complete("start_fishing")
	_expect(Objectives.is_completed("start_fishing"), "start_fishing completes")
	_expect(Objectives.get_current() != null, "cook dinner unlocks after fishing")
	_expect(Objectives.get_current().id == "cook_dinner", "current objective is cook_dinner")
	Objectives.complete("cook_dinner")
	_expect(Objectives.is_completed("cook_dinner"), "cook_dinner completes")
	_expect(Objectives.get_current() != null, "weather objective unlocks after dinner")
	_expect(Objectives.get_current().id == "weather_the_storm", "current objective is weather_the_storm")
	Objectives.complete("weather_the_storm")
	_expect(Objectives.is_completed("weather_the_storm"), "weather_the_storm completes")
	_expect(Objectives.get_current() == null, "no follow-up objective after storm beat")
	Objectives.clear()
	Objectives.add("check_the_lines")
	_expect(Objectives.get_current() != null, "tip-ups objective still loads")
	Objectives.advance("check_the_lines", 3)
	_expect(Objectives.is_completed("check_the_lines"), "objective completes after 3 advances")
	Objectives.clear()


func _check_inventory() -> void:
	print("inventory")
	var inventory := Inventory.new()
	add_child(inventory)
	var knife := ItemDatabase.get_item("knife")
	var drill := ItemDatabase.get_item("hand_drill")
	var firewood := ItemDatabase.get_item("firewood")
	_expect(inventory.add_item(knife, 1), "knife goes in a hand")
	_expect(inventory.get_item_in_hand("right") == knife, "knife prefers right hand")
	_expect(inventory.add_item(drill, 1), "drill can overflow to free hand")
	_expect(inventory.get_item_in_hand("left") == drill, "drill takes left when right is full")
	_expect(not inventory.add_item(firewood, 1), "third item is blocked when both hands full")
	_expect(inventory.drop_all_held_items().size() == 2, "both hands can drop")
	_expect(inventory.add_item(firewood, 1), "firewood can be taken after drop")
	_expect(inventory.get_item_in_hand("left") == firewood, "firewood prefers left hand")
	inventory.clear()
	var cooked := ItemDatabase.get_item("cooked_fish")
	_expect(inventory.add_item(cooked, 1), "cooked fish goes in a hand")
	var bite1 := inventory.try_bite()
	_expect(bool(bite1.get("ok", false)) and int(bite1.get("bites_left", -1)) == 2, "first bite leaves 2")
	_expect(not bool(inventory.try_bite().get("ok", false)), "second bite blocked by cooldown")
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
