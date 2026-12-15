// process identity, resolved once at load

#import "darkos6.h"

BOOL darkos6_is_springboard;
BOOL darkos6_is_preferences;
BOOL darkos6_is_safari;
BOOL darkos6_is_calendar;
BOOL darkos6_is_addressbook;
BOOL darkos6_is_notes;
BOOL darkos6_is_reminders;
BOOL darkos6_is_web_apps;
BOOL darkos6_is_music;
BOOL darkos6_is_clock;
BOOL darkos6_is_cydia;
BOOL darkos6_is_weather;
BOOL darkos6_is_messages;
BOOL darkos6_is_phone;
BOOL darkos6_is_voicememos;
BOOL darkos6_is_stocks;
BOOL darkos6_is_photos;
BOOL darkos6_is_camera;
BOOL darkos6_is_passbook;
BOOL darkos6_is_game_center;

BOOL darkos6_is_terminal_name(NSString *name)
{
    if (name == nil || [name length] == 0)
        return NO;

    NSString *lower = [name lowercaseString];
    if (lower == nil)
        return NO;
    return [lower rangeOfString:@"terminal"].location != NSNotFound
        || [lower rangeOfString:@"newterm"].location != NSNotFound
        || [lower rangeOfString:@"mterminal"].location != NSNotFound
        || [lower rangeOfString:@"терминал"].location != NSNotFound;
}

// passbook lives in the shoebox and skipped theming unless the user opts in
static BOOL is_passbook_bundle(NSString *identifier, NSString *process)
{
    if (identifier != nil && [identifier length] != 0) {
        if ([identifier rangeOfString:@"shoebox" options:1].location != NSNotFound
            || [identifier rangeOfString:@"passes" options:1].location != NSNotFound)
            return YES;
    }
    if (process != nil && [process length] != 0) {
        if ([process rangeOfString:@"shoebox" options:1].location != NSNotFound
            || [process rangeOfString:@"passes" options:1].location != NSNotFound)
            return YES;
    }
    return NO;
}

static BOOL app_enabled_value(NSString *identifier)
{
    NSDictionary *settings = [NSDictionary dictionaryWithContentsOfFile:DARKOS6_SETTINGS_PATH];
    id value = [settings objectForKey:[DARKOS6_KEY_APP_ENABLED_PREFIX stringByAppendingString:identifier]];
    if (value == nil || ![value respondsToSelector:@selector(boolValue)])
        return NO;
    return [value boolValue];
}

