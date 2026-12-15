// settings table hooks, one entry per row of the preferences cluster
// the list is rebuilt on every appearance, so the palette is applied after the
// system laid the row out instead of being cached somewhere

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_rules.h"
#import <QuartzCore/QuartzCore.h>

// the preference classes keep these methods private, the public headers stop early
@protocol DK6PrefsSpecifier <NSObject>
- (NSString *)name;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (void)removePropertyForKey:(NSString *)key;
@end

@protocol DK6PrefsCell <NSObject>
- (id)specifier;
- (UIImageView *)imageView;
- (UILabel *)textLabel;
- (void)turnOffLanguageNameImage;
- (void)setLanguageNameImage:(UIImageView *)image;
- (NSString *)languageNameText;
@end

@protocol DK6PrefsListController <NSObject>
- (UITableView *)table;
@end

// PSSpecifier is loaded by the host process, this is its factory signature
@protocol DK6PrefsSpecifierFactory
+ (id)preferenceSpecifierNamed:(NSString *)name
                        target:(id)target
                           set:(SEL)set
                           get:(SEL)get
                        detail:(Class)detail
                          cell:(NSInteger)cell
                          edit:(Class)edit;
@end

static IMP pf_1c8dc;
static IMP pf_1cf38;
static IMP pf_1d22c;
static IMP pf_1d4e0;
static IMP pf_1d6d8;
static IMP pf_1e144;
static IMP pf_1e260;
static IMP pf_1e408;
static IMP pf_1ef04;
static IMP pf_1f918;

// the entry icon ships both inside the bundle and in the preference loader folder
static UIImage *prefs_icon_image(void)
{
    UIImage *image = [UIImage imageWithContentsOfFile:
        @"/Library/PreferenceBundles/DarkOS6Prefs.bundle/DarkOS6Prefs.png"];
    if (image == nil)
        image = [UIImage imageWithContentsOfFile:
            @"/Library/PreferenceLoader/Entries/DarkOS6Prefs.png"];
    return image;
}

// the panel needs a light label, otherwise the rebuilt row keeps black text
static void prefs_style_cell(UITableViewCell *cell)
{
    if (cell == nil || !dk6_is_kind_of(cell, "UITableViewCell"))
        return;

    [cell setBackgroundColor:darkos6_color_panel()];
    [cell setOpaque:NO];
    UIView *content = [cell contentView];
    if (content != nil) {
        [content setBackgroundColor:[UIColor clearColor]];
        [content setOpaque:NO];
    }

    CALayer *layer = [cell layer];
    if (layer != nil) {
        [layer setBackgroundColor:[darkos6_color_panel() CGColor]];
        [layer setCornerRadius:6];
    }
    [cell setClipsToBounds:YES];

    UILabel *label = [(id<DK6PrefsCell>)cell textLabel];
    if (label != nil) {
        [label setTextColor:darkos6_color_text_primary()];
        [label setShadowColor:nil];
    }
}

// the entry loses its icon when the root list rebuilds its specifiers
static void prefs_restore_icon(UITableViewCell *cell)
{
    if (cell == nil)
        return;

    id<DK6PrefsSpecifier> specifier = (id<DK6PrefsSpecifier>)[(id<DK6PrefsCell>)cell specifier];
    if (specifier == nil || ![specifier respondsToSelector:@selector(name)])
        return;
    if (![[specifier name] isEqualToString:@"DarkOS6"])
        return;

    UIImageView *image_view = [(id<DK6PrefsCell>)cell imageView];
    if (image_view == nil || [image_view image] != nil)
        return;

    UIImage *image = prefs_icon_image();
    if (image != nil)
        [image_view setImage:image];
}

// the language rows bake a light name image into the cell, it cannot stay
static void prefs_clear_language_image(UITableViewCell *cell)
{
    if (cell == nil)
        return;

    id<DK6PrefsCell> row = (id<DK6PrefsCell>)cell;
    if ([row respondsToSelector:@selector(turnOffLanguageNameImage)])
        [row turnOffLanguageNameImage];
    if ([row respondsToSelector:@selector(setLanguageNameImage:)])
        [row setLanguageNameImage:nil];

    // the setter may keep a non-nil ivar, detach whatever image is still there
    Ivar ivar = class_getInstanceVariable([cell class], "_languageNameImage");
    if (ivar != NULL) {
        UIImageView *image = object_getIvar(cell, ivar);
        if (image != nil) {
            [image setHidden:YES];
            [image removeFromSuperview];
        }
    }

    UIImageView *cell_image = [row imageView];
    UIView *background = [cell backgroundView];
    NSArray *subviews = [[cell subviews] copy];
    for (UIView *subview in subviews) {
        if (![subview isKindOfClass:[UIImageView class]])
            continue;
        if (subview == cell_image || subview == background)
            continue;
        [subview setHidden:YES];
        [subview removeFromSuperview];
    }
    [subviews release];

    UIView *content = [cell contentView];
    if (content == nil)
        return;
    NSArray *content_subviews = [[content subviews] copy];
    for (UIView *subview in content_subviews) {
        if (![subview isKindOfClass:[UIImageView class]])
            continue;
        if (subview == cell_image)
            continue;
        [subview setHidden:YES];
        [subview removeFromSuperview];
    }
    [content_subviews release];
}

