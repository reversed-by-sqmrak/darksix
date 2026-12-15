// preference bundle
// every row is built in code, the original had no static plist for the root list

#import <unistd.h>
#import <sys/types.h>
#import <sys/sysctl.h>
#import <signal.h>

#import "darkos6_prefs.h"

NSString *DarkOS6LicenseText(void)
{
    return @"1. Предоставление прав:\n"
           @"Твик предоставляется исключительно для личного некоммерческого использования в виде "
           @"скомпилированного пакета.\n\n"
           @"2. Ограничения:\n"
           @"Запрещается декомпиляция, дизассемблирование, реверс-инжиниринг, извлечение исходного кода, "
           @"изменение бинарных файлов и ресурсов твика, а также распространение модифицированных сборок "
           @"без письменного согласия правообладателя.\n\n"
           @"3. Отказ от ответственности:\n"
           @"Программное обеспечение предоставляется «КАК ЕСТЬ» (AS IS). Автор не несёт ответственности "
           @"за возможные сбои или потерю данных.";
}

// the original imported sysctl and kill for this, no shell is involved
void killall_springboard(void)
{
    int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0};
    size_t size = 0;

    if (sysctl(mib, 4, NULL, &size, NULL, 0) != 0 || size == 0)
        return;

    struct kinfo_proc *procs = malloc(size);
    if (procs == NULL)
        return;
    if (sysctl(mib, 4, procs, &size, NULL, 0) != 0) {
        free(procs);
        return;
    }

    size_t count = size / sizeof(struct kinfo_proc);
    for (size_t i = 0; i < count; i++) {
        const char *name = procs[i].kp_proc.p_comm;
        if (name != NULL && strcmp(name, "SpringBoard") == 0)
            kill(procs[i].kp_proc.p_pid, SIGKILL);
    }
    free(procs);
}

NSDictionary *DarkOS6PreferencesRead(void)
{
    return [NSDictionary dictionaryWithContentsOfFile:DARKOS6_SETTINGS_PATH];
}

void DarkOS6PreferencesWrite(NSString *key, id value)
{
    NSMutableDictionary *settings = [NSMutableDictionary dictionaryWithContentsOfFile:DARKOS6_SETTINGS_PATH];
    if (settings == nil)
        settings = [NSMutableDictionary dictionary];
    if (value == nil)
        [settings removeObjectForKey:key];
    else
        [settings setObject:value forKey:key];

    [settings writeToFile:DARKOS6_SETTINGS_PATH atomically:YES];
    CFPreferencesSetAppValue((CFStringRef)key, (CFPropertyListRef)value, (CFStringRef)DARKOS6_DOMAIN);
    CFPreferencesAppSynchronize((CFStringRef)DARKOS6_DOMAIN);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (CFStringRef)DARKOS6_CHANGED_NOTIFICATION, NULL, NULL, true);
}

static id preference_value(NSString *key)
{
    NSDictionary *settings = DarkOS6PreferencesRead();
    if (settings == nil)
        return nil;
    return [settings objectForKey:key];
}

static BOOL bool_preference(NSString *key, BOOL fallback)
{
    id value = preference_value(key);
    if (value == nil || ![value respondsToSelector:@selector(boolValue)])
        return fallback;
    return [value boolValue];
}

static CGFloat float_preference(NSString *key, CGFloat fallback)
{
    id value = preference_value(key);
    if (value == nil || ![value respondsToSelector:@selector(floatValue)])
        return fallback;
    return [value floatValue];
}

static NSInteger integer_preference(NSString *key, NSInteger fallback)
{
    id value = preference_value(key);
    if (value == nil || ![value respondsToSelector:@selector(integerValue)])
        return fallback;
    return [value integerValue];
}

static NSString *format_minutes(NSInteger minutes)
{
    NSInteger day = 24 * 60;
    NSInteger wrapped = minutes % day;
    if (wrapped < 0)
        wrapped += day;
    return [NSString stringWithFormat:@"%02ld:%02ld", (long)(wrapped / 60), (long)(wrapped % 60)];
}

// button rows carry their action in the same ivar the original patched
static void attach_action(PSSpecifier *specifier, SEL action)
{
    if (specifier == nil || action == NULL)
        return;
    specifier->action = action;
}

static PSSpecifier *group_specifier(NSString *label, NSString *footer, id target)
{
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:label target:target
                                                               set:NULL get:NULL detail:NULL
                                                                cell:PSGroupCell edit:NULL];
    if (footer != nil)
        [specifier setProperty:footer forKey:@"footerText"];
    return specifier;
}

