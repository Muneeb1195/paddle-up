extends AdProvider

class_name AdMobProvider

const PLUGIN_NAME : String = "PoingGodotAdMob"

var _plugin : Object = null

func is_available() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton(PLUGIN_NAME)

func initialize() -> void:
	if not is_available():
		return
	_plugin = Engine.get_singleton(PLUGIN_NAME)
	if _plugin == null:
		return
	_connect_signal("on_initialization_complete", _on_plugin_initialized)
	_connect_signal("on_consent_info_updated", _on_plugin_consent_updated)
	_connect_signal("on_interstitial_ad_loaded", _on_interstitial_loaded)
	_connect_signal("on_interstitial_ad_failed_to_load", _on_interstitial_failed)
	_connect_signal("on_interstitial_ad_dismissed", _on_interstitial_closed)
	_connect_signal("on_rewarded_ad_loaded", _on_rewarded_loaded)
	_connect_signal("on_rewarded_ad_failed_to_load", _on_rewarded_failed)
	_connect_signal("on_rewarded_ad_earned", _on_rewarded_earned)
	_connect_signal("on_rewarded_ad_dismissed", _on_rewarded_closed)
	if _plugin.has_method("initialize"):
		_plugin.call("initialize")
	else:
		initialized.emit()

func request_consent() -> void:
	if _plugin == null:
		consent_ready.emit(false)
		return
	if _plugin.has_method("request_consent_info_update"):
		_plugin.call("request_consent_info_update")
	else:
		consent_ready.emit(true)

func show_privacy_options() -> void:
	if _plugin != null and _plugin.has_method("show_privacy_options_form"):
		_plugin.call("show_privacy_options_form")

func load_interstitial(unit_id : String) -> void:
	if _plugin == null or unit_id.is_empty():
		interstitial_failed.emit("AdMob unavailable or empty unit_id")
		return
	if _plugin.has_method("load_interstitial"):
		_plugin.call("load_interstitial", unit_id)

func show_interstitial() -> void:
	if _plugin != null and _plugin.has_method("show_interstitial"):
		_plugin.call("show_interstitial")
	else:
		interstitial_closed.emit()

func load_rewarded(unit_id : String) -> void:
	if _plugin == null or unit_id.is_empty():
		rewarded_failed.emit("AdMob unavailable or empty unit_id")
		return
	if _plugin.has_method("load_rewarded"):
		_plugin.call("load_rewarded", unit_id)

func show_rewarded() -> void:
	if _plugin != null and _plugin.has_method("show_rewarded"):
		_plugin.call("show_rewarded")
	else:
		rewarded_closed.emit()

func _connect_signal(sig_name : StringName, target : Callable) -> void:
	if _plugin != null and _plugin.has_signal(sig_name) and not _plugin.is_connected(sig_name, target):
		_plugin.connect(sig_name, target)

func _on_plugin_initialized() -> void:
	initialized.emit()

func _on_plugin_consent_updated(can_request_ads : bool) -> void:
	consent_ready.emit(can_request_ads)

func _on_interstitial_loaded() -> void:
	interstitial_loaded.emit()

func _on_interstitial_failed(err : String = "") -> void:
	interstitial_failed.emit(err)

func _on_interstitial_closed() -> void:
	interstitial_closed.emit()

func _on_rewarded_loaded() -> void:
	rewarded_loaded.emit()

func _on_rewarded_failed(err : String = "") -> void:
	rewarded_failed.emit(err)

func _on_rewarded_earned(reward_type : String = "coins", amount : int = 1) -> void:
	rewarded_earned.emit(reward_type, amount)

func _on_rewarded_closed() -> void:
	rewarded_closed.emit()
