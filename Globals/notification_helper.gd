class_name NotificationHelper

const REMINDER_TAG : int = 1001

static func _get_plugin() -> Object:
	if Engine.has_singleton("LocalNotification"):
		return Engine.get_singleton("LocalNotification")
	if Engine.has_singleton("GodotLocalNotification"):
		return Engine.get_singleton("GodotLocalNotification")
	return null

static func request_permission() -> void:
	if OS.get_name() == "Android":
		OS.request_permission("android.permission.POST_NOTIFICATIONS")
	var plugin : Object = _get_plugin()
	if plugin != null and plugin.has_method("request_permission"):
		plugin.call("request_permission")

static func schedule_daily_reminder(hour : int = 19, played_today : bool = false) -> void:
	var plugin : Object = _get_plugin()
	if plugin == null:
		return
	cancel_daily_reminder()
	var now : Dictionary = Time.get_datetime_dict_from_system()
	var target_sec : int = hour * 3600
	var current_sec : int = int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"])
	var delay_sec : int = target_sec - current_sec
	if played_today or delay_sec <= 0:
		delay_sec += 86400
	if plugin.has_method("show"):
		plugin.call("show", "Paddle Up Daily", "Your 3 daily quests & seeded run are ready!", delay_sec, REMINDER_TAG)

static func cancel_daily_reminder() -> void:
	var plugin : Object = _get_plugin()
	if plugin == null:
		return
	if plugin.has_method("cancel"):
		plugin.call("cancel", REMINDER_TAG)