static PSSpecifier *switch_specifier(NSString *label, id target, SEL getter, SEL setter)
{
    return [PSSpecifier preferenceSpecifierNamed:label target:target
                                             set:setter get:getter detail:NULL cell:PSSwitchCell edit:NULL];
}

static PSSpecifier *slider_specifier(NSString *label, id target, SEL getter, SEL setter,
                                     CGFloat minimum, CGFloat maximum, CGFloat fallback, BOOL show_value)
{
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:label target:target
                                                               set:setter get:getter detail:NULL
                                                                cell:PSSliderCell edit:NULL];
    [specifier setProperty:[NSNumber numberWithFloat:minimum] forKey:@"min"];
    [specifier setProperty:[NSNumber numberWithFloat:maximum] forKey:@"max"];
    [specifier setProperty:[NSNumber numberWithFloat:fallback] forKey:@"default"];
    [specifier setProperty:[NSNumber numberWithBool:show_value] forKey:@"showValue"];
    return specifier;
}

#pragma mark - root list

@implementation DarkOS6PrefsListController

- (NSInteger)startMinutes
{
    return integer_preference(DARKOS6_KEY_AUTO_START, 1200);
}

- (NSInteger)endMinutes
{
    return integer_preference(DARKOS6_KEY_AUTO_END, 420);
}

- (id)specifiers
{
    if (_specifiers != nil)
        return _specifiers;

    NSMutableArray *rows = [NSMutableArray array];

    // the banner slot carries the reconstruction credit
    [rows addObject:group_specifier(@"reversed by sqmrak :3",
                                    @"DarkOS6 — глобальная тёмная тема для iOS 6.", self)];
    [rows addObject:switch_specifier(@"Включить DarkOS6", self,
                                     @selector(enabledValue:), @selector(setEnabledValue:specifier:))];
    [rows addObject:switch_specifier(@"Тонировка иконок", self,
                                     @selector(iconTintValue:), @selector(setIconTintValue:specifier:))];
    [rows addObject:switch_specifier(@"Скрыть названия иконок", self,
                                     @selector(hideLabelsValue:), @selector(setHideLabelsValue:specifier:))];

    [rows addObject:group_specifier(@"",
        @"Регулирует степень затемнения иконок, папок и Киоска на домашнем экране и в доке.", self)];
    [rows addObject:slider_specifier(@"Тонировка", self,
                                     @selector(iconTintIntensityValue:),
                                     @selector(setIconTintIntensityValue:specifier:),
                                     0, 1, 0.55f, NO)];

    [rows addObject:group_specifier(@"Авто-режим и расписание",
        @"В режиме «По времени» твик автоматически включает и выключает тему в заданный интервал "
        @"с перезагрузкой SpringBoard.", self)];

    PSSpecifier *auto_mode = [PSSpecifier preferenceSpecifierNamed:@"Авто-режим" target:self
                                                                set:@selector(setAutoModeValue:specifier:)
                                                                get:@selector(autoModeValue:)
                                                             detail:NULL cell:PSSegmentCell edit:NULL];
    [auto_mode setProperty:[NSArray arrayWithObjects:[NSNumber numberWithInt:0],
                                                      [NSNumber numberWithInt:1],
                                                      [NSNumber numberWithInt:2], nil]
                    forKey:@"validValues"];
    [auto_mode setProperty:[NSArray arrayWithObjects:@"Выкл", @"По времени", @"Блокировка", nil]
                    forKey:@"validTitles"];
    [rows addObject:auto_mode];

    NSString *window = [NSString stringWithFormat:@"Время (%@ – %@)",
                        format_minutes([self startMinutes]), format_minutes([self endMinutes])];
    PSSpecifier *schedule = [PSSpecifier preferenceSpecifierNamed:window target:self
                                                                set:NULL get:NULL
                                                             detail:[DarkOS6ScheduleController class]
                                                               cell:PSLinkCell edit:NULL];
    [schedule setProperty:[NSNumber numberWithBool:YES] forKey:@"isController"];
    [rows addObject:schedule];

    [rows addObject:group_specifier(@"Интенсивность темы",
        @"Регулирует глубину тёмного цвета интерфейса: слева — мягкий графитовый, справа — глубокий чёрный.", self)];
    [rows addObject:slider_specifier(@"Интенсивность", self,
                                     @selector(intensityValue:), @selector(setIntensityValue:specifier:),
                                     0, 1, 0.7f, NO)];

    [rows addObject:group_specifier(@"Приложения и система", nil, self)];

    PSSpecifier *apps = [PSSpecifier preferenceSpecifierNamed:@"Выбор приложений" target:self
                                                           set:NULL get:NULL
                                                        detail:[DarkOS6AppsListController class]
                                                          cell:PSLinkCell edit:NULL];
    [apps setProperty:[NSNumber numberWithBool:YES] forKey:@"isController"];
    [rows addObject:apps];

    PSSpecifier *credits = [PSSpecifier preferenceSpecifierNamed:@"Разработчики и тестеры" target:self
                                                              set:NULL get:NULL
                                                           detail:[DarkOS6CreditsController class]
                                                             cell:PSLinkCell edit:NULL];
    [credits setProperty:[NSNumber numberWithBool:YES] forKey:@"isController"];
    [rows addObject:credits];

    PSSpecifier *license = [PSSpecifier preferenceSpecifierNamed:@"Лицензия (Закрытый код)" target:self
                                                             set:NULL get:NULL
                                                          detail:[DarkOS6LicenseController class]
                                                            cell:PSLinkCell edit:NULL];
    [license setProperty:[NSNumber numberWithBool:YES] forKey:@"isController"];
    [rows addObject:license];

    PSSpecifier *respring = [PSSpecifier preferenceSpecifierNamed:@"Перезагрузить SpringBoard" target:self
                                                               set:NULL get:NULL detail:NULL
                                                                cell:PSButtonCell edit:NULL];
    attach_action(respring, @selector(respringTapped:));
    [respring setProperty:[NSNumber numberWithBool:YES] forKey:@"enabled"];
    [rows addObject:respring];

    // the about slot, kept as the credit line
    [rows addObject:group_specifier(@"", @"reversed by sqmrak :3", self)];

    _specifiers = [rows retain];
    return _specifiers;
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    if (_specifiers != nil && [self respondsToSelector:@selector(reloadSpecifiers)])
        [self reloadSpecifiers];
}

