class_name DailyQuests

const QUEST_POOL : Array[Dictionary] = [
	{"id": "pong_win", "mode": SaveManagerApi.GameKind.PONG, "metric": "pong_wins", "target": 1, "xp": 50, "cumulative": true, "title": "Win a Pong match"},
	{"id": "pong_pts", "mode": SaveManagerApi.GameKind.PONG, "metric": "pong_points", "target": 11, "xp": 40, "cumulative": true, "title": "Score 11 points in Pong"},
	{"id": "pong_rally", "mode": SaveManagerApi.GameKind.PONG, "metric": "pong_max_rally", "target": 6, "xp": 50, "cumulative": false, "title": "Reach a 6-hit rally in Pong"},

	{"id": "twin_score", "mode": SaveManagerApi.GameKind.TWIN_PADDLES, "metric": "twin_score", "target": 25, "xp": 50, "cumulative": false, "title": "Score 25 in Twin Paddles"},
	{"id": "twin_bonus", "mode": SaveManagerApi.GameKind.TWIN_PADDLES, "metric": "twin_bonuses", "target": 3, "xp": 45, "cumulative": true, "title": "Collect 3 +5 targets in Twin Paddles"},
	{"id": "twin_play", "mode": SaveManagerApi.GameKind.TWIN_PADDLES, "metric": "twin_matches", "target": 1, "xp": 35, "cumulative": true, "title": "Play a Twin Paddles match"},

	{"id": "rico_score", "mode": SaveManagerApi.GameKind.RICOCHET, "metric": "ricochet_score", "target": 60, "xp": 50, "cumulative": false, "title": "Score 60 in Ricochet"},
	{"id": "rico_bank", "mode": SaveManagerApi.GameKind.RICOCHET, "metric": "ricochet_max_bounces", "target": 2, "xp": 50, "cumulative": false, "title": "Land a 2+ bounce shot in Ricochet"},
	{"id": "rico_rounds", "mode": SaveManagerApi.GameKind.RICOCHET, "metric": "ricochet_rounds", "target": 3, "xp": 45, "cumulative": false, "title": "Clear 3 rounds in Ricochet"},

	{"id": "bbc_bricks", "mode": SaveManagerApi.GameKind.BB_CLASSIC, "metric": "bb_classic_bricks", "target": 30, "xp": 50, "cumulative": true, "title": "Break 30 bricks in Brick Breaker"},
	{"id": "bbc_level", "mode": SaveManagerApi.GameKind.BB_CLASSIC, "metric": "bb_classic_level", "target": 4, "xp": 45, "cumulative": false, "title": "Reach Level 4 in Brick Breaker"},
	{"id": "bbc_play", "mode": SaveManagerApi.GameKind.BB_CLASSIC, "metric": "bb_classic_matches", "target": 1, "xp": 35, "cumulative": true, "title": "Play a Brick Breaker match"},

	{"id": "bbm_bricks", "mode": SaveManagerApi.GameKind.BB_MODERN, "metric": "bb_modern_bricks", "target": 40, "xp": 50, "cumulative": true, "title": "Break 40 bricks in Ball Breaker"},
	{"id": "bbm_level", "mode": SaveManagerApi.GameKind.BB_MODERN, "metric": "bb_modern_level", "target": 8, "xp": 50, "cumulative": false, "title": "Reach Level 8 in Ball Breaker"},
	{"id": "bbm_play", "mode": SaveManagerApi.GameKind.BB_MODERN, "metric": "bb_modern_matches", "target": 1, "xp": 35, "cumulative": true, "title": "Play a Ball Breaker match"},
]

const DAILY_MODES : Array[SaveManagerApi.GameKind] = [
	SaveManagerApi.GameKind.RICOCHET,
	SaveManagerApi.GameKind.BB_MODERN,
	SaveManagerApi.GameKind.BB_CLASSIC,
	SaveManagerApi.GameKind.TWIN_PADDLES,
]

static func generate_for_date(date_seed : int) -> Array[Dictionary]:
	var rng : RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = date_seed

	var all_modes : Array[SaveManagerApi.GameKind] = [
		SaveManagerApi.GameKind.PONG,
		SaveManagerApi.GameKind.TWIN_PADDLES,
		SaveManagerApi.GameKind.RICOCHET,
		SaveManagerApi.GameKind.BB_CLASSIC,
		SaveManagerApi.GameKind.BB_MODERN,
	]
	# Fisher-Yates shuffle with deterministic RNG
	for i : int in range(all_modes.size() - 1, 0, -1):
		var j : int = rng.randi() % (i + 1)
		var tmp : SaveManagerApi.GameKind = all_modes[i]
		all_modes[i] = all_modes[j]
		all_modes[j] = tmp

	var result : Array[Dictionary] = []
	for m_idx : int in 3:
		var chosen_mode : SaveManagerApi.GameKind = all_modes[m_idx]
		var candidates : Array[Dictionary] = []
		for tmpl : Dictionary in QUEST_POOL:
			if int(tmpl["mode"]) == int(chosen_mode):
				candidates.append(tmpl)
		if not candidates.is_empty():
			var pick : Dictionary = candidates[rng.randi() % candidates.size()].duplicate(true)
			pick["progress"] = 0
			pick["completed"] = false
			result.append(pick)
	return result

static func get_daily_mode(date_seed : int) -> SaveManagerApi.GameKind:
	return DAILY_MODES[date_seed % DAILY_MODES.size()]

static func get_daily_medal_thresholds(mode : SaveManagerApi.GameKind) -> Dictionary:
	match mode:
		SaveManagerApi.GameKind.RICOCHET:
			return {"bronze": 40, "silver": 90, "gold": 150}
		SaveManagerApi.GameKind.BB_MODERN:
			return {"bronze": 6, "silver": 12, "gold": 20}
		SaveManagerApi.GameKind.BB_CLASSIC:
			return {"bronze": 3, "silver": 6, "gold": 10}
		SaveManagerApi.GameKind.TWIN_PADDLES:
			return {"bronze": 15, "silver": 35, "gold": 60}
		_:
			return {"bronze": 1, "silver": 5, "gold": 11}
