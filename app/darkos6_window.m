// image, window, layer, view and scroll view hooks for app processes
// these replace the light chrome of an app with the panel palette and keep the
// custom drawing of individual views readable on it

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"
#import "darkos6_rules.h"
#import <QuartzCore/QuartzCore.h>

// the image hooks only fire while a view is painting itself, the way the
// original wrapped uiimage drawing inside uiview drawrect
static BOOL g_in_view_draw;
static BOOL g_in_image_draw;

// custom drawing happens in these apps, the same set the original gated on
static BOOL dk6_image_surface_process(void)
{
    return darkos6_is_safari || darkos6_is_notes || darkos6_is_calendar || darkos6_is_addressbook
        || darkos6_is_reminders || darkos6_is_music || darkos6_is_clock || darkos6_is_phone
        || darkos6_is_messages || darkos6_is_weather;
}

static BOOL dk6_color_rgba(UIColor *color, CGFloat *red, CGFloat *green, CGFloat *blue, CGFloat *alpha)
{
    if (color == nil)
        return NO;

    CGColorRef cg = [color CGColor];
    if (cg == NULL || CGColorGetPattern(cg) != NULL)
        return NO;

    size_t count = CGColorGetNumberOfComponents(cg);
    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL || count < 2)
        return NO;

    if (count >= 4) {
        *red = components[0];
        *green = components[1];
        *blue = components[2];
        *alpha = components[3];
    } else if (count == 3) {
        *red = components[0];
        *green = components[1];
        *blue = components[2];
        *alpha = 1;
    } else {
        *red = components[0];
        *green = components[0];
        *blue = components[0];
        *alpha = components[1];
    }
    return YES;
}

// a light surface is what the panel replaces, dark surfaces already fit
static BOOL dk6_color_needs_panel(UIColor *color)
{
    if (color == nil)
        return NO;

    CGColorRef cg = [color CGColor];
    if (cg == NULL || CGColorGetPattern(cg) != NULL)
        return NO;

    size_t count = CGColorGetNumberOfComponents(cg);
    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL || count < 2)
        return NO;

    CGFloat alpha = count >= 4 ? components[3] : components[1];
    if (alpha < 0.85f)
        return NO;
    return dk6_color_is_light(color);
}

static BOOL dk6_view_inside_control(UIView *view)
{
    UIView *current = view;
    for (int depth = 0; current != nil && depth <= 4; depth++) {
        if (dk6_view_is_control(current) || [current isKindOfClass:[UITabBar class]])
            return YES;
        current = [current superview];
    }
    return NO;
}

// settings table headers and footers draw their own section chrome
static BOOL dk6_view_is_prefs_header(UIView *view)
{
    UIView *current = view;
    for (int depth = 0; current != nil && depth <= 4; depth++) {
        NSString *name = dk6_class_name(current);
        if ([name rangeOfString:@"HeaderFooter"].location != NSNotFound
            || [name rangeOfString:@"PreferencesTableCustomView"].location != NSNotFound
            || [name rangeOfString:@"PSFooter"].location != NSNotFound
            || [name rangeOfString:@"PSHeader"].location != NSNotFound
            || [name rangeOfString:@"TableSection"].location != NSNotFound)
            return YES;
        current = [current superview];
    }
    return NO;
}

// calendar pages, notes, reminders and contacts paint paper themselves
static BOOL dk6_view_is_book_surface(UIView *view)
{
    if (darkos6_is_notes || darkos6_is_reminders || darkos6_is_addressbook)
        return YES;
    if (!darkos6_is_calendar)
        return NO;

    UIView *current = view;
    for (int depth = 0; current != nil && depth <= 7; depth++) {
        NSString *name = dk6_class_name(current);
        if ([name rangeOfString:@"DayView"].location != NSNotFound
            || [name rangeOfString:@"Month"].location != NSNotFound
            || [name rangeOfString:@"EventList"].location != NSNotFound
            || [name rangeOfString:@"CalendarPadPage"].location != NSNotFound
            || [name rangeOfString:@"BookPage"].location != NSNotFound
            || [name rangeOfString:@"AllDay"].location != NSNotFound)
            return YES;
        current = [current superview];
    }
    return NO;
}

