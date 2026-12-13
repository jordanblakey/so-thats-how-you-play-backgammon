class_name SaveManager
extends RefCounted

const SAVE_PATH := "user://backgammon_save.json"
const ACTIVE_MATCH_PATH := "user://backgammon_active_match.json"
const HISTORY_PATH := "user://backgammon_history.json"
const MAX_HISTORY_ENTRIES := 50


static func create_default_save() -> Dictionary:
	return {
		"schema_version": 1,
		"victory_badge": false,
		"highest_unlocked_match": 1,
		"completed_matches": [],
		"tutorial_completed": false,
		"muted": false,
		"music_muted": false,
		"assist_indicators": true,
	}


static func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	return parsed


static func _write_json(path: String, data) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


static func _delete_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func load_save() -> Dictionary:
	var raw = _read_json(SAVE_PATH)
	if typeof(raw) != TYPE_DICTIONARY:
		return create_default_save()
	var d := create_default_save()
	for k in d.keys():
		if raw.has(k):
			d[k] = raw[k]
	return d


static func persist_save(save_data: Dictionary) -> void:
	_write_json(SAVE_PATH, save_data)


static func load_active_match():
	var raw = _read_json(ACTIVE_MATCH_PATH)
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	if not raw.has("board") or not raw.has("campaign_match"):
		return null
	return raw


static func persist_active_match(active_match) -> void:
	if active_match == null:
		_delete_file(ACTIVE_MATCH_PATH)
	else:
		_write_json(ACTIVE_MATCH_PATH, active_match)


static func load_history() -> Array:
	var raw = _read_json(HISTORY_PATH)
	if typeof(raw) != TYPE_ARRAY:
		return []
	return raw


static func persist_history(history: Array) -> void:
	var trimmed := history.slice(0, MAX_HISTORY_ENTRIES)
	_write_json(HISTORY_PATH, trimmed)
