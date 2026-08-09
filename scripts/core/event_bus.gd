extends Node
## Global signal hub.
##
## Systems emit and listen here instead of holding direct references to each
## other. Keeps the HUD, audio, and gameplay code decoupled.

# --- Game flow ---
signal game_state_changed(new_state: int, old_state: int)
signal new_game_started()
signal checkpoint_reached(checkpoint_id: String)
signal player_died(cause: String)

# --- Player ---
signal player_spawned(player: Node3D)
signal player_stamina_changed(current: float, maximum: float)
signal flashlight_toggled(is_on: bool)
signal camcorder_toggled(is_on: bool)
## 0.0 = calm, 1.0 = terrified. Drives VHS distortion, breathing, music.
signal fear_changed(value: float)

# --- Interaction ---
signal interaction_target_changed(interactable: Node)
signal interaction_performed(interactable: Node)
## 0..1 progress for hold-to-interact prompts.
signal interaction_hold_progress(value: float)
signal interaction_blocked(reason: String)

# --- Inventory ---
signal item_added(item: Resource)
signal item_removed(item_id: String)
signal item_use_failed(reason: String)

# --- Narrative UI ---
signal subtitle_requested(text: String, duration: float)
signal hint_requested(text: String, duration: float)
signal note_opened(title: String, body: String)
signal note_closed()

# --- Objectives ---
signal objective_added(objective: Resource)
signal objective_completed(objective: Resource)
signal objective_progress_changed(objective: Resource, current: int, required: int)

# --- Fishing ---
signal fishing_session_started()
signal fishing_session_ended(success: bool)

# --- Persistence / settings ---
signal save_completed(slot: int)
signal load_completed(slot: int)
signal settings_changed()