- (id)enabledValue:(PSSpecifier *)specifier
{
    return [NSNumber numberWithBool:bool_preference(DARKOS6_KEY_ENABLED, NO)];
}

- (void)setEnabledValue:(id)value specifier:(PSSpecifier *)specifier
{
    DarkOS6PreferencesWrite(DARKOS6_KEY_ENABLED, [NSNumber numberWithBool:[value boolValue]]);
}

- (id)autoModeValue:(PSSpecifier *)specifier
{
    id value = preference_value(DARKOS6_KEY_AUTO_MODE);
    return value != nil ? value : [NSNumber numberWithInt:0];
}

- (void)setAutoModeValue:(id)value specifier:(PSSpecifier *)specifier
{
    DarkOS6PreferencesWrite(DARKOS6_KEY_AUTO_MODE, [NSNumber numberWithInt:[value intValue]]);
}

- (id)iconTintValue:(PSSpecifier *)specifier
{
    return [NSNumber numberWithBool:bool_preference(DARKOS6_KEY_ICON_TINT, NO)];
}

- (void)setIconTintValue:(id)value specifier:(PSSpecifier *)specifier
{
    DarkOS6PreferencesWrite(DARKOS6_KEY_ICON_TINT, [NSNumber numberWithBool:[value boolValue]]);
}

- (id)hideLabelsValue:(PSSpecifier *)specifier
{
    return [NSNumber numberWithBool:bool_preference(DARKOS6_KEY_HIDE_LABELS, NO)];
}

- (void)setHideLabelsValue:(id)value specifier:(PSSpecifier *)specifier
{
    DarkOS6PreferencesWrite(DARKOS6_KEY_HIDE_LABELS, [NSNumber numberWithBool:[value boolValue]]);
}

- (id)iconTintIntensityValue:(PSSpecifier *)specifier
{
    return [NSNumber numberWithFloat:float_preference(DARKOS6_KEY_ICON_TINT_INTENSITY, 0.55f)];
}

- (void)setIconTintIntensityValue:(id)value specifier:(PSSpecifier *)specifier
{
    DarkOS6PreferencesWrite(DARKOS6_KEY_ICON_TINT_INTENSITY, [NSNumber numberWithFloat:[value floatValue]]);
}

