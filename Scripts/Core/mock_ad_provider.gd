extends AdProvider

class_name MockAdProvider

func is_available() -> bool:
	return OS.is_debug_build()

func initialize() -> void:
	initialized.emit()

func request_consent() -> void:
	consent_ready.emit(true)

func load_interstitial(_unit_id : String) -> void:
	interstitial_loaded.emit()

func show_interstitial() -> void:
	interstitial_closed.emit()

func load_rewarded(_unit_id : String) -> void:
	rewarded_loaded.emit()

func show_rewarded() -> void:
	rewarded_earned.emit("coins", 1)
	rewarded_closed.emit()