// language cells fall back to the localized name once the image is gone
static void prefs_style_language_text(UITableViewCell *cell)
{
    if (cell == nil)
        return;

    id<DK6PrefsCell> row = (id<DK6PrefsCell>)cell;
    UILabel *label = [row textLabel];
    if (label == nil)
        return;

    if ([row respondsToSelector:@selector(languageNameText)]
        && [[label text] length] == 0)
        [label setText:[row languageNameText]];

    [label setHidden:NO];
    [label setBackgroundColor:[UIColor clearColor]];
    [label setOpaque:NO];
    [label setTextColor:darkos6_color_text_primary()];
    [label setShadowColor:nil];
}

// injection point for the tweak row, kept even when the bundle is registered
// when PreferenceLoader is absent the root list still gets the entry appended,
// the original did this from the specifiers hook and never styled here
static id dk6_prefs_specifiers(id self, SEL _cmd)
{
    NSArray *specifiers = ((id (*)(id, SEL))pf_1c8dc)(self, _cmd);
    if (specifiers == nil)
        return nil;

    for (id specifier in specifiers) {
        if (![specifier respondsToSelector:@selector(name)])
            continue;
        NSString *name = [specifier name];
        if ([name isEqualToString:@"DarkOS6"])
            return specifiers;
    }

    NSBundle *bundle = [NSBundle bundleWithPath:@"/Library/PreferenceBundles/DarkOS6Prefs.bundle"];
    [bundle load];

    Class controller_class = NSClassFromString(@"DarkOS6PrefsListController");
    Class specifier_class = NSClassFromString(@"PSSpecifier");
    if (controller_class == Nil || specifier_class == Nil
        || ![specifier_class respondsToSelector:@selector(preferenceSpecifierNamed:target:set:get:detail:cell:edit:)])
        return specifiers;

    // cell type 0 is a group cell (the original banner), 1 is a link cell
    Class<DK6PrefsSpecifierFactory> factory = specifier_class;
    id<DK6PrefsSpecifier> banner = [factory preferenceSpecifierNamed:@"reversed by sqmrak :3"
                                                              target:self set:NULL get:NULL
                                                              detail:NULL cell:0 edit:NULL];
    id<DK6PrefsSpecifier> entry = [factory preferenceSpecifierNamed:@"DarkOS6"
                                                             target:self set:NULL get:NULL
                                                             detail:controller_class cell:1 edit:NULL];
    if (entry != nil && [entry respondsToSelector:@selector(setProperty:forKey:)]) {
        [entry setProperty:[NSNumber numberWithBool:YES] forKey:@"isController"];

        UIImage *image = [UIImage imageWithContentsOfFile:
            @"/Library/PreferenceBundles/DarkOS6Prefs.bundle/DarkOS6Prefs.png"];
        if (image == nil)
            image = [UIImage imageWithContentsOfFile:
                @"/Library/PreferenceLoader/Entries/DarkOS6Prefs.png"];
        if (image != nil)
            [entry setProperty:image forKey:@"iconImage"];

        [entry setProperty:@"DarkOS6Prefs.png" forKey:@"icon"];
        [entry setProperty:@"DarkOS6Prefs" forKey:@"bundle"];
    }

    NSMutableArray *rows = [NSMutableArray arrayWithArray:specifiers];
    if (banner != nil)
        [rows addObject:banner];
    if (entry != nil)
        [rows addObject:entry];
    [self setValue:rows forKey:@"_specifiers"];
    return rows;
}

static void dk6_prefs_cell_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))pf_1cf38)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    prefs_style_cell((UITableViewCell *)self);
    prefs_restore_icon((UITableViewCell *)self);
}

static void dk6_prefs_cell_refresh(id self, SEL _cmd, id specifier)
{
    ((void (*)(id, SEL, id))pf_1d22c)(self, _cmd, specifier);
    if (!darkos6_theme_enabled())
        return;
    prefs_style_cell((UITableViewCell *)self);
    prefs_restore_icon((UITableViewCell *)self);
}

