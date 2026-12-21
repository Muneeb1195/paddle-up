extends Node

class_name SaveManagerApi

enum GameKind { PONG, BB_CLASSIC, BB_MODERN, TWIN_PADDLES, RICOCHET }

const SAVE_VERSION : int = 1
const MAX_HIGH_SCORES : int = 5
const MAX_COLOR_INDEX : int = 9

const SAVE_PATHS : Dictionary = {
	GameKind.BB_CLASSIC : "/PaddleUp/BB Classic/bb_clas.save",
	GameKind.BB_MODERN : "/PaddleUp/BB Modern/bb_mod.save",
}
const HIGH_SCORE_PATHS : Dictionary = {
	GameKind.PONG : "/PaddleUp/Pong/pong_hs.save",
	GameKind.BB_CLASSIC : "/PaddleUp/BB Classic/bb_clas_hs.save",
	GameKind.BB_MODERN : "/PaddleUp/BB Modern/bb_mod_hs.save",
	GameKind.TWIN_PADDLES : "/PaddleUp/TwinPaddles/twin_hs.save",
	GameKind.RICOCHET : "/PaddleUp/Ricochet/ricochet_hs.save",
}
const LEGACY_SETTINGS_PATH : String = "/PaddleUp/settings.save"
const SETTINGS_CFG_PATH : String = "/PaddleUp/settings.cfg"
const PROGRESSION_PATH : String = "/PaddleUp/progression.save"

var _root_dir : String = ProjectSettings.globalize_path("user://").trim_suffix("/")

var bb_mod_dict : Dictionary = {}
var bb_clas_dict : Dictionary = {}
var bb_mod_hs : Array = []
var bb_clas_hs : Array = []
var pong_hs : Array = []
var twin_paddles_hs : Array = []
var ricochet_hs : Array = []
var progression : Dictionary = {}

var sfx_enabled : bool = true
var music_enabled : bool = true
var haptics_enabled : bool = true
var amoled_mode : bool = false
var high_refresh_rate : bool = false
var color_index : int = 0

func _ready() -> void:
	_make_directories()
	load_all()

func _make_directories() -> void:
	for sub : String in ["", "/BB Modern", "/BB Classic", "/Pong", "/TwinPaddles", "/Ricochet"]:
		var dir_path : String = _root_dir + "/PaddleUp" + sub
		var err : Error = DirAccess.make_dir_recursive_absolute(dir_path)
		if err != OK:
			push_error("Failed to create save directory %s: %s" % [dir_path, error_string(err)])

func load_all() -> void:
	bb_mod_dict = load_game_dict(GameKind.BB_MODERN)
	bb_clas_dict = load_game_dict(GameKind.BB_CLASSIC)
	bb_mod_hs = load_high_scores(GameKind.BB_MODERN)
	bb_clas_hs = load_high_scores(GameKind.BB_CLASSIC)
	pong_hs = load_high_scores(GameKind.PONG)
	twin_paddles_hs = load_high_scores(GameKind.TWIN_PADDLES)
	ricochet_hs = load_high_scores(GameKind.RICOCHET)
	progression = load_progression()
	load_settings()

func load_settings() -> void:
	var cfg : ConfigFile = ConfigFile.new()
	var cfg_path : String = _root_dir + SETTINGS_CFG_PATH
	var err : Error = cfg.load(cfg_path)
	if err == OK:
		sfx_enabled = bool(cfg.get_value("settings", "sfx_enabled", true))
		music_enabled = bool(cfg.get_value("settings", "music_enabled", true))
		haptics_enabled = bool(cfg.get_value("settings", "haptics_enabled", true))
		amoled_mode = bool(cfg.get_value("settings", "amoled_mode", false))
		high_refresh_rate = bool(cfg.get_value("settings", "high_refresh_rate", false))
		color_index = clampi(int(cfg.get_value("settings", "color_index", 0)), 0, MAX_COLOR_INDEX)
		return
	if err != ERR_FILE_NOT_FOUND:
		push_warning("Failed to load settings.cfg (%s): %s" % [cfg_path, error_string(err)])

	# One-time migration from legacy JSON settings.save
	var raw : Variant = _read_file(LEGACY_SETTINGS_PATH)
	if raw is Dictionary:
		var data : Variant = _migrate(raw, {})
		if data is Dictionary:
			var settings : Dictionary = data as Dictionary
			sfx_enabled = bool(settings.get("sfx_enabled", true))
			haptics_enabled = bool(settings.get("haptics_enabled", true))
			color_index = clampi(int(settings.get("color_index", 0)), 0, MAX_COLOR_INDEX)
			save_settings()

