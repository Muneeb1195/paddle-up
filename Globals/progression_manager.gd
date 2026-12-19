extends Node

class_name ProgressionManagerApi

signal quest_progress_changed
signal quest_completed(quest : Dictionary)
signal daily_all_completed
signal xp_gained(amount : int, leveled_up : bool)
signal streak_updated(current_streak : int, best_streak : int)
signal streak_freeze_used
signal daily_medal_earned(date_str : String, medal : String)
signal cosmetic_unlocked(category : String, id : int)
signal coins_changed(new_coins : int)
signal cosmetic_equipped(category : String, id : int)

const MAX_STREAK_FREEZES : int = 3
const DAILY_ALL_BONUS_XP : int = 100

const MEDAL_RANK : Dictionary = {
	"": 0,
	"bronze": 1,
	"silver": 2,
	"gold": 3,
}

@onready var global : Globals = Global

var data : Dictionary = {}
var last_match_summary : Dictionary = {}
var _dirty : bool = false

func _ready() -> void:
	_load_or_init()
	check_daily_rollover()
	if bool(data.get("reminder_enabled", false)):
		NotificationHelper.schedule_daily_reminder(int(data.get("reminder_hour", 19)), str(data.get("last_active_date", "")) == get_today_str())

func _load_or_init() -> void:
	var loaded : Dictionary = SaveManager.progression
	data = {
		"xp": int(loaded.get("xp", 0)),
		"level": maxi(1, int(loaded.get("level", 1))),
		"coins": int(loaded.get("coins", 0)),
		"current_streak": int(loaded.get("current_streak", 0)),
		"best_streak": int(loaded.get("best_streak", 0)),
		"streak_freezes": int(loaded.get("streak_freezes", 0)),
		"last_active_date": str(loaded.get("last_active_date", "")),
		"daily_date": str(loaded.get("daily_date", "")),
		"daily_quests": loaded.get("daily_quests", []) if loaded.get("daily_quests") is Array else [],
		"daily_bonus_claimed": bool(loaded.get("daily_bonus_claimed", false)),
		"daily_run_history": loaded.get("daily_run_history", {}) if loaded.get("daily_run_history") is Dictionary else {},
		"mode_stats": loaded.get("mode_stats", {}) if loaded.get("mode_stats") is Dictionary else {},
		"unlocked_themes": loaded.get("unlocked_themes", [0, 1, 2, 3, 4]) if loaded.get("unlocked_themes") is Array else [0, 1, 2, 3, 4],
		"unlocked_ball_skins": loaded.get("unlocked_ball_skins", [0]) if loaded.get("unlocked_ball_skins") is Array else [0],
		"unlocked_ball_trails": loaded.get("unlocked_ball_trails", [0]) if loaded.get("unlocked_ball_trails") is Array else [0],
		"unlocked_paddle_styles": loaded.get("unlocked_paddle_styles", [0]) if loaded.get("unlocked_paddle_styles") is Array else [0],
		"selected_ball_skin": int(loaded.get("selected_ball_skin", 0)),
		"selected_ball_trail": int(loaded.get("selected_ball_trail", 0)),
		"selected_paddle_style": int(loaded.get("selected_paddle_style", 0)),
		"reminder_enabled": bool(loaded.get("reminder_enabled", false)),
		"reminder_hour": int(loaded.get("reminder_hour", 19)),
		"reminder_prompted": bool(loaded.get("reminder_prompted", false)),
		"ads_removed": bool(loaded.get("ads_removed", false)),
	}

static func get_today_str() -> String:
	var d : Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]

static func get_today_seed() -> int:
	var d : Dictionary = Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])

static func xp_for_level(lvl : int) -> int:
	return 100 + maxi(0, lvl - 1) * 50

static func _days_between(from_str : String, to_str : String) -> int:
	if from_str.is_empty() or to_str.is_empty():
		return -1
	var from_unix : int = Time.get_unix_time_from_datetime_string(from_str + "T00:00:00")
	var to_unix : int = Time.get_unix_time_from_datetime_string(to_str + "T00:00:00")
	return int(float(to_unix - from_unix) / 86400.0)

