class_name AdConfig

const ADS_ENABLED : bool = false
const USE_TEST_ADS_IN_DEBUG : bool = true

enum AdType {
	INTERSTITIAL,
	REWARDED,
}

enum RewardPlacement {
	DOUBLE_MATCH_COINS,
	EXTRA_LIFE,
	FREE_STREAK_FREEZE,
	SHOP_BONUS_COINS,
}

# Official Google Android test Ad Unit IDs (safe for development).
const TEST_INTERSTITIAL_ID : String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID : String = "ca-app-pub-3940256099942544/5224354917"

# Populate these before flipping ADS_ENABLED = true for production.
const PROD_INTERSTITIAL_ID : String = ""
const PROD_REWARDED_ID : String = ""

# Interstitial pacing & frequency capping.
const INTERSTITIAL_GRACE_MATCHES : int = 2
const INTERSTITIAL_EVERY_N_MATCHES : int = 3
const INTERSTITIAL_MIN_INTERVAL_SEC : float = 120.0

# Exponential retry backoff on failed ad loads.
const RETRY_BACKOFF_INITIAL_SEC : float = 4.0
const RETRY_BACKOFF_MAX_SEC : float = 120.0

const SHOP_BONUS_COINS_AMOUNT : int = 25

static func get_unit_id(ad_type : AdType) -> String:
	var use_test : bool = USE_TEST_ADS_IN_DEBUG and OS.is_debug_build()
	match ad_type:
		AdType.INTERSTITIAL:
			return TEST_INTERSTITIAL_ID if use_test else PROD_INTERSTITIAL_ID
		AdType.REWARDED:
			return TEST_REWARDED_ID if use_test else PROD_REWARDED_ID
	return ""
