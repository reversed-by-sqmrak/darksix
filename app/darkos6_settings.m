// settings snapshot shared by every hook
// the tweak reads the plist file the preference bundle writes, not a second defaults domain

#import "darkos6.h"
#import "darkos6_schedule.h"
#import "darkos6_image.h"

static BOOL g_globally_enabled;
static BOOL g_app_enabled = YES;
static BOOL g_auto_active;
static BOOL g_lock_state;
static BOOL g_icon_tint;
static BOOL g_hide_labels;
static NSInteger g_auto_mode;
static NSInteger g_auto_start = 1200;
static NSInteger g_auto_end = 420;
static CGFloat g_intensity = 0.7;
static CGFloat g_icon_tint_intensity = 0.55;
static unsigned g_generation;

static UIColor *g_panel;
static UIColor *g_panel_alt;
static UIColor *g_panel_deep;
static UIColor *g_panel_highlight;
static UIColor *g_text_primary;
static UIColor *g_text_secondary;
static UIColor *g_text_tertiary;
static UIColor *g_text_on_panel;
static UIColor *g_accent;
static UIColor *g_shadow;

static void (*g_refresh_handler)(void);

static NSInteger integer_value(NSDictionary *settings, NSString *key, NSInteger fallback)
{
    id value = [settings objectForKey:key];
    if (value == nil || ![value respondsToSelector:@selector(integerValue)])
        return fallback;
    return [value integerValue];
}

static BOOL bool_value(NSDictionary *settings, NSString *key, BOOL fallback)
{
    id value = [settings objectForKey:key];
    if (value == nil || ![value respondsToSelector:@selector(boolValue)])
        return fallback;
    return [value boolValue];
}

static CGFloat float_value(NSDictionary *settings, NSString *key, CGFloat fallback)
{
    id value = [settings objectForKey:key];
    if (value == nil || ![value respondsToSelector:@selector(floatValue)])
        return fallback;
    return [value floatValue];
}

static CGFloat clamp_unit(CGFloat value)
{
    if (value < 0)
        return 0;
    if (value > 1)
        return 1;
    return value;
}

// NSCalendarUnitHour | NSCalendarUnitMinute
static int current_minute_of_day(void)
{
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *now = [NSDate date];
    NSDateComponents *components = [calendar components:(NSHourCalendarUnit | NSMinuteCalendarUnit) fromDate:now];
    NSInteger minute = [components minute];
    NSInteger hour = [components hour];
    return (int)(hour * 60 + minute);
}

BOOL darkos6_app_enabled(NSString *bundle_identifier)
{
    if (bundle_identifier == nil || [bundle_identifier length] == 0)
        return YES;
    if (darkos6_is_terminal_name(bundle_identifier))
        return NO;
    if ([bundle_identifier isEqualToString:@"com.apple.springboard"]
        || [bundle_identifier isEqualToString:@"com.apple.Preferences"])
        return YES;

    return g_app_enabled;
}

static BOOL app_enabled_from_settings(NSDictionary *settings, NSString *bundle_identifier)
{
    if (bundle_identifier == nil || [bundle_identifier length] == 0)
        return YES;
    if (darkos6_is_terminal_name(bundle_identifier))
        return NO;
    if ([bundle_identifier isEqualToString:@"com.apple.springboard"]
        || [bundle_identifier isEqualToString:@"com.apple.Preferences"])
        return YES;

    NSString *key = [DARKOS6_KEY_APP_ENABLED_PREFIX stringByAppendingString:bundle_identifier];
    id value = [settings objectForKey:key];
    if (value != nil && [value respondsToSelector:@selector(boolValue)])
        return [value boolValue];
    return YES;
}

void darkos6_settings_set_refresh_handler(void (*handler)(void))
{
    g_refresh_handler = handler;
}

unsigned darkos6_settings_generation(void)
{
    return g_generation;
}

BOOL darkos6_globally_enabled(void)
{
    return g_globally_enabled;
}

BOOL darkos6_auto_active(void)
{
    return g_auto_active;
}

BOOL darkos6_schedule_is_active(void)
{
    return darkos6_schedule_contains(current_minute_of_day(), (int)g_auto_start, (int)g_auto_end);
}

BOOL darkos6_theme_enabled(void)
{
    if (!g_app_enabled || !g_globally_enabled)
        return NO;

    switch (g_auto_mode) {
    case DarkOS6AutoModeSchedule:
        return g_auto_active;
    case DarkOS6AutoModeLock:
        return g_lock_state;
    default:
        return YES;
    }
}

NSInteger darkos6_auto_mode(void)
{
    return g_auto_mode;
}

NSInteger darkos6_auto_start_minutes(void)
{
    return g_auto_start;
}

NSInteger darkos6_auto_end_minutes(void)
{
    return g_auto_end;
}

CGFloat darkos6_intensity(void)
{
    return g_intensity;
}

BOOL darkos6_icon_tint_enabled(void)
{
    return g_icon_tint;
}

CGFloat darkos6_icon_tint_intensity(void)
{
    return g_icon_tint_intensity;
}

BOOL darkos6_hide_labels(void)
{
    return g_hide_labels;
}

static UIColor *make_color(CGFloat red, CGFloat green, CGFloat blue)
{
    return [UIColor colorWithRed:red green:green blue:blue alpha:1];
}

static void replace_color(UIColor **slot, UIColor *color)
{
    UIColor *old = *slot;
    *slot = [color retain];
    [old release];
}