// returns NO when the tweak must stay unloaded in this process
BOOL darkos6_process_detect(void)
{
    NSString *process = [[NSProcessInfo processInfo] processName];

    if (darkos6_is_terminal_name(process))
        return NO;

    NSBundle *bundle = [NSBundle mainBundle];
    NSString *identifier = [bundle bundleIdentifier];
    if (darkos6_is_terminal_name(identifier))
        return NO;
    if (darkos6_is_terminal_name([bundle bundlePath]))
        return NO;

    NSDictionary *info = [bundle infoDictionary];
    if (darkos6_is_terminal_name([info objectForKey:@"CFBundleName"]))
        return NO;
    if (darkos6_is_terminal_name([info objectForKey:@"CFBundleDisplayName"]))
        return NO;
    if (darkos6_is_terminal_name([info objectForKey:@"CFBundleExecutable"]))
        return NO;

    identifier = [[[NSBundle mainBundle] bundleIdentifier] retain];
    if (identifier == nil || [identifier length] == 0) {
        [identifier release];
        identifier = [@"com.apple.Passbook" retain];
    }

    if (is_passbook_bundle(identifier, process)) {
        darkos6_is_passbook = app_enabled_value(identifier);
        if (!darkos6_is_passbook) {
            [identifier release];
            return NO;
        }
    }

    // the original installed nothing inside game center and returned at that point
    darkos6_is_game_center = [process isEqualToString:@"GameCenter"]
        || [process isEqualToString:@"Game CenterUI"]
        || [process hasPrefix:@"GameCenter"]
        || [identifier isEqualToString:@"com.apple.gamecenter"]
        || [identifier isEqualToString:@"com.apple.gamekit"];
    if (darkos6_is_game_center) {
        [identifier release];
        return NO;
    }

    if (!darkos6_is_game_center) {
        darkos6_is_camera = [process isEqualToString:@"Camera"];
        darkos6_is_springboard = [process isEqualToString:@"SpringBoard"];

        if ([process isEqualToString:@"Preferences"]
            || [identifier isEqualToString:@"com.apple.Preferences"]
            || [process rangeOfString:@"Preferences" options:1].location != NSNotFound) {
            darkos6_is_preferences = YES;
        } else {
            darkos6_is_preferences = NSClassFromString(@"PSInternationalLanguageController") != nil;
        }

        darkos6_is_safari = [process isEqualToString:@"MobileSafari"]
            || [identifier isEqualToString:@"com.apple.mobilesafari"];

        darkos6_is_calendar = [process isEqualToString:@"MobileCal"]
            || [process isEqualToString:@"Calendar"]
            || [process rangeOfString:@"Calendar" options:1].location != NSNotFound;
        if (!darkos6_is_calendar) {
            darkos6_is_calendar = [identifier isEqualToString:@"com.apple.mobilecal"]
                || ([identifier rangeOfString:@"cal" options:1].location == NSNotFound
                    ? NSClassFromString(@"EKDayGridView") != nil
                    : YES)
                || NSClassFromString(@"CalendarMonthDayTile") != nil;
        }

        darkos6_is_addressbook = [process isEqualToString:@"MobileAddressBook"]
            || [identifier isEqualToString:@"com.apple.MobileAddressBook"];
        darkos6_is_notes = [process isEqualToString:@"MobileNotes"]
            || [identifier isEqualToString:@"com.apple.mobilenotes"];
        darkos6_is_reminders = [process isEqualToString:@"Reminders"]
            || [identifier isEqualToString:@"com.apple.reminders"];
        darkos6_is_web_apps = darkos6_is_notes || darkos6_is_calendar
            || darkos6_is_addressbook || darkos6_is_reminders;

        darkos6_is_music = [process rangeOfString:@"Music" options:1].location != NSNotFound
            || [process rangeOfString:@"MobileMusicPlayer" options:1].location != NSNotFound
            || [identifier rangeOfString:@"com.apple.Music" options:1].location != NSNotFound
            || [identifier rangeOfString:@"com.apple.mobileipod" options:1].location != NSNotFound
            || [identifier rangeOfString:@"mobilemusicplayer" options:1].location != NSNotFound
            || NSClassFromString(@"MusicTitlesView") != nil;

        darkos6_is_clock = [process isEqualToString:@"MobileTimer"]
            || [identifier isEqualToString:@"com.apple.mobiletimer"];
        darkos6_is_cydia = [process isEqualToString:@"Cydia"]
            || [identifier isEqualToString:@"com.saurik.Cydia"];
        darkos6_is_weather = [process isEqualToString:@"Weather"]
            || [identifier isEqualToString:@"com.apple.weather"];
        darkos6_is_messages = [process isEqualToString:@"MobileSMS"]
            || [identifier isEqualToString:@"com.apple.MobileSMS"];
        darkos6_is_phone = [process isEqualToString:@"MobilePhone"]
            || [identifier isEqualToString:@"com.apple.mobilephone"];
        darkos6_is_voicememos = [process isEqualToString:@"VoiceMemos"]
            || [identifier isEqualToString:@"com.apple.VoiceMemos"];
        darkos6_is_stocks = [process isEqualToString:@"Stocks"]
            || [identifier isEqualToString:@"com.apple.stocks"];
        darkos6_is_photos = [process isEqualToString:@"MobileSlideShow"]
            || [identifier isEqualToString:@"com.apple.mobileslideshow"];
    }

    [identifier release];
    return YES;
}
