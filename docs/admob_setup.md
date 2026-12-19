# AdMob Activation Checklist

The GDScript backend for **Interstitial + Rewarded** ads is already wired in and **disabled by default** (`AdConfig.ADS_ENABLED = false`). No AdMob SDK, `INTERNET` permission, or `AD_ID` permission is bundled until you follow these steps.

## 1. Install the Android AdMob Plugin
1. Download the Godot 4 Android AdMob plugin from Poing Studios (`poing-godot-admob`, matching Godot 4.8).
2. Extract the Android plugin files into `addons/admob/` and enable the plugin in **Project → Project Settings → Plugins**.
3. Verify the singleton name matches `AdMobProvider.PLUGIN_NAME` (`"PoingGodotAdMob"`), and adjust signal/method names in [admob_provider.gd](../Scripts/Core/admob_provider.gd) if your plugin version differs.

## 2. Android Manifest & Permissions
1. In `export_presets.cfg`, set:
   - `permissions/internet=true`
   - `permissions/access_network_state=true`
2. Add your AdMob **App ID** inside `<application>` in `android/build/AndroidManifest.xml`:
   ```xml
   <meta-data
       android:name="com.google.android.gms.ads.APPLICATION_ID"
       android:value="ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY"/>
   ```
3. Ensure your `app-ads.txt` is hosted on your GitHub Pages domain if required by AdMob.

## 3. Configure Ad Unit IDs & Enable
In [ad_config.gd](../Scripts/Core/ad_config.gd):
1. Set `PROD_INTERSTITIAL_ID` and `PROD_REWARDED_ID` to your production AdMob unit IDs.
2. Keep `USE_TEST_ADS_IN_DEBUG = true` so debug builds always use Google's official test IDs.
3. Flip `ADS_ENABLED = true`.

### Optional Future Placements
Already defined in `AdConfig.RewardPlacement`:
- `DOUBLE_MATCH_COINS` — **wired** on `EndScreen` (shows automatically when a rewarded ad is ready).
- `EXTRA_LIFE` — hook into lose-life / revive flow.
- `FREE_STREAK_FREEZE` — hook into `DailyHub` (`ProgressionManager.add_streak_freeze(1)`).
- `SHOP_BONUS_COINS` — hook into `ShopMenu` (`ProgressionManager.add_coins(AdConfig.SHOP_BONUS_COINS_AMOUNT)`).

## 4. Privacy Policy & Google Play Console
Before uploading a build with `ADS_ENABLED = true`:
1. Update `docs/privacy-policy.html` to disclose Google AdMob / Advertising ID usage and link Google's privacy policy.
2. Update `store/playstore_listing.md` (remove "zero ads" / "100% offline" claims).
3. In Google Play Console:
   - Declare **Contains ads = Yes**.
   - Complete **Advertising ID** declaration.
   - Update the **Data safety** form for AdMob (Device or other IDs, Approximate location, App interactions, Diagnostics).
4. Consider wiring a **Privacy Settings** button in `SettingsMenu` calling `AdManager.show_privacy_options()` for EEA/UK users.