static BOOL dk6_view_has_light_background(UIView *view)
{
    if (dk6_color_needs_panel([view backgroundColor]))
        return YES;

    CGColorRef layer_color = [[view layer] backgroundColor];
    if (layer_color == NULL)
        return NO;
    return dk6_color_needs_panel([UIColor colorWithCGColor:layer_color]);
}

// labels of a themed section lose their background and take a text tone
static void dk6_theme_header_view(UIView *view)
{
    if (view == nil)
        return;

    if (![[view backgroundColor] isEqual:[UIColor clearColor]])
        [view setBackgroundColor:[UIColor clearColor]];
    if ([[view layer] backgroundColor] != NULL)
        [[view layer] setBackgroundColor:NULL];

    if ([view isKindOfClass:[UILabel class]]) {
        UILabel *label = (UILabel *)view;
        [label setShadowColor:nil];
        [label setTextColor:darkos6_color_text_secondary()];
    }

    NSArray *subviews = [view subviews];
    for (UIView *subview in subviews) {
        if (![subview isKindOfClass:[UIControl class]])
            dk6_theme_header_view(subview);
    }
}

// toolbar glyphs are square artwork around 20 points, they become light
static BOOL dk6_image_is_glyph(UIImage *image)
{
    CGSize size = [image size];
    if (size.width < 10 || size.width > 32 || size.height < 10 || size.height > 32)
        return NO;
    return fabsf((float)(size.width - size.height)) <= 10 ? YES : NO;
}

static UIImage *dk6_light_glyph_image(UIImage *image)
{
    CGImageRef source = [image CGImage];
    if (source == NULL)
        return nil;

    size_t width = CGImageGetWidth(source);
    size_t height = CGImageGetHeight(source);
    if (width == 0 || height == 0 || width * height > 1024 * 1024)
        return nil;

    CGFloat red, green, blue, alpha;
    if (!dk6_color_rgba(darkos6_color_text_primary(), &red, &green, &blue, &alpha))
        return nil;

    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    if (space == NULL)
        return nil;
    size_t bytes_per_row = width * 4;
    unsigned char *pixels = calloc(height, bytes_per_row);
    if (pixels == NULL) {
        CGColorSpaceRelease(space);
        return nil;
    }
    CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, bytes_per_row, space,
                                                 kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if (context == NULL) {
        free(pixels);
        return nil;
    }

    CGContextDrawImage(context, CGRectMake(0, 0, width, height), source);
    CGContextSetBlendMode(context, kCGBlendModeSourceIn);
    CGContextSetRGBFillColor(context, red, green, blue, 1);
    CGContextFillRect(context, CGRectMake(0, 0, width, height));

    CGImageRef tinted = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    free(pixels);
    if (tinted == NULL)
        return nil;

    CGFloat scale = [image scale] > 0 ? [image scale] : 1;
    UIImage *result = [UIImage imageWithCGImage:tinted scale:scale orientation:[image imageOrientation]];
    CGImageRelease(tinted);
    return result;
}

// keeping the caps lets a stretchable button keep its corners after the copy
static UIImage *dk6_image_keeping_caps(UIImage *source, UIImage *themed)
{
    if (source == nil || themed == nil || themed == source)
        return themed;

    UIEdgeInsets caps = [source capInsets];
    if (caps.top == 0 && caps.left == 0 && caps.bottom == 0 && caps.right == 0)
        return themed;
    return [themed resizableImageWithCapInsets:caps];
}

