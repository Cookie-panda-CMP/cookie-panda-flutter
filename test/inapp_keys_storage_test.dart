import 'package:cookie_panda/src/inapp_keys.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_android/shared_preferences_android.dart';

void main() {
  // Regression guard for the Android IABTCF_* storage location. With the
  // default DataStore backend the keys land in
  // files/datastore/FlutterSharedPreferences.preferences_pb, which no ad SDK
  // reads: Google Mobile Ads / AppLovin / the IAB in-app spec all read
  // PreferenceManager.getDefaultSharedPreferences()
  // (shared_prefs/<package>_preferences.xml). Verified broken on a Pixel 9 Pro
  // emulator before the fix.
  group('iabPrefsOptions', () {
    test('Android forces the legacy SharedPreferences backend', () {
      final options = iabPrefsOptions(platform: TargetPlatform.android);
      expect(options, isA<SharedPreferencesAsyncAndroidOptions>());
      final android = options as SharedPreferencesAsyncAndroidOptions;
      expect(
        android.backend,
        SharedPreferencesAndroidBackendLibrary.SharedPreferences,
      );
      // A null store options / file name selects
      // PreferenceManager.getDefaultSharedPreferences on the native side —
      // naming a file here would make the keys invisible to ad SDKs again.
      expect(android.originalSharedPreferencesOptions, isNull);
    });

    test('other platforms keep the plugin default (NSUserDefaults on iOS)', () {
      for (final platform in [
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
        TargetPlatform.fuchsia,
      ]) {
        final options = iabPrefsOptions(platform: platform);
        expect(
          options,
          isNot(isA<SharedPreferencesAsyncAndroidOptions>()),
          reason: '$platform must not get Android options',
        );
        expect(
          options.runtimeType,
          SharedPreferencesOptions,
          reason: '$platform must use the plugin default',
        );
      }
    });
  });
}