- (id)intensityValue:(PSSpecifier *)specifier
{
    return [NSNumber numberWithFloat:float_preference(DARKOS6_KEY_INTENSITY, 0.7f)];
}

- (void)setIntensityValue:(id)value specifier:(PSSpecifier *)specifier
{
    DarkOS6PreferencesWrite(DARKOS6_KEY_INTENSITY, [NSNumber numberWithFloat:[value floatValue]]);
}

- (void)respringTapped:(PSSpecifier *)specifier
{
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        sleep(1);
        killall_springboard();
    });
}

@end

#pragma mark - schedule

@implementation DarkOS6ScheduleController

- (NSInteger)startMinutes
{
    return integer_preference(DARKOS6_KEY_AUTO_START, 1200);
}

- (NSInteger)endMinutes
{
    return integer_preference(DARKOS6_KEY_AUTO_END, 420);
}

- (NSString *)startRowTitle
{
    NSString *marker = _editingEnd ? @"    " : @"► ";
    return [NSString stringWithFormat:@"%@С какого времени (Вкл): %@",
            marker, format_minutes([self startMinutes])];
}

- (NSString *)endRowTitle
{
    NSString *marker = _editingEnd ? @"► " : @"    ";
    return [NSString stringWithFormat:@"%@По какое время (Выкл): %@",
            marker, format_minutes([self endMinutes])];
}

- (id)specifiers
{
    if (_specifiers != nil)
        return _specifiers;

    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:group_specifier(@"Интервал активности темы",
        @"Выберите «Начало» или «Конец» и установите время на барабане ниже. В режиме «По времени» "
        @"SpringBoard автоматически перезагрузится при включении и выключении.", self)];

    PSSpecifier *target = [PSSpecifier preferenceSpecifierNamed:@""
                                                          target:self
                                                             set:@selector(setEditingTarget:specifier:)
                                                             get:@selector(editingTarget:)
                                                          detail:NULL cell:PSSegmentCell edit:NULL];
    NSArray *values = [NSArray arrayWithObjects:[NSNumber numberWithInt:0], [NSNumber numberWithInt:1], nil];
    NSArray *titles = [NSArray arrayWithObjects:@"Начало (Вкл)", @"Конец (Выкл)", nil];
    if ([target respondsToSelector:@selector(setValues:titles:)])
        [target setValues:values titles:titles];
    [target setProperty:values forKey:@"validValues"];
    [target setProperty:titles forKey:@"validTitles"];
    [rows addObject:target];

    _startSpec = [[PSSpecifier preferenceSpecifierNamed:[self startRowTitle] target:self
                                                    set:NULL get:NULL detail:NULL
                                                     cell:PSButtonCell edit:NULL] retain];
    attach_action(_startSpec, @selector(selectStartRow:));
    [rows addObject:_startSpec];

    _endSpec = [[PSSpecifier preferenceSpecifierNamed:[self endRowTitle] target:self
                                                  set:NULL get:NULL detail:NULL
                                                   cell:PSButtonCell edit:NULL] retain];
    attach_action(_endSpec, @selector(selectEndRow:));
    [rows addObject:_endSpec];

    _datePicker = [[UIDatePicker alloc] initWithFrame:CGRectMake(0, 10, 320, 216)];
    [_datePicker setDatePickerMode:UIDatePickerModeTime];
    [_datePicker addTarget:self action:@selector(pickerChanged:)
          forControlEvents:UIControlEventValueChanged];
    [self setupFooterPicker];

    _specifiers = [rows retain];
    return _specifiers;
}

- (void)setupFooterPicker
{
    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 216)];
    [footer setBackgroundColor:[UIColor clearColor]];
    [footer addSubview:_datePicker];
    [self setValue:footer forKey:@"_tableFooter"];
    [footer release];
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self updatePickerToMinutes:[self editingStart] ? [self startMinutes] : [self endMinutes] animated:NO];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    [self refreshRowTitles];
}

- (id)editingTarget:(PSSpecifier *)specifier
{
    return [NSNumber numberWithInt:_editingEnd != 0];
}

- (void)setEditingTarget:(id)value specifier:(PSSpecifier *)specifier
{
    int target = [value intValue];
    _editingEnd = target != 0;
    [self refreshRowTitles];
}

- (BOOL)editingStart
{
    return !_editingEnd;
}