func check_daily_rollover() -> void:
	var today : String = get_today_str()
	var changed : bool = false

	if str(data["daily_date"]) != today:
		data["daily_date"] = today
		data["daily_quests"] = DailyQuests.generate_for_date(get_today_seed())
		data["daily_bonus_claimed"] = false
		changed = true

	var last_active : String = str(data["last_active_date"])
	if not last_active.is_empty() and last_active != today:
		var gap : int = _days_between(last_active, today)
		if gap == 2 and int(data["streak_freezes"]) > 0:
			data["streak_freezes"] = int(data["streak_freezes"]) - 1
			var yesterday_unix : int = Time.get_unix_time_from_datetime_string(today + "T00:00:00") - 86400
			var y_dict : Dictionary = Time.get_date_dict_from_unix_time(yesterday_unix)
			data["last_active_date"] = "%04d-%02d-%02d" % [int(y_dict["year"]), int(y_dict["month"]), int(y_dict["day"])]
			changed = true
			streak_freeze_used.emit()
		elif gap > 1 and int(data["current_streak"]) > 0:
			data["current_streak"] = 0
			changed = true
			streak_updated.emit(0, int(data["best_streak"]))

	if changed:
		SaveManager.save_progression(data)

func record_progress(mode : SaveManagerApi.GameKind, stats : Dictionary, save_now : bool = true) -> void:
	check_daily_rollover()
	var q_res : Dictionary = _apply_quest_stats(mode, stats)
	if not bool(q_res["updated"]):
		return
	_dirty = true
	var q_xp : int = int(q_res["xp"])
	var q_coins : int = int(q_res["coins"])
	var completed : Array = q_res["completed"] as Array
	if not completed.is_empty() or q_xp > 0 or q_coins > 0:
		var streak_changed : bool = _mark_active_today(get_today_str())
		var leveled_up : bool = _add_xp(q_xp)
		if leveled_up:
			q_coins += 30
		data["coins"] = int(data["coins"]) + q_coins
		_check_cosmetic_unlocks()
		save_now = true
		coins_changed.emit(int(data["coins"]))
		if streak_changed:
			streak_updated.emit(int(data["current_streak"]), int(data["best_streak"]))
		xp_gained.emit(q_xp, leveled_up)
	if save_now:
		SaveManager.save_progression(data)
		_dirty = false

func save_if_dirty() -> void:
	if _dirty:
		SaveManager.save_progression(data)
		_dirty = false

func _apply_quest_stats(mode : SaveManagerApi.GameKind, stats : Dictionary) -> Dictionary:
	var quests : Array = data["daily_quests"] as Array
	var any_quest_updated : bool = false
	var completed_quests : Array[Dictionary] = []
	var xp_earned : int = 0
	var coins_earned : int = 0

	for q_var : Variant in quests:
		var q : Dictionary = q_var as Dictionary
		if int(q["mode"]) != int(mode) or bool(q["completed"]):
			continue
		var metric : String = str(q["metric"])
		if not stats.has(metric):
			continue
		var val : int = int(stats[metric])
		var prev_progress : int = int(q["progress"])
		var target : int = int(q["target"])
		var new_progress : int = prev_progress
		if bool(q.get("cumulative", true)):
			new_progress = mini(target, prev_progress + val)
		else:
			new_progress = mini(target, maxi(prev_progress, val))
		if new_progress != prev_progress:
			q["progress"] = new_progress
			any_quest_updated = true
			if new_progress >= target:
				q["completed"] = true
				xp_earned += int(q["xp"])
				coins_earned += 15
				completed_quests.append(q)
				quest_completed.emit(q)

	if any_quest_updated:
		quest_progress_changed.emit()

	if not bool(data["daily_bonus_claimed"]) and _all_quests_completed(quests):
		data["daily_bonus_claimed"] = true
		xp_earned += DAILY_ALL_BONUS_XP
		coins_earned += 40
		daily_all_completed.emit()

	return {
		"updated": any_quest_updated,
		"completed": completed_quests,
		"xp": xp_earned,
		"coins": coins_earned,
	}

