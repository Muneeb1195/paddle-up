extends Node

class_name AdManagerApi

signal ad_opened
signal ad_closed
signal rewarded_availability_changed(ready : bool)

@onready var audio_manager : Audio = AudioManager
@onready var progression_manager : ProgressionManagerApi = ProgressionManager

var _provider : AdProvider = AdProvider.new()
var _mock_mode : bool = false
var _consent_granted : bool = false
var _interstitial_loaded : bool = false
var _rewarded_loaded : bool = false
var _ad_showing : bool = false
var _matches_this_session : int = 0
var _matches_since_interstitial : int = 0
var _last_interstitial_sec : float = -9999.0
var _interstitial_retry_sec : float = AdConfig.RETRY_BACKOFF_INITIAL_SEC
var _rewarded_retry_sec : float = AdConfig.RETRY_BACKOFF_INITIAL_SEC

var _pending_interstitial_cb : Callable = Callable()
var _pending_reward_cb : Callable = Callable()
var _pending_reward_closed_cb : Callable = Callable()
var _reward_earned_for_current : bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AdConfig.ADS_ENABLED:
		_init_provider(AdMobProvider.new())
	else:
		_provider = AdProvider.new()

func set_mock_mode(enabled : bool) -> void:
	if not OS.is_debug_build():
		return
	_mock_mode = enabled
	_consent_granted = false
	_interstitial_loaded = false
	_rewarded_loaded = false
	_ad_showing = false
	_matches_this_session = 0
	_matches_since_interstitial = 0
	_last_interstitial_sec = -9999.0
	_interstitial_retry_sec = AdConfig.RETRY_BACKOFF_INITIAL_SEC
	_rewarded_retry_sec = AdConfig.RETRY_BACKOFF_INITIAL_SEC
	if enabled:
		_init_provider(MockAdProvider.new())
	else:
		_provider = AdProvider.new()
		rewarded_availability_changed.emit(false)

func _init_provider(provider : AdProvider) -> void:
	_provider = provider
	if not _provider.is_available():
		return
	_provider.initialized.connect(_on_provider_initialized)
	_provider.consent_ready.connect(_on_consent_ready)
	_provider.interstitial_loaded.connect(_on_interstitial_loaded)
	_provider.interstitial_failed.connect(_on_interstitial_failed)
	_provider.interstitial_closed.connect(_on_interstitial_closed)
	_provider.rewarded_loaded.connect(_on_rewarded_loaded)
	_provider.rewarded_failed.connect(_on_rewarded_failed)
	_provider.rewarded_earned.connect(_on_rewarded_earned)
	_provider.rewarded_closed.connect(_on_rewarded_closed)
	_provider.initialize()

func is_enabled() -> bool:
	return (AdConfig.ADS_ENABLED or _mock_mode) and _provider != null and _provider.is_available()

func is_ad_free() -> bool:
	return progression_manager != null and progression_manager.is_ads_removed()

func record_match_completed() -> void:
	_matches_this_session += 1
	_matches_since_interstitial += 1

func can_show_interstitial() -> bool:
	if not is_enabled() or is_ad_free() or _ad_showing:
		return false
	if not _consent_granted or not _interstitial_loaded:
		return false
	if _matches_this_session <= AdConfig.INTERSTITIAL_GRACE_MATCHES:
		return false
	if _matches_since_interstitial < AdConfig.INTERSTITIAL_EVERY_N_MATCHES:
		return false
	var now_sec : float = float(Time.get_ticks_msec()) / 1000.0
	return (now_sec - _last_interstitial_sec) >= AdConfig.INTERSTITIAL_MIN_INTERVAL_SEC

func try_show_interstitial(on_finished : Callable = Callable()) -> bool:
	if not can_show_interstitial():
		if on_finished.is_valid():
			on_finished.call()
		return false
	_ad_showing = true
	_interstitial_loaded = false
	_pending_interstitial_cb = on_finished
	if audio_manager != null:
		audio_manager.set_ad_muted(true)
	ad_opened.emit()
	_provider.show_interstitial()
	return true