static id dk6_prefs_language_specifiers(id self, SEL _cmd)
{
    NSArray *specifiers = ((id (*)(id, SEL))pf_1d4e0)(self, _cmd);
    if (!darkos6_theme_enabled() || specifiers == nil)
        return specifiers;

    // clearing the property also stops the controller from rebuilding the image
    for (id specifier in specifiers) {
        id<DK6PrefsSpecifier> entry = (id<DK6PrefsSpecifier>)specifier;
        if (![entry respondsToSelector:@selector(setProperty:forKey:)])
            continue;
        if ([entry respondsToSelector:@selector(removePropertyForKey:)])
            [entry removePropertyForKey:@"languageNameImage"];
        [entry setProperty:nil forKey:@"languageNameImage"];
    }
    return specifiers;
}

static id dk6_prefs_language_cell_for_row(id self, SEL _cmd, id table, id index_path)
{
    id cell = ((id (*)(id, SEL, id, id))pf_1d6d8)(self, _cmd, table, index_path);
    if (darkos6_theme_enabled() && cell != nil) {
        prefs_clear_language_image((UITableViewCell *)cell);
        prefs_style_language_text((UITableViewCell *)cell);
    }
    return cell;
}

static void dk6_prefs_language_set_image(id self, SEL _cmd, UIImageView *image)
{
    if (darkos6_theme_enabled()) {
        if (image != nil) {
            [image setHidden:YES];
            [image removeFromSuperview];
        }
        ((void (*)(id, SEL, UIImageView *))pf_1e144)(self, _cmd, nil);
        return;
    }
    ((void (*)(id, SEL, UIImageView *))pf_1e144)(self, _cmd, image);
}

static void dk6_prefs_language_add_subview(id self, SEL _cmd, UIView *view)
{
    // the controller adds the name image after the row is built, drop it there
    if (view != nil && darkos6_theme_enabled() && [view isKindOfClass:[UIImageView class]]) {
        UITableViewCell *cell = (UITableViewCell *)self;
        if (view != [(id<DK6PrefsCell>)cell imageView] && view != [cell backgroundView]) {
            [view setHidden:YES];
            return;
        }
    }
    ((void (*)(id, SEL, UIView *))pf_1e260)(self, _cmd, view);
}

static void dk6_prefs_language_refresh(id self, SEL _cmd, id specifier)
{
    if (darkos6_theme_enabled() && specifier != nil) {
        id<DK6PrefsSpecifier> entry = (id<DK6PrefsSpecifier>)specifier;
        if ([entry respondsToSelector:@selector(removePropertyForKey:)])
            [entry removePropertyForKey:@"languageNameImage"];
        if ([entry respondsToSelector:@selector(setProperty:forKey:)])
            [entry setProperty:nil forKey:@"languageNameImage"];
    }

    ((void (*)(id, SEL, id))pf_1e408)(self, _cmd, specifier);
    if (!darkos6_theme_enabled())
        return;
    prefs_clear_language_image((UITableViewCell *)self);
    prefs_style_language_text((UITableViewCell *)self);
}

static void dk6_prefs_language_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))pf_1ef04)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    prefs_clear_language_image((UITableViewCell *)self);
    prefs_style_language_text((UITableViewCell *)self);
}

static void dk6_prefs_japanese_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))pf_1f918)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    prefs_clear_language_image((UITableViewCell *)self);
    prefs_style_language_text((UITableViewCell *)self);
}

static const dk6_hook_t kPrefsHooks[] = {
    { "PrefsListController", "specifiers", (IMP)dk6_prefs_specifiers, &pf_1c8dc },
    { "PSTableCell", "layoutSubviews", (IMP)dk6_prefs_cell_layout, &pf_1cf38 },
    { "PSTableCell", "refreshCellContentsWithSpecifier:", (IMP)dk6_prefs_cell_refresh, &pf_1d22c },
    { "PSInternationalLanguageController", "specifiers", (IMP)dk6_prefs_language_specifiers, &pf_1d4e0 },
    { "PSInternationalLanguageController", "tableView:cellForRowAtIndexPath:", (IMP)dk6_prefs_language_cell_for_row, &pf_1d6d8 },
    { "LanguageCell", "setLanguageNameImage:", (IMP)dk6_prefs_language_set_image, &pf_1e144 },
    { "LanguageCell", "addSubview:", (IMP)dk6_prefs_language_add_subview, &pf_1e260 },
    { "LanguageCell", "refreshCellContentsWithSpecifier:", (IMP)dk6_prefs_language_refresh, &pf_1e408 },
    { "LanguageCell", "layoutSubviews", (IMP)dk6_prefs_language_layout, &pf_1ef04 },
    { "JapaneseOffcenterCell", "layoutSubviews", (IMP)dk6_prefs_japanese_layout, &pf_1f918 },
};

const dk6_hook_t *dk6_prefs_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(kPrefsHooks) / sizeof(kPrefsHooks[0]);
    return kPrefsHooks;
}