func record_match_end(mode : SaveManagerApi.GameKind, stats : Dictionary) -> Dictionary:
	check_daily_rollover()
	var today : String = get_today_str()
	var streak_changed : bool = _mark_active_today(today)

	var xp_earned : int = _compute_base_xp(mode, stats)
	var coins_earned : int = _compute_base_coins(mode, stats)
	var q_res : Dictionary = _apply_quest_stats(mode, stats)
	var completed_quests : Array[Dictionary] = q_res["completed"] as Array[Dictionary]
	xp_earned += int(q_res["xp"])
	coins_earned += int(q_res["coins"])

	var medal : String = ""
	if global.daily_seed != 0 and int(mode) == int(DailyQuests.get_daily_mode(global.daily_seed)):
		medal = _evaluate_daily_medal(mode, stats)
		if not medal.is_empty():
			var history : Dictionary = data["daily_run_history"] as Dictionary
			var existing : String = str(history.get(today, ""))
			if int(MEDAL_RANK.get(medal, 0)) > int(MEDAL_RANK.get(existing, 0)):
				history[today] = medal
				match medal:
					"bronze": coins_earned += 10
					"silver": coins_earned += 25
					"gold": coins_earned += 45
				daily_medal_earned.emit(today, medal)
		global.daily_seed = 0

	_update_mode_stats(mode, stats)
	var leveled_up : bool = _add_xp(xp_earned)
	if leveled_up:
		coins_earned += 30
	data["coins"] = int(data["coins"]) + coins_earned
	var unlocked_themes : Array[int] = _check_cosmetic_unlocks()
	SaveManager.save_progression(data)
	_dirty = false
	coins_changed.emit(int(data["coins"]))
	if bool(data.get("reminder_enabled", false)):
		NotificationHelper.schedule_daily_reminder(int(data.get("reminder_hour", 19)), true)

	if streak_changed:
		streak_updated.emit(int(data["current_streak"]), int(data["best_streak"]))
	xp_gained.emit(xp_earned, leveled_up)

	last_match_summary = {
		"xp_earned": xp_earned,
		"coins_earned": coins_earned,
		"leveled_up": leveled_up,
		"completed_quests": completed_quests,
		"medal": medal,
		"unlocked_themes": unlocked_themes,
	}
	return last_match_summary

func _mark_active_today(today : String) -> bool:
	var last_active : String = str(data["last_active_date"])
	if last_active == today:
		return false
	var gap : int = _days_between(last_active, today)
	if gap == 1:
		data["current_streak"] = int(data["current_streak"]) + 1
	else:
		data["current_streak"] = 1
	var cur : int = int(data["current_streak"])
	if cur > int(data["best_streak"]):
		data["best_streak"] = cur
	if cur > 0 and cur % 7 == 0 and int(data["streak_freezes"]) < MAX_STREAK_FREEZES:
		data["streak_freezes"] = int(data["streak_freezes"]) + 1
	data["last_active_date"] = today
	return true

func _all_quests_completed(quests : Array) -> bool:
	if quests.is_empty():
		return false
	for q_var : Variant in quests:
		var q : Dictionary = q_var as Dictionary
		if not bool(q.get("completed", false)):
			return false
	return true

func _compute_base_xp(mode : SaveManagerApi.GameKind, stats : Dictionary) -> int:
	var base : int = 10
	match mode:
		SaveManagerApi.GameKind.PONG:
			base += 20 if bool(stats.get("won", false)) else 5
		SaveManagerApi.GameKind.TWIN_PADDLES:
			base += mini(30, int(float(stats.get("twin_score", 0)) / 2.0))
		SaveManagerApi.GameKind.RICOCHET:
			base += mini(30, int(float(stats.get("ricochet_score", 0)) / 5.0))
		SaveManagerApi.GameKind.BB_CLASSIC:
			base += mini(30, int(float(stats.get("bricks_for_xp", stats.get("bb_classic_bricks", 0))) / 2.0))
		SaveManagerApi.GameKind.BB_MODERN:
			base += mini(30, int(float(stats.get("bricks_for_xp", stats.get("bb_modern_bricks", 0))) / 3.0))
	return base

