// darkos6 shared state and helpers
// one settings snapshot, one palette, one process identity per loaded dylib

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "darkos6_schedule.h"

// the package domain and the darwin name posted after every save
#define DARKOS6_DOMAIN @"com.example.darkos6"
#define DARKOS6_SETTINGS_PATH @"/var/mobile/Library/Preferences/com.example.darkos6.plist"
#define DARKOS6_CHANGED_NOTIFICATION @"com.example.darkos6/settingschanged"

// settings keys
#define DARKOS6_KEY_ENABLED @"Enabled"
#define DARKOS6_KEY_AUTO_MODE @"AutoMode"
#define DARKOS6_KEY_AUTO_START @"AutoStartMinutes"
#define DARKOS6_KEY_AUTO_END @"AutoEndMinutes"
#define DARKOS6_KEY_INTENSITY @"Intensity"
#define DARKOS6_KEY_ICON_TINT @"IconTint"
#define DARKOS6_KEY_ICON_TINT_INTENSITY @"IconTintIntensity"
#define DARKOS6_KEY_HIDE_LABELS @"HideLabels"
#define DARKOS6_KEY_APP_ENABLED_PREFIX @"AppEnabled_"

// auto mode values stored in AutoMode
enum {
    DarkOS6AutoModeOff = 0,
    DarkOS6AutoModeSchedule = 1,
    DarkOS6AutoModeLock = 2
};

// process identity is fixed at load, the same way the original kept byte flags
extern BOOL darkos6_is_springboard;
extern BOOL darkos6_is_preferences;
extern BOOL darkos6_is_safari;
extern BOOL darkos6_is_calendar;
extern BOOL darkos6_is_addressbook;
extern BOOL darkos6_is_notes;
extern BOOL darkos6_is_reminders;
extern BOOL darkos6_is_web_apps;
extern BOOL darkos6_is_music;
extern BOOL darkos6_is_clock;
extern BOOL darkos6_is_cydia;
extern BOOL darkos6_is_weather;
extern BOOL darkos6_is_messages;
extern BOOL darkos6_is_phone;
extern BOOL darkos6_is_voicememos;
extern BOOL darkos6_is_stocks;
extern BOOL darkos6_is_photos;
extern BOOL darkos6_is_camera;
extern BOOL darkos6_is_passbook;
extern BOOL darkos6_is_game_center;

// resolves the per-process flags, returns NO when the tweak must stay unloaded here
BOOL darkos6_process_detect(void);

// settings lifecycle. load reads the plist, swaps the palette and bumps the generation
void darkos6_settings_load(void);
void darkos6_settings_install_observers(void);
void darkos6_settings_set_refresh_handler(void (*handler)(void));
unsigned darkos6_settings_generation(void);

// gates used by every hook
BOOL darkos6_theme_enabled(void);
BOOL darkos6_globally_enabled(void);
BOOL darkos6_auto_active(void);
BOOL darkos6_schedule_is_active(void);
BOOL darkos6_app_enabled(NSString *bundle_identifier);
BOOL darkos6_is_terminal_name(NSString *name);

// raw settings values
NSInteger darkos6_auto_mode(void);
NSInteger darkos6_auto_start_minutes(void);
NSInteger darkos6_auto_end_minutes(void);
CGFloat darkos6_intensity(void);
BOOL darkos6_icon_tint_enabled(void);
CGFloat darkos6_icon_tint_intensity(void);
BOOL darkos6_hide_labels(void);

// palette built from the intensity slider
UIColor *darkos6_color_panel(void);
UIColor *darkos6_color_panel_alt(void);
UIColor *darkos6_color_panel_deep(void);
UIColor *darkos6_color_panel_highlight(void);
UIColor *darkos6_color_text_primary(void);
UIColor *darkos6_color_text_secondary(void);
UIColor *darkos6_color_text_tertiary(void);
UIColor *darkos6_color_text_on_panel(void);
UIColor *darkos6_color_accent(void);
UIColor *darkos6_color_shadow(void);