// large artwork is dimmed towards the panel, small glyphs are inverted
static UIImage *dk6_build_themed_image(UIImage *image)
{
    if (dk6_image_is_glyph(image)) {
        UIImage *glyph = dk6_light_glyph_image(image);
        return dk6_image_keeping_caps(image, glyph != nil ? glyph : image);
    }

    CGFloat amount = 0.22f + 0.12f * darkos6_intensity();
    UIImage *dimmed = dk6_darkened_image(image, amount);
    return dk6_image_keeping_caps(image, dimmed != nil ? dimmed : image);
}

// repainting a themed copy on every scroll frame would stall an old device, the
// original cached the result per image and settings generation
#define DK6_IMAGE_CACHE_SLOTS 16

typedef struct {
    UIImage *source;
    UIImage *themed;
    unsigned generation;
} dk6_image_cache_slot;

static dk6_image_cache_slot g_image_cache[DK6_IMAGE_CACHE_SLOTS];
static unsigned g_image_cache_cursor;

static UIImage *dk6_cached_themed_image(UIImage *image)
{
    unsigned generation = darkos6_settings_generation();
    for (int i = 0; i < DK6_IMAGE_CACHE_SLOTS; i++) {
        dk6_image_cache_slot *slot = &g_image_cache[i];
        if (slot->source == image && slot->generation == generation)
            return slot->themed;
    }

    UIImage *themed = dk6_build_themed_image(image);
    if (themed == nil || themed == image)
        return image;

    dk6_image_cache_slot *slot = &g_image_cache[g_image_cache_cursor % DK6_IMAGE_CACHE_SLOTS];
    g_image_cache_cursor++;
    [slot->source release];
    [slot->themed release];
    // retaining the source keeps its address unique while the slot lives
    slot->source = [image retain];
    slot->themed = [themed retain];
    slot->generation = generation;
    return themed;
}

static BOOL dk6_image_draw_active(void)
{
    if (!g_in_view_draw || g_in_image_draw)
        return NO;
    if (!darkos6_theme_enabled() || darkos6_is_springboard)
        return NO;
    return dk6_image_surface_process();
}

static void dk6_ui_image_draw_in_rect(UIImage *self, SEL _cmd, CGRect rect);
static void dk6_ui_image_draw_in_rect_blend(UIImage *self, SEL _cmd, CGRect rect, CGBlendMode blend_mode,
                                            CGFloat alpha);
static void dk6_ui_image_draw_as_pattern(UIImage *self, SEL _cmd, CGRect rect);
static void dk6_ui_image_draw_at_point(UIImage *self, SEL _cmd, CGPoint point);
static void dk6_ui_image_draw_at_point_blend(UIImage *self, SEL _cmd, CGPoint point, CGBlendMode blend_mode,
                                             CGFloat alpha);
static UIBarStyle dk6_application_status_bar_style(UIApplication *self, SEL _cmd);
static void dk6_application_set_status_bar_style(UIApplication *self, SEL _cmd, UIBarStyle style);
static void dk6_application_set_status_bar_style_animated(UIApplication *self, SEL _cmd, UIBarStyle style,
                                                          BOOL animated);
static void dk6_window_set_background_color(UIWindow *self, SEL _cmd, UIColor *color);
static void dk6_window_become_key(UIWindow *self, SEL _cmd);
static void dk6_layer_set_border_color(CALayer *self, SEL _cmd, CGColorRef color);
static void dk6_layer_set_border_width(CALayer *self, SEL _cmd, CGFloat width);
static void dk6_ui_view_set_background_color(UIView *self, SEL _cmd, UIColor *color);
static void dk6_ui_view_did_move_to_superview(UIView *self, SEL _cmd);
static void dk6_ui_view_draw_rect(UIView *self, SEL _cmd, CGRect rect);
static void dk6_scroll_view_set_indicator_style(UIScrollView *self, SEL _cmd, UIScrollViewIndicatorStyle style);
static void dk6_scroll_view_did_move_to_window(UIScrollView *self, SEL _cmd);

