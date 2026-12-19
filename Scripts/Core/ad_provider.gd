extends RefCounted

class_name AdProvider

@warning_ignore_start("unused_signal")
signal initialized
signal consent_ready(can_request_ads : bool)
signal interstitial_loaded
signal interstitial_failed(err : String)
signal interstitial_closed
signal rewarded_loaded
signal rewarded_failed(err : String)
signal rewarded_earned(reward_type : String, amount : int)
signal rewarded_closed
@warning_ignore_restore("unused_signal")

func is_available() -> bool:
	return false

func initialize() -> void:
	pass

func request_consent() -> void:
	pass

func show_privacy_options() -> void:
	pass

func load_interstitial(_unit_id : String) -> void:
	pass

func show_interstitial() -> void:
	pass

func load_rewarded(_unit_id : String) -> void:
	pass

func show_rewarded() -> void:
	pass