static void make_fixed_colors(void)
{
    if (g_text_primary != nil)
        return;
    g_text_primary = [make_color(0.94f, 0.94f, 0.96f) retain];
    g_text_secondary = [make_color(0.68f, 0.75f, 0.88f) retain];
    g_text_tertiary = [make_color(0.58f, 0.58f, 0.63f) retain];
    // the original had no separate light text slot, primary is the same colour
    g_text_on_panel = [make_color(0.94f, 0.94f, 0.96f) retain];
    g_accent = [make_color(0.35f, 0.60f, 0.95f) retain];
    g_shadow = [make_color(0.03f, 0.04f, 0.07f) retain];
}

static void build_palette(void)
{
    // the intensity slider moves the panel base from graphite to nearly black
    CGFloat base = 0.23f - 0.17f * g_intensity;
    CGFloat alt = base + 0.055f;
    CGFloat deep = base + 0.145f;

    make_fixed_colors();
    replace_color(&g_panel, make_color(base, base, base + 0.02f));
    replace_color(&g_panel_alt, make_color(alt, alt, alt + 0.02f));
    replace_color(&g_panel_deep, make_color(deep, deep, deep + 0.02f));
    // the original built a second object with the same components for the
    // darkest surface, so both slots stay available to the hooks
    replace_color(&g_panel_highlight, make_color(deep, deep, deep + 0.02f));
}

void darkos6_settings_load(void)
{
    NSDictionary *settings = [NSDictionary dictionaryWithContentsOfFile:DARKOS6_SETTINGS_PATH];

    g_globally_enabled = bool_value(settings, DARKOS6_KEY_ENABLED, NO);
    g_auto_mode = integer_value(settings, DARKOS6_KEY_AUTO_MODE, DarkOS6AutoModeOff);
    g_auto_start = integer_value(settings, DARKOS6_KEY_AUTO_START, 1200);
    g_auto_end = integer_value(settings, DARKOS6_KEY_AUTO_END, 420);
    g_intensity = clamp_unit(float_value(settings, DARKOS6_KEY_INTENSITY, 0.7f));
    g_icon_tint = bool_value(settings, DARKOS6_KEY_ICON_TINT, NO);
    g_icon_tint_intensity = clamp_unit(float_value(settings, DARKOS6_KEY_ICON_TINT_INTENSITY, 0.55f));
    g_hide_labels = bool_value(settings, DARKOS6_KEY_HIDE_LABELS, NO);

    g_app_enabled = app_enabled_from_settings(settings, [[NSBundle mainBundle] bundleIdentifier]);

    if (g_auto_mode == DarkOS6AutoModeSchedule)
        g_auto_active = darkos6_schedule_is_active();
    else
        g_auto_active = g_globally_enabled;

    build_palette();
    g_generation++;
    dk6_image_generation_bump();
}

UIColor *darkos6_color_panel(void) { return g_panel; }
UIColor *darkos6_color_panel_alt(void) { return g_panel_alt; }
UIColor *darkos6_color_panel_deep(void) { return g_panel_deep; }
UIColor *darkos6_color_panel_highlight(void) { return g_panel_highlight; }
UIColor *darkos6_color_text_primary(void) { return g_text_primary; }
UIColor *darkos6_color_text_secondary(void) { return g_text_secondary; }
UIColor *darkos6_color_text_tertiary(void) { return g_text_tertiary; }
UIColor *darkos6_color_text_on_panel(void) { return g_text_on_panel; }
UIColor *darkos6_color_accent(void) { return g_accent; }
UIColor *darkos6_color_shadow(void) { return g_shadow; }

static void settings_changed(CFNotificationCenterRef center, void *observer, CFStringRef name,
                             const void *object, CFDictionaryRef user_info)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];

    // only springboard recomputes the schedule verdict on a settings change,
    // the other processes keep the one they loaded until they are restarted
    BOOL previous_auto = g_auto_active;
    darkos6_settings_load();
    if (!darkos6_is_springboard)
        g_auto_active = previous_auto;

    if (g_refresh_handler != NULL)
        dispatch_async(dispatch_get_main_queue(), ^{ g_refresh_handler(); });
    [pool drain];
}

static void lock_state_changed(CFNotificationCenterRef center, void *observer, CFStringRef name,
                               const void *object, CFDictionaryRef user_info)
{
    NSString *notification = (NSString *)name;
    if ([notification isEqualToString:@"com.apple.springboard.lockcomplete"])
        g_lock_state = YES;
    else if ([notification isEqualToString:@"com.apple.springboard.unlock"])
        g_lock_state = NO;

}

void darkos6_settings_install_observers(void)
{
    CFNotificationCenterRef center = CFNotificationCenterGetDarwinNotifyCenter();
    CFNotificationCenterAddObserver(center, NULL, settings_changed,
                                   (CFStringRef)DARKOS6_CHANGED_NOTIFICATION, NULL,
                                   CFNotificationSuspensionBehaviorCoalesce);
    CFNotificationCenterAddObserver(center, NULL, lock_state_changed,
                                   CFSTR("com.apple.springboard.lockcomplete"), NULL,
                                   CFNotificationSuspensionBehaviorCoalesce);
    CFNotificationCenterAddObserver(center, NULL, lock_state_changed,
                                   CFSTR("com.apple.springboard.unlock"), NULL,
                                   CFNotificationSuspensionBehaviorCoalesce);
}