static void (*tx_67)(id, SEL, CGRect);
static void (*tx_68)(id, SEL, CGRect, CGBlendMode, CGFloat);
static void (*tx_69)(id, SEL, CGRect);
static void (*tx_70)(id, SEL, CGPoint);
static void (*tx_71)(id, SEL, CGPoint, CGBlendMode, CGFloat);
static UIBarStyle (*tx_72)(id, SEL);
static void (*tx_73)(id, SEL, UIBarStyle);
static void (*tx_74)(id, SEL, UIBarStyle, BOOL);
static void (*tx_75)(id, SEL, UIColor *);
static void (*tx_76)(id, SEL);
static void (*tx_77)(CALayer *, SEL, CGColorRef);
static void (*tx_78)(CALayer *, SEL, CGFloat);
static void (*tx_79)(UIView *, SEL, UIColor *);
static void (*tx_80)(UIView *, SEL);
static void (*tx_81)(UIView *, SEL, CGRect);
static void (*tx_82)(UIScrollView *, SEL, UIScrollViewIndicatorStyle);
static void (*tx_83)(UIScrollView *, SEL);

static void dk6_ui_image_draw_in_rect(UIImage *self, SEL _cmd, CGRect rect)
{
    if (!dk6_image_draw_active()) {
        tx_67(self, _cmd, rect);
        return;
    }

    UIImage *replacement = dk6_cached_themed_image(self);
    if (replacement == nil || replacement == self) {
        tx_67(self, _cmd, rect);
        return;
    }

    BOOL previous = g_in_image_draw;
    g_in_image_draw = YES;
    [replacement drawInRect:rect];
    g_in_image_draw = previous;
}

static void dk6_ui_image_draw_in_rect_blend(UIImage *self, SEL _cmd, CGRect rect, CGBlendMode blend_mode,
                                            CGFloat alpha)
{
    if (!dk6_image_draw_active()) {
        tx_68(self, _cmd, rect, blend_mode, alpha);
        return;
    }

    UIImage *replacement = dk6_cached_themed_image(self);
    if (replacement == nil || replacement == self) {
        tx_68(self, _cmd, rect, blend_mode, alpha);
        return;
    }

    BOOL previous = g_in_image_draw;
    g_in_image_draw = YES;
    [replacement drawInRect:rect blendMode:blend_mode alpha:alpha];
    g_in_image_draw = previous;
}

static void dk6_ui_image_draw_as_pattern(UIImage *self, SEL _cmd, CGRect rect)
{
    if (!dk6_image_draw_active()) {
        tx_69(self, _cmd, rect);
        return;
    }

    CGFloat amount = 0.22f + 0.12f * darkos6_intensity();
    UIImage *replacement = dk6_darkened_image(self, amount);
    if (replacement == nil || replacement == self) {
        tx_69(self, _cmd, rect);
        return;
    }

    BOOL previous = g_in_image_draw;
    g_in_image_draw = YES;
    [replacement drawAsPatternInRect:rect];
    g_in_image_draw = previous;
}

static void dk6_ui_image_draw_at_point(UIImage *self, SEL _cmd, CGPoint point)
{
    if (!dk6_image_draw_active()) {
        tx_70(self, _cmd, point);
        return;
    }

    UIImage *replacement = dk6_cached_themed_image(self);
    if (replacement == nil || replacement == self) {
        tx_70(self, _cmd, point);
        return;
    }

    BOOL previous = g_in_image_draw;
    g_in_image_draw = YES;
    [replacement drawAtPoint:point];
    g_in_image_draw = previous;
}

