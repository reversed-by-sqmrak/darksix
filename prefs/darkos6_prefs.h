/* preference bundle types, kept in sync with the entry plist class names */

#ifndef DARKOS6_PREFS_H
#define DARKOS6_PREFS_H

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "PSCompat.h"

#define DARKOS6_DOMAIN @"com.example.darkos6"
#define DARKOS6_SETTINGS_PATH @"/var/mobile/Library/Preferences/com.example.darkos6.plist"
#define DARKOS6_CHANGED_NOTIFICATION @"com.example.darkos6/settingschanged"

#define DARKOS6_KEY_ENABLED @"Enabled"
#define DARKOS6_KEY_AUTO_MODE @"AutoMode"
#define DARKOS6_KEY_AUTO_START @"AutoStartMinutes"
#define DARKOS6_KEY_AUTO_END @"AutoEndMinutes"
#define DARKOS6_KEY_INTENSITY @"Intensity"
#define DARKOS6_KEY_ICON_TINT @"IconTint"
#define DARKOS6_KEY_ICON_TINT_INTENSITY @"IconTintIntensity"
#define DARKOS6_KEY_HIDE_LABELS @"HideLabels"
#define DARKOS6_KEY_APP_ENABLED_PREFIX @"AppEnabled_"

#define DARKOS6_KEY_VERSION @"VersionLabel"
#define DARKOS6_KEY_DEVELOPER @"DeveloperLabel"
#define DARKOS6_KEY_COPYRIGHT @"CopyrightLabel"
#define DARKOS6_KEY_LICENSE @"LicenseLabel"

NSDictionary *DarkOS6PreferencesRead(void);
void DarkOS6PreferencesWrite(NSString *key, id value);

NSString *DarkOS6LicenseText(void);
void killall_springboard(void);

@interface DarkOS6PrefsListController : PSListController
- (id)enabledValue:(PSSpecifier *)specifier;
- (void)setEnabledValue:(id)value specifier:(PSSpecifier *)specifier;
- (id)autoModeValue:(PSSpecifier *)specifier;
- (void)setAutoModeValue:(id)value specifier:(PSSpecifier *)specifier;
- (id)iconTintValue:(PSSpecifier *)specifier;
- (void)setIconTintValue:(id)value specifier:(PSSpecifier *)specifier;
- (id)hideLabelsValue:(PSSpecifier *)specifier;
- (void)setHideLabelsValue:(id)value specifier:(PSSpecifier *)specifier;
- (id)iconTintIntensityValue:(PSSpecifier *)specifier;
- (void)setIconTintIntensityValue:(id)value specifier:(PSSpecifier *)specifier;
- (id)intensityValue:(PSSpecifier *)specifier;
- (void)setIntensityValue:(id)value specifier:(PSSpecifier *)specifier;
- (void)respringTapped:(PSSpecifier *)specifier;
@end

@interface DarkOS6ScheduleController : PSListController {
    UIDatePicker *_datePicker;
    BOOL _editingEnd;
    PSSpecifier *_startSpec;
    PSSpecifier *_endSpec;
}
- (id)editingTarget:(PSSpecifier *)specifier;
- (void)setEditingTarget:(id)value specifier:(PSSpecifier *)specifier;
- (void)selectStartRow:(PSSpecifier *)specifier;
- (void)selectEndRow:(PSSpecifier *)specifier;
- (void)pickerChanged:(UIDatePicker *)picker;
@end

@interface DarkOS6AppsListController : PSListController
- (id)isAppEnabled:(PSSpecifier *)specifier;
- (void)setAppEnabled:(id)value specifier:(PSSpecifier *)specifier;
@end

@interface DarkOS6CreditsController : PSListController
- (PSSpecifier *)creditItemWithTitle:(NSString *)title role:(NSString *)role url:(NSString *)url;
- (id)creditRoleForSpecifier:(PSSpecifier *)specifier;
- (void)openCreditLink:(PSSpecifier *)specifier;
@end

@interface DarkOS6LicenseController : PSListController
- (id)licenseValueForSpecifier:(PSSpecifier *)specifier;
- (void)openChannelLink:(PSSpecifier *)specifier;
@end

#endif