func _compute_base_coins(mode : SaveManagerApi.GameKind, stats : Dictionary) -> int:
	var coins : int = 2
	match mode:
		SaveManagerApi.GameKind.PONG:
			coins += 4 if bool(stats.get("won", false)) else 1
		SaveManagerApi.GameKind.TWIN_PADDLES:
			coins += mini(6, int(float(stats.get("twin_score", 0)) / 10.0))
		SaveManagerApi.GameKind.RICOCHET:
			coins += mini(6, int(float(stats.get("ricochet_score", 0)) / 25.0))
		SaveManagerApi.GameKind.BB_CLASSIC:
			coins += mini(6, int(float(stats.get("bricks_for_xp", stats.get("bb_classic_bricks", 0))) / 10.0))
		SaveManagerApi.GameKind.BB_MODERN:
			coins += mini(6, int(float(stats.get("bricks_for_xp", stats.get("bb_modern_bricks", 0))) / 15.0))
	return coins

func _evaluate_daily_medal(mode : SaveManagerApi.GameKind, stats : Dictionary) -> String:
	var thresholds : Dictionary = DailyQuests.get_daily_medal_thresholds(mode)
	var score_val : int = 0
	match mode:
		SaveManagerApi.GameKind.RICOCHET:
			score_val = int(stats.get("ricochet_score", 0))
		SaveManagerApi.GameKind.BB_MODERN:
			score_val = int(stats.get("bb_modern_level", 0))
		SaveManagerApi.GameKind.BB_CLASSIC:
			score_val = int(stats.get("bb_classic_level", 0))
		SaveManagerApi.GameKind.TWIN_PADDLES:
			score_val = int(stats.get("twin_score", 0))
	if score_val >= int(thresholds["gold"]):
		return "gold"
	if score_val >= int(thresholds["silver"]):
		return "silver"
	if score_val >= int(thresholds["bronze"]):
		return "bronze"
	return ""

func _update_mode_stats(mode : SaveManagerApi.GameKind, stats : Dictionary) -> void:
	var mode_stats : Dictionary = data["mode_stats"] as Dictionary
	var key : String = str(int(mode))
	var entry : Dictionary = mode_stats.get(key, {"matches": 0, "best": 0}) as Dictionary
	entry["matches"] = int(entry.get("matches", 0)) + 1
	var best_candidate : int = 0
	match mode:
		SaveManagerApi.GameKind.PONG:
			best_candidate = int(stats.get("pong_max_rally", 0))
		SaveManagerApi.GameKind.TWIN_PADDLES:
			best_candidate = int(stats.get("twin_score", 0))
		SaveManagerApi.GameKind.RICOCHET:
			best_candidate = int(stats.get("ricochet_score", 0))
		SaveManagerApi.GameKind.BB_CLASSIC:
			best_candidate = int(stats.get("bb_classic_level", 0))
		SaveManagerApi.GameKind.BB_MODERN:
			best_candidate = int(stats.get("bb_modern_level", 0))
	entry["best"] = maxi(int(entry.get("best", 0)), best_candidate)
	mode_stats[key] = entry

func mark_reminder_prompted(accepted : bool) -> void:
	data["reminder_prompted"] = true
	if accepted:
		NotificationHelper.request_permission()
	set_reminder_enabled(accepted)

func set_reminder_enabled(enabled : bool) -> void:
	data["reminder_enabled"] = enabled
	SaveManager.save_progression(data)
	if enabled:
		NotificationHelper.request_permission()
		NotificationHelper.schedule_daily_reminder(int(data.get("reminder_hour", 19)), str(data.get("last_active_date", "")) == get_today_str())
	else:
		NotificationHelper.cancel_daily_reminder()

func get_coins() -> int:
	return int(data.get("coins", 0))

func _unlocked_key(category : String) -> String:
	match category:
		"ball_skin": return "unlocked_ball_skins"
		"ball_trail": return "unlocked_ball_trails"
		"paddle_style": return "unlocked_paddle_styles"
		"theme": return "unlocked_themes"
	return ""

func _selected_key(category : String) -> String:
	match category:
		"ball_skin": return "selected_ball_skin"
		"ball_trail": return "selected_ball_trail"
		"paddle_style": return "selected_paddle_style"
	return ""