static void dk6_ui_image_draw_at_point_blend(UIImage *self, SEL _cmd, CGPoint point, CGBlendMode blend_mode,
                                             CGFloat alpha)
{
    if (!dk6_image_draw_active()) {
        tx_71(self, _cmd, point, blend_mode, alpha);
        return;
    }

    UIImage *replacement = dk6_cached_themed_image(self);
    if (replacement == nil || replacement == self) {
        tx_71(self, _cmd, point, blend_mode, alpha);
        return;
    }

    BOOL previous = g_in_image_draw;
    g_in_image_draw = YES;
    [replacement drawAtPoint:point blendMode:blend_mode alpha:alpha];
    g_in_image_draw = previous;
}

static UIBarStyle dk6_application_status_bar_style(UIApplication *self, SEL _cmd)
{
    if (darkos6_theme_enabled() && !darkos6_is_springboard)
        return UIBarStyleBlack;
    return tx_72(self, _cmd);
}

static void dk6_application_set_status_bar_style(UIApplication *self, SEL _cmd, UIBarStyle style)
{
    if (darkos6_theme_enabled() && !darkos6_is_springboard)
        style = UIBarStyleBlack;
    tx_73(self, _cmd, style);
}

static void dk6_application_set_status_bar_style_animated(UIApplication *self, SEL _cmd, UIBarStyle style,
                                                          BOOL animated)
{
    if (darkos6_theme_enabled() && !darkos6_is_springboard)
        style = UIBarStyleBlack;
    tx_74(self, _cmd, style, animated);
}

static void dk6_window_set_background_color(UIWindow *self, SEL _cmd, UIColor *color)
{
    if (color == nil || !darkos6_theme_enabled() || darkos6_is_springboard
        || !(darkos6_is_photos || darkos6_is_music)
        || [color isEqual:[UIColor clearColor]]
        || ![self isMemberOfClass:[UIWindow class]]
        || [self windowLevel] != UIWindowLevelNormal) {
        tx_75(self, _cmd, color);
        return;
    }

    UIWindow *key_window = [[UIApplication sharedApplication] keyWindow];
    if (key_window == self)
        tx_75(self, _cmd, darkos6_color_panel());
    else
        tx_75(self, _cmd, color);
}

static void dk6_window_become_key(UIWindow *self, SEL _cmd)
{
    tx_76(self, _cmd);

    if (!darkos6_theme_enabled() || darkos6_is_springboard)
        return;
    if ([self windowLevel] != UIWindowLevelNormal)
        return;
    if ([dk6_class_name(self) isEqualToString:@"UITextEffectsWindow"])
        return;

    tx_75(self, @selector(setBackgroundColor:), darkos6_color_panel());
    if (darkos6_is_notes || darkos6_is_calendar || darkos6_is_addressbook || darkos6_is_music)
        dk6_apply_theme_to_window(self);
}

static void dk6_layer_set_border_color(CALayer *self, SEL _cmd, CGColorRef color)
{
    if (color != NULL && darkos6_theme_enabled() && !darkos6_is_springboard) {
        UIColor *border = [UIColor colorWithCGColor:color];
        if ([border isEqual:[UIColor whiteColor]] || dk6_color_is_light(border)) {
            // contacts paints every field border white, the panel has none
            if (darkos6_is_reminders) {
                tx_77(self, _cmd, [[UIColor clearColor] CGColor]);
                return;
            }
            // the music player keeps a border but it has to be a panel line
            if (darkos6_is_music) {
                tx_77(self, _cmd, [darkos6_color_panel_alt() CGColor]);
                return;
            }
        }
    }
    tx_77(self, _cmd, color);
}

static void dk6_layer_set_border_width(CALayer *self, SEL _cmd, CGFloat width)
{
    if (width > 0 && darkos6_theme_enabled() && !darkos6_is_springboard) {
        CGColorRef color = [self borderColor];
        if (color != NULL) {
            UIColor *border = [UIColor colorWithCGColor:color];
            if ([border isEqual:[UIColor whiteColor]] || dk6_color_is_light(border)) {
                if (darkos6_is_reminders) {
                    tx_78(self, _cmd, 0);
                    return;
                }
                if (darkos6_is_music)
                    [self setBorderColor:[darkos6_color_panel_alt() CGColor]];
            }
        }
    }
    tx_78(self, _cmd, width);
}