func save_settings() -> void:
	var cfg : ConfigFile = ConfigFile.new()
	cfg.set_value("settings", "sfx_enabled", sfx_enabled)
	cfg.set_value("settings", "music_enabled", music_enabled)
	cfg.set_value("settings", "haptics_enabled", haptics_enabled)
	cfg.set_value("settings", "amoled_mode", amoled_mode)
	cfg.set_value("settings", "high_refresh_rate", high_refresh_rate)
	cfg.set_value("settings", "color_index", color_index)
	var cfg_path : String = _root_dir + SETTINGS_CFG_PATH
	var dir_err : Error = DirAccess.make_dir_recursive_absolute(cfg_path.get_base_dir())
	if dir_err != OK:
		push_error("Failed to create settings directory: " + error_string(dir_err))
		return
	var err : Error = cfg.save(cfg_path)
	if err != OK:
		push_error("Failed to save settings.cfg (%s): %s" % [cfg_path, error_string(err)])
	save_boot_splash_override(amoled_mode)

func save_boot_splash_override(is_amoled : bool) -> void:
	var ov : ConfigFile = ConfigFile.new()
	ov.set_value("application", "boot_splash/bg_color", Color.BLACK if is_amoled else Color(0.96, 0.96, 0.96, 1.0))
	ov.set_value("application", "boot_splash/image", "res://Assets/splash_amoled.png" if is_amoled else "res://Assets/splash_light.png")
	ov.save("user://override.cfg")

func load_game_dict(kind : GameKind) -> Dictionary:
	if not SAVE_PATHS.has(kind):
		return {}
	var raw : Variant = _read_file(SAVE_PATHS[kind])
	var data : Variant = _migrate(raw, {})
	return data as Dictionary if data is Dictionary else {}

func load_progression() -> Dictionary:
	var raw : Variant = _read_file(PROGRESSION_PATH)
	var data : Variant = _migrate(raw, {})
	return data as Dictionary if data is Dictionary else {}

func save_progression(data : Dictionary) -> void:
	progression = data
	_write_file(PROGRESSION_PATH, {"version" : SAVE_VERSION, "data" : data})

func has_save(kind : GameKind) -> bool:
	match kind:
		GameKind.BB_CLASSIC:
			return not bb_clas_dict.is_empty()
		GameKind.BB_MODERN:
			return not bb_mod_dict.is_empty()
	return false

func delete_save(kind : GameKind) -> void:
	match kind:
		GameKind.BB_CLASSIC:
			bb_clas_dict.clear()
		GameKind.BB_MODERN:
			bb_mod_dict.clear()
	if not SAVE_PATHS.has(kind):
		return
	var full_path : String = _root_dir + SAVE_PATHS[kind]
	if FileAccess.file_exists(full_path):
		var err : Error = DirAccess.remove_absolute(full_path)
		if err != OK:
			push_error("Failed to delete save %s: %s" % [full_path, error_string(err)])

