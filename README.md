# darkos6

a dark appearance for jailbroken ios 6.0 to 6.1.6, armv7, package `com.example.darkos6` 1.0.1.
it themes system and third-party interfaces, tints springboard icons and folders, and can
follow a day and night schedule.

```bash
make test
make deb DARKOS6_THEOS=/path/to/theos DARKOS6_SDK=/path/to/ios6.1-sdk
```

`DARKOS6_SDK` must point at a complete ios 6.1 sdk: the ones that carry `usr/include` and the
private framework headers. `DARKOS6_CLANG` and `DARKOS6_LDID` override the compiler and signer.
output: `build/com.example.darkos6_1.0.1_iphoneos-arm.deb`.

installation needs MobileSubstrate. PreferenceLoader adds the settings pane and is only
recommended, the tweak runs without it.

## layout

- `app/`: the injected library, one file per hook cluster
- `core/`: the schedule arithmetic, built and tested on the host
- `prefs/`: the preference bundle and the minimal Preferences declarations it needs
- `packaging/`: the package control files and the MobileSubstrate filter
- `resources/`: the settings icons
- `tests/`: the host tests and the hook table

`app/darkos6_settings.m` holds the settings snapshot and the palette derived from the intensity
slider. `app/darkos6_process.m` decides which application the library is running in; it resolves
the identity once at load. `app/darkos6_engine.m` holds the shared decisions that several
clusters need.

## behavior

settings live in `/var/mobile/Library/Preferences/com.example.darkos6.plist`, domain
`com.example.darkos6`. the preference bundle writes both the file and the domain, then posts
`com.example.darkos6/settingschanged` on the darwin notification center. the library reloads the
snapshot and re-applies the theme to the windows.

| key | meaning | default |
|---|---|---|
| `Enabled` | master switch | off |
| `AutoMode` | 0 off, 1 by time, 2 by lock events | 0 |
| `AutoStartMinutes` | start of the active window, minutes of the day | 1200 |
| `AutoEndMinutes` | end of the active window, minutes of the day | 420 |
| `Intensity` | theme depth, 0 graphite to 1 black | 0.7 |
| `IconTint` | tint home screen icons | off |
| `IconTintIntensity` | icon darkness | 0.55 |
| `HideLabels` | hide icon names | off |
| `AppEnabled_<bundle id>` | per-app switch | on |

the respring button is separate from the switches. terminal applications are excluded from
theming automatically. passbook is excluded unless its per-app switch is on. springboard and
settings always follow the master switch.

equal start and end minutes mean the whole day is active. the window may cross midnight, and the
end minute is exclusive. while the package is in the by-time mode, springboard re-checks the
window every 15 seconds and resprings when it crosses a boundary. the lock mode follows the
springboard lock and unlock notifications: the theme is on while the device is locked.

## hooks

`tests/hooks.tsv` lists all 412 method hooks by class and selector. `scripts/check_hooks.py`
compares the source registration against it, so a missing or extra hook fails the check.

the settings pane shows `reversed by sqmrak :3` in its banner row and about footer. the settings
entry added to the stock settings root carries the same credit in its banner row.