static void dk6_ui_view_set_background_color(UIView *self, SEL _cmd, UIColor *color)
{
    if (color == nil || !darkos6_theme_enabled() || darkos6_is_springboard
        || [color isEqual:[UIColor clearColor]]) {
        tx_79(self, _cmd, color);
        return;
    }

    // windows and controls paint their own chrome
    if ([self isKindOfClass:[UIWindow class]] || dk6_view_inside_control(self)) {
        tx_79(self, _cmd, color);
        return;
    }

    // labels and settings headers sit on the panel, not on their own fill
    if ([self isKindOfClass:[UILabel class]] || dk6_view_is_prefs_header(self)) {
        tx_79(self, _cmd, [UIColor clearColor]);
        return;
    }

    UIView *superview = [self superview];
    if ([superview isKindOfClass:[UITableViewCell class]]) {
        UITableViewCell *cell = (UITableViewCell *)superview;
        UIView *background = [cell backgroundView];
        if (background != nil && [background tag] == 0x232A) {
            tx_79(self, _cmd, [UIColor clearColor]);
            return;
        }
        // a grouped cell places its background view at a section location
        if ([cell respondsToSelector:@selector(sectionLocation)]
            && [cell performSelector:@selector(sectionLocation)] != nil) {
            tx_79(self, _cmd, [UIColor clearColor]);
            return;
        }
    }

    BOOL book = darkos6_is_calendar || darkos6_is_addressbook;
    if (book && dk6_view_is_book_surface(self)
        && ([self isKindOfClass:[UITableView class]] || [self isKindOfClass:[UIScrollView class]])) {
        tx_79(self, _cmd, [UIColor clearColor]);
        return;
    }

    // textured colours are the old paper backgrounds and are always replaced
    CGColorRef cg = [color CGColor];
    if (cg != NULL && CGColorGetPattern(cg) != NULL) {
        tx_79(self, _cmd, book && dk6_view_is_book_surface(self) ? [UIColor clearColor]
                                                               : darkos6_color_panel());
        return;
    }

    if (!dk6_color_needs_panel(color)) {
        tx_79(self, _cmd, color);
        return;
    }

    if (book && dk6_view_is_book_surface(self)) {
        tx_79(self, _cmd, [UIColor clearColor]);
        return;
    }

    if ([self isKindOfClass:[UIScrollView class]] || dk6_view_is_navigation_container(self))
        tx_79(self, _cmd, darkos6_color_panel());
    else
        tx_79(self, _cmd, darkos6_color_panel_alt());
}

static void dk6_ui_view_did_move_to_superview(UIView *self, SEL _cmd)
{
    tx_80(self, _cmd);

    if (!darkos6_theme_enabled() || darkos6_is_springboard)
        return;
    if ([self superview] == nil)
        return;

    if (dk6_view_is_navigation_container(self))
        [self setBackgroundColor:darkos6_color_panel()];
    if (dk6_view_is_prefs_header(self))
        dk6_theme_header_view(self);
}

static void dk6_ui_view_draw_rect(UIView *self, SEL _cmd, CGRect rect)
{
    if (!darkos6_theme_enabled() || darkos6_is_springboard
        || dk6_view_is_web_browser(self) || dk6_view_inside_control(self)) {
        tx_81(self, _cmd, rect);
        return;
    }

    BOOL previous = g_in_view_draw;
    g_in_view_draw = dk6_image_surface_process() ? YES : NO;
    tx_81(self, _cmd, rect);
    g_in_view_draw = previous;
}

static void dk6_scroll_view_set_indicator_style(UIScrollView *self, SEL _cmd, UIScrollViewIndicatorStyle style)
{
    if (darkos6_theme_enabled() && !darkos6_is_springboard)
        style = UIScrollViewIndicatorStyleWhite;
    tx_82(self, _cmd, style);
}