func load_high_scores(kind : GameKind) -> Array:
	var raw : Variant = _read_file(HIGH_SCORE_PATHS[kind])
	var data : Variant = _migrate(raw, [])
	var entries : Array = data as Array if data is Array else []
	var valid : Array = []
	for entry : Variant in entries:
		var entry_arr : Array = entry as Array if entry is Array else []
		if not entry_arr.is_empty() and entry_arr[0] is String and (entry_arr[1] is int or entry_arr[1] is float):
			valid.append([entry_arr[0], int(entry_arr[1])])
	return valid

func save_dict(kind : GameKind, dict : Dictionary) -> void:
	if not SAVE_PATHS.has(kind):
		return
	_write_file(SAVE_PATHS[kind], {"version" : SAVE_VERSION, "data" : dict})

func save_high_scores(kind : GameKind) -> void:
	_write_file(HIGH_SCORE_PATHS[kind], {"version" : SAVE_VERSION, "data" : _hs_array(kind)})

func get_high_scores(kind : GameKind) -> Array:
	return _hs_array(kind)

func is_high_score(kind : GameKind, score : int) -> bool:
	if score <= 0:
		return false
	var arr : Array = _hs_array(kind)
	if arr.size() < MAX_HIGH_SCORES:
		return true
	var lowest : Array = arr.back() as Array
	return lowest.size() >= 2 and score > int(lowest[1])

func add_high_score(kind : GameKind, player_name : String, score : int) -> void:
	var arr : Array = _hs_array(kind)
	arr.append([player_name, score])
	arr.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	if arr.size() > MAX_HIGH_SCORES:
		arr.resize(MAX_HIGH_SCORES)
	save_high_scores(kind)

func _migrate(raw : Variant, default_data : Variant) -> Variant:
	if raw == null:
		return default_data
	if raw is Array:
		return raw
	if raw is Dictionary:
		var dict : Dictionary = raw as Dictionary
		if not dict.has("version"):
			if dict.has("HighScores") and default_data is Array:
				return dict.get("HighScores", default_data)
			return dict
		var ver : int = int(dict.get("version", 0))
		var data : Variant = dict.get("data", default_data)
		if ver <= 0:
			return dict
		return data
	return default_data

func _hs_array(kind : GameKind) -> Array:
	match kind:
		GameKind.PONG:
			return pong_hs
		GameKind.BB_CLASSIC:
			return bb_clas_hs
		GameKind.BB_MODERN:
			return bb_mod_hs
		GameKind.TWIN_PADDLES:
			return twin_paddles_hs
		GameKind.RICOCHET:
			return ricochet_hs
	return []

func _read_file(path : String) -> Variant:
	var full_path : String = _root_dir + path
	if not FileAccess.file_exists(full_path):
		return null
	var save_file : FileAccess = FileAccess.open(full_path, FileAccess.READ)
	if save_file == null:
		push_warning("Failed to open save file %s: %s" % [full_path, error_string(FileAccess.get_open_error())])
		return null
	var json_string : String = save_file.get_line()
	save_file.close()
	if json_string.is_empty():
		return null
	var json : JSON = JSON.new()
	var parse_result : Error = json.parse(json_string)
	if parse_result != OK:
		push_warning("Save parse error in " + full_path + ": " + json.get_error_message())
		return null
	return json.get_data()

func _write_file(path : String, content : Variant) -> void:
	var full_path : String = _root_dir + path
	var dir_err : Error = DirAccess.make_dir_recursive_absolute(full_path.get_base_dir())
	if dir_err != OK:
		push_error("Failed to create save directory for %s: %s" % [full_path, error_string(dir_err)])
		return
	var tmp_path : String = full_path + ".tmp"
	var save_file : FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if save_file == null:
		push_error("Failed to open save file for writing %s: %s" % [tmp_path, error_string(FileAccess.get_open_error())])
		return
	save_file.store_line(JSON.stringify(content))
	save_file.close()
	var rename_err : Error = DirAccess.rename_absolute(tmp_path, full_path)
	if rename_err != OK:
		push_error("Failed to commit save file %s: %s" % [full_path, error_string(rename_err)])