func is_unlocked(category : String, id : int) -> bool:
	var key : String = _unlocked_key(category)
	if key.is_empty():
		return false
	var arr : Array = data.get(key, []) as Array
	for v : Variant in arr:
		if int(v) == id:
			return true
	return false

func get_selected(category : String) -> int:
	if category == "theme":
		return int(global.chosen_color)
	var key : String = _selected_key(category)
	if key.is_empty():
		return 0
	return int(data.get(key, 0))

func buy_item(category : String, id : int) -> bool:
	if is_unlocked(category, id):
		return equip_item(category, id)
	var item : Dictionary = ShopCatalog.get_item(category, id)
	if item.is_empty():
		return false
	var price : int = int(item.get("price", 0))
	if get_coins() < price:
		return false
	data["coins"] = get_coins() - price
	var key : String = _unlocked_key(category)
	var arr : Array = data.get(key, []) as Array
	arr.append(id)
	data[key] = arr
	cosmetic_unlocked.emit(category, id)
	coins_changed.emit(get_coins())
	return equip_item(category, id)

func equip_item(category : String, id : int) -> bool:
	if not is_unlocked(category, id):
		return false
	if category == "theme":
		global.set_color_index(id)
	else:
		var key : String = _selected_key(category)
		if not key.is_empty():
			data[key] = id
	SaveManager.save_progression(data)
	cosmetic_equipped.emit(category, id)
	return true

func debug_unlock_all() -> void:
	for cat : String in ["ball_skin", "ball_trail", "theme", "paddle_style"]:
		var key : String = _unlocked_key(cat)
		var arr : Array = []
		for item : Dictionary in ShopCatalog.get_items(cat):
			arr.append(int(item["id"]))
		data[key] = arr
	data["coins"] = maxi(get_coins(), 9999)
	SaveManager.save_progression(data)
	coins_changed.emit(get_coins())

func get_unlocked_themes() -> Array[int]:
	var raw : Array = data.get("unlocked_themes", [0, 1, 2, 3, 4]) as Array
	var res : Array[int] = []
	for v : Variant in raw:
		var idx : int = int(v)
		if not idx in res:
			res.append(idx)
	res.sort()
	return res

func _check_cosmetic_unlocks() -> Array[int]:
	var unlocked : Array = data["unlocked_themes"] as Array
	var newly_unlocked : Array[int] = []
	var best_streak : int = int(data["best_streak"])
	var lvl : int = int(data["level"])
	var rules : Array[Array] = [
		[5, best_streak >= 3],
		[6, lvl >= 3],
		[7, best_streak >= 7],
		[8, lvl >= 6],
		[9, best_streak >= 14],
	]
	for rule : Array in rules:
		var theme_idx : int = int(rule[0])
		var cond : bool = bool(rule[1])
		if cond and not theme_idx in unlocked:
			unlocked.append(theme_idx)
			newly_unlocked.append(theme_idx)
			cosmetic_unlocked.emit("theme", theme_idx)
	return newly_unlocked

func is_ads_removed() -> bool:
	return bool(data.get("ads_removed", false))

func set_ads_removed(removed : bool) -> void:
	data["ads_removed"] = removed
	SaveManager.save_progression(data)

func add_coins(amount : int) -> void:
	if amount <= 0:
		return
	data["coins"] = get_coins() + amount
	SaveManager.save_progression(data)
	coins_changed.emit(get_coins())

func add_streak_freeze(amount : int = 1) -> bool:
	if amount <= 0:
		return false
	var cur : int = int(data.get("streak_freezes", 0))
	if cur >= MAX_STREAK_FREEZES:
		return false
	data["streak_freezes"] = mini(MAX_STREAK_FREEZES, cur + amount)
	SaveManager.save_progression(data)
	return true

func _add_xp(amount : int) -> bool:
	var xp : int = int(data["xp"]) + amount
	var lvl : int = int(data["level"])
	var leveled_up : bool = false
	while xp >= xp_for_level(lvl):
		xp -= xp_for_level(lvl)
		lvl += 1
		leveled_up = true
	data["xp"] = xp
	data["level"] = lvl
	return leveled_up