static void dk6_scroll_view_did_move_to_window(UIScrollView *self, SEL _cmd)
{
    tx_83(self, _cmd);

    if (!darkos6_theme_enabled() || darkos6_is_springboard || [self window] == nil)
        return;

    [self setIndicatorStyle:UIScrollViewIndicatorStyleWhite];

    UIColor *background = [self backgroundColor];
    if ((darkos6_is_calendar || darkos6_is_addressbook) && dk6_view_is_book_surface(self)) {
        if (![background isEqual:[UIColor clearColor]])
            [self setBackgroundColor:[UIColor clearColor]];
        return;
    }

    if (background == darkos6_color_panel() || background == darkos6_color_panel_alt()
        || [background isEqual:[UIColor clearColor]])
        return;

    // preferences and safari leave the scroll view without a fill, which would
    // otherwise keep the default white surface
    BOOL empty_chrome = background == nil && (darkos6_is_preferences || darkos6_is_safari)
        && !dk6_view_inside_control(self);
    if (dk6_view_has_light_background(self) || empty_chrome)
        [self setBackgroundColor:darkos6_color_panel()];
}

const dk6_hook_t *dk6_window_hooks(size_t *count)
{
    static const dk6_hook_t hooks[] = {
        { "UIImage", "drawInRect:", (IMP)dk6_ui_image_draw_in_rect, (IMP *)&tx_67 },
        { "UIImage", "drawInRect:blendMode:alpha:", (IMP)dk6_ui_image_draw_in_rect_blend, (IMP *)&tx_68 },
        { "UIImage", "drawAsPatternInRect:", (IMP)dk6_ui_image_draw_as_pattern, (IMP *)&tx_69 },
        { "UIImage", "drawAtPoint:", (IMP)dk6_ui_image_draw_at_point, (IMP *)&tx_70 },
        { "UIImage", "drawAtPoint:blendMode:alpha:", (IMP)dk6_ui_image_draw_at_point_blend, (IMP *)&tx_71 },
        { "UIApplication", "statusBarStyle", (IMP)dk6_application_status_bar_style, (IMP *)&tx_72 },
        { "UIApplication", "setStatusBarStyle:", (IMP)dk6_application_set_status_bar_style, (IMP *)&tx_73 },
        { "UIApplication", "setStatusBarStyle:animated:", (IMP)dk6_application_set_status_bar_style_animated,
          (IMP *)&tx_74 },
        { "UIWindow", "setBackgroundColor:", (IMP)dk6_window_set_background_color, (IMP *)&tx_75 },
        { "UIWindow", "becomeKeyWindow", (IMP)dk6_window_become_key, (IMP *)&tx_76 },
        { "CALayer", "setBorderColor:", (IMP)dk6_layer_set_border_color, (IMP *)&tx_77 },
        { "CALayer", "setBorderWidth:", (IMP)dk6_layer_set_border_width, (IMP *)&tx_78 },
        { "UIView", "setBackgroundColor:", (IMP)dk6_ui_view_set_background_color, (IMP *)&tx_79 },
        { "UIView", "didMoveToSuperview", (IMP)dk6_ui_view_did_move_to_superview, (IMP *)&tx_80 },
        { "UIView", "drawRect:", (IMP)dk6_ui_view_draw_rect, (IMP *)&tx_81 },
        { "UIScrollView", "setIndicatorStyle:", (IMP)dk6_scroll_view_set_indicator_style, (IMP *)&tx_82 },
        { "UIScrollView", "didMoveToWindow", (IMP)dk6_scroll_view_did_move_to_window, (IMP *)&tx_83 },
    };

    if (count != NULL)
        *count = sizeof(hooks) / sizeof(hooks[0]);
    return hooks;
}