- (void)refreshRowTitles
{
    [_startSpec setName:[self startRowTitle]];
    [_endSpec setName:[self endRowTitle]];
    if ([self respondsToSelector:@selector(reloadSpecifiers)])
        [self reloadSpecifiers];
}

- (void)updatePickerToMinutes:(NSInteger)minutes animated:(BOOL)animated
{
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)minutes * 60];
    [_datePicker setDate:date animated:animated];
}

- (void)selectStartRow:(PSSpecifier *)specifier
{
    _editingEnd = NO;
    [self updatePickerToMinutes:[self startMinutes] animated:YES];
}

- (void)selectEndRow:(PSSpecifier *)specifier
{
    _editingEnd = YES;
    [self updatePickerToMinutes:[self endMinutes] animated:YES];
}

- (void)pickerChanged:(UIDatePicker *)picker
{
    NSDateComponents *parts = [[NSCalendar currentCalendar] components:(NSHourCalendarUnit | NSMinuteCalendarUnit)
                                                               fromDate:[picker date]];
    NSInteger minutes = [parts hour] * 60 + [parts minute];
    DarkOS6PreferencesWrite([self editingStart] ? DARKOS6_KEY_AUTO_START : DARKOS6_KEY_AUTO_END,
                            [NSNumber numberWithInteger:minutes]);
    [self refreshRowTitles];
}

- (void)dealloc
{
    [_datePicker release];
    [_startSpec release];
    [_endSpec release];
    [super dealloc];
}

@end

#pragma mark - apps

@implementation DarkOS6AppsListController

- (id)specifiers
{
    if (_specifiers != nil)
        return _specifiers;

    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:group_specifier(@"Установленные приложения",
        @"Включайте или отключайте тёмную тему для конкретных приложений. Терминал исключён из темы "
        @"навсегда автоматически.", self)];

    NSMutableSet *seen = [NSMutableSet set];
    [self collectAppsFromDirectory:@"/Applications" into:rows seen:seen];
    [self collectAppsFromDirectory:@"/var/mobile/Applications" into:rows seen:seen];

    _specifiers = [rows retain];
    return _specifiers;
}

- (void)collectAppsFromDirectory:(NSString *)directory into:(NSMutableArray *)rows seen:(NSMutableSet *)seen
{
    NSFileManager *manager = [NSFileManager defaultManager];
    NSArray *entries = [manager contentsOfDirectoryAtPath:directory error:NULL];
    if (entries == nil)
        return;

    for (NSString *entry in entries) {
        if (![entry hasSuffix:@".app"])
            continue;

        NSString *path = [directory stringByAppendingPathComponent:entry];
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:
                              [path stringByAppendingPathComponent:@"Info.plist"]];
        NSString *identifier = [info objectForKey:@"CFBundleIdentifier"];
        if (identifier == nil || [identifier length] == 0)
            continue;
        if ([identifier isEqualToString:@"com.apple.webapp"])
            continue;
        if ([seen containsObject:identifier])
            continue;

        NSString *name = [info objectForKey:@"CFBundleDisplayName"];
        if (name == nil)
            name = [info objectForKey:@"CFBundleName"];
        if (name == nil)
            name = [identifier lastPathComponent];

        PSSpecifier *specifier = switch_specifier(name, self,
                                                  @selector(isAppEnabled:),
                                                  @selector(setAppEnabled:specifier:));
        [specifier setProperty:identifier forKey:@"appBundleID"];
        [rows addObject:specifier];
        [seen addObject:identifier];
    }
}

- (id)isAppEnabled:(PSSpecifier *)specifier
{
    NSString *identifier = [specifier propertyForKey:@"appBundleID"];
    if (identifier == nil)
        return [NSNumber numberWithBool:YES];

    id value = preference_value([DARKOS6_KEY_APP_ENABLED_PREFIX stringByAppendingString:identifier]);
    if (value != nil && [value respondsToSelector:@selector(boolValue)])
        return [NSNumber numberWithBool:[value boolValue]];
    return [NSNumber numberWithBool:YES];
}

- (void)setAppEnabled:(id)value specifier:(PSSpecifier *)specifier
{
    NSString *identifier = [specifier propertyForKey:@"appBundleID"];
    if (identifier == nil)
        return;
    DarkOS6PreferencesWrite([DARKOS6_KEY_APP_ENABLED_PREFIX stringByAppendingString:identifier],
                            [NSNumber numberWithBool:[value boolValue]]);
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    if (_specifiers != nil && [self respondsToSelector:@selector(reloadSpecifiers)])
        [self reloadSpecifiers];
}