func is_rewarded_ready() -> bool:
	return is_enabled() and _consent_granted and _rewarded_loaded and not _ad_showing

func show_rewarded(_placement : AdConfig.RewardPlacement, on_reward : Callable, on_closed : Callable = Callable()) -> bool:
	if not is_rewarded_ready():
		return false
	_ad_showing = true
	_rewarded_loaded = false
	_reward_earned_for_current = false
	_pending_reward_cb = on_reward
	_pending_reward_closed_cb = on_closed
	rewarded_availability_changed.emit(false)
	if audio_manager != null:
		audio_manager.set_ad_muted(true)
	ad_opened.emit()
	_provider.show_rewarded()
	return true

func show_privacy_options() -> void:
	if is_enabled():
		_provider.show_privacy_options()

func _preload_interstitial() -> void:
	if not is_enabled() or not _consent_granted or is_ad_free():
		return
	var unit_id : String = AdConfig.get_unit_id(AdConfig.AdType.INTERSTITIAL)
	if not unit_id.is_empty():
		_provider.load_interstitial(unit_id)

func _preload_rewarded() -> void:
	if not is_enabled() or not _consent_granted:
		return
	var unit_id : String = AdConfig.get_unit_id(AdConfig.AdType.REWARDED)
	if not unit_id.is_empty():
		_provider.load_rewarded(unit_id)

func _on_provider_initialized() -> void:
	_provider.request_consent()

func _on_consent_ready(can_request_ads : bool) -> void:
	_consent_granted = can_request_ads
	if can_request_ads:
		_preload_interstitial()
		_preload_rewarded()

func _on_interstitial_loaded() -> void:
	_interstitial_loaded = true
	_interstitial_retry_sec = AdConfig.RETRY_BACKOFF_INITIAL_SEC

func _on_interstitial_failed(_err : String) -> void:
	_interstitial_loaded = false
	if not is_inside_tree():
		return
	var delay : float = _interstitial_retry_sec
	_interstitial_retry_sec = minf(_interstitial_retry_sec * 2.0, AdConfig.RETRY_BACKOFF_MAX_SEC)
	var timer : SceneTreeTimer = get_tree().create_timer(delay)
	timer.timeout.connect(_preload_interstitial)

func _on_interstitial_closed() -> void:
	if audio_manager != null:
		audio_manager.set_ad_muted(false)
	_ad_showing = false
	_last_interstitial_sec = float(Time.get_ticks_msec()) / 1000.0
	_matches_since_interstitial = 0
	var cb : Callable = _pending_interstitial_cb
	_pending_interstitial_cb = Callable()
	ad_closed.emit()
	if cb.is_valid():
		cb.call()
	_preload_interstitial()

func _on_rewarded_loaded() -> void:
	_rewarded_loaded = true
	_rewarded_retry_sec = AdConfig.RETRY_BACKOFF_INITIAL_SEC
	rewarded_availability_changed.emit(true)

func _on_rewarded_failed(_err : String) -> void:
	_rewarded_loaded = false
	rewarded_availability_changed.emit(false)
	if not is_inside_tree():
		return
	var delay : float = _rewarded_retry_sec
	_rewarded_retry_sec = minf(_rewarded_retry_sec * 2.0, AdConfig.RETRY_BACKOFF_MAX_SEC)
	var timer : SceneTreeTimer = get_tree().create_timer(delay)
	timer.timeout.connect(_preload_rewarded)

func _on_rewarded_earned(_reward_type : String, _amount : int) -> void:
	_reward_earned_for_current = true

func _on_rewarded_closed() -> void:
	if audio_manager != null:
		audio_manager.set_ad_muted(false)
	_ad_showing = false
	var earned : bool = _reward_earned_for_current
	_reward_earned_for_current = false
	var reward_cb : Callable = _pending_reward_cb
	var closed_cb : Callable = _pending_reward_closed_cb
	_pending_reward_cb = Callable()
	_pending_reward_closed_cb = Callable()
	ad_closed.emit()
	if earned and reward_cb.is_valid():
		reward_cb.call()
	if closed_cb.is_valid():
		closed_cb.call()
	_preload_rewarded()