@end

#pragma mark - credits

@implementation DarkOS6CreditsController

- (PSSpecifier *)creditItemWithTitle:(NSString *)title role:(NSString *)role url:(NSString *)url
{
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:title target:self
                                                               set:NULL
                                                               get:@selector(creditRoleForSpecifier:)
                                                            detail:NULL cell:PSLinkCell edit:NULL];
    [specifier setProperty:role forKey:@"creditRole"];
    [specifier setProperty:url forKey:@"creditURL"];
    attach_action(specifier, @selector(openCreditLink:));
    return specifier;
}

- (id)specifiers
{
    if (_specifiers != nil)
        return _specifiers;

    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:group_specifier(@"Разработчики",
        @"Канал документации и разработка глобальной тёмной темы DarkOS6 для iOS 6.", self)];
    [rows addObject:[self creditItemWithTitle:@"@iOS_VI_Documentation" role:@"Разработчик"
                                          url:@"http://t.me/iOS_VI_Documentation"]];

    [rows addObject:group_specifier(@"Тестеры",
        @"Благодарим за тестирование и отладку твика на устройствах под управлением iOS 6.", self)];
    [rows addObject:[self creditItemWithTitle:@"@Survival_on_iOS_6" role:@"Тестер"
                                          url:@"http://t.me/Survival_on_iOS_6"]];
    [rows addObject:[self creditItemWithTitle:@"@kitalev" role:@"Тестер" url:@"http://t.me/kitalev"]];
    [rows addObject:[self creditItemWithTitle:@"@notfence_dev" role:@"Тестер"
                                          url:@"http://t.me/notfence_dev"]];

    [rows addObject:group_specifier(@"", @"reversed by sqmrak :3", self)];

    _specifiers = [rows retain];
    return _specifiers;
}

- (id)creditRoleForSpecifier:(PSSpecifier *)specifier
{
    id role = [specifier propertyForKey:@"creditRole"];
    return role != nil ? role : @"";
}

- (void)openCreditLink:(PSSpecifier *)specifier
{
    NSString *url = [specifier propertyForKey:@"creditURL"];
    if (url == nil)
        return;
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url]];
}

@end

#pragma mark - license

@implementation DarkOS6LicenseController

- (id)specifiers
{
    if (_specifiers != nil)
        return _specifiers;

    NSMutableArray *rows = [NSMutableArray array];
    [rows addObject:group_specifier(@"Лицензия и авторские права",
        @"DarkOS6 является программным продуктом с закрытым исходным кодом "
        @"(Proprietary / All Rights Reserved).", self)];
    [rows addObject:[self valueRow:@"Правообладатель" value:@"iOS VI Documentation"]];
    [rows addObject:[self valueRow:@"Тип лицензии" value:@"Закрытый код (Proprietary)"]];
    [rows addObject:[self valueRow:@"Права" value:@"All Rights Reserved"]];
    [rows addObject:group_specifier(@"Лицензионное соглашение (EULA)", DarkOS6LicenseText(), self)];
    [rows addObject:group_specifier(@"Официальный канал",
        @"Официальные обновления и поддержка публикуются в Telegram канале.", self)];

    PSSpecifier *channel = [PSSpecifier preferenceSpecifierNamed:@"Перейти в @iOS_VI_Documentation"
                                                          target:self set:NULL get:NULL detail:NULL
                                                            cell:PSButtonCell edit:NULL];
    attach_action(channel, @selector(openChannelLink:));
    [rows addObject:channel];

    [rows addObject:group_specifier(@"", @"reversed by sqmrak :3", self)];

    _specifiers = [rows retain];
    return _specifiers;
}

- (PSSpecifier *)valueRow:(NSString *)title value:(NSString *)value
{
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:title target:self
                                                               set:NULL
                                                               get:@selector(licenseValueForSpecifier:)
                                                            detail:NULL cell:PSTitleValueCell edit:NULL];
    [specifier setProperty:value forKey:@"valueText"];
    return specifier;
}

- (id)licenseValueForSpecifier:(PSSpecifier *)specifier
{
    id value = [specifier propertyForKey:@"valueText"];
    return value != nil ? value : @"";
}

- (void)openChannelLink:(PSSpecifier *)specifier
{
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"http://t.me/iOS_VI_Documentation"]];
}

@end
