// colour and text drawing hooks for app processes
// the uicolor setters decide what the palette keeps, the draw hooks reuse the
// last colour each context was given because core graphics cannot read it back

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"

// a context carries one pending drawing colour, eight slots cover the nested
// drawing passes ios 6 makes while a table scrolls
#define DK6_TEXT_COLOR_SLOTS 8

typedef struct {
    CGContextRef context;
    CGFloat red;
    CGFloat green;
    CGFloat blue;
    CGFloat alpha;
    BOOL valid;
} dk6_text_color_slot;

static dk6_text_color_slot g_color_slots[DK6_TEXT_COLOR_SLOTS];
static unsigned g_color_slot_cursor;

// set while a draw hook runs, so the fill substitution does not nest
static BOOL g_in_text_draw;

static BOOL dk6_color_components(UIColor *color, CGFloat *red, CGFloat *green, CGFloat *blue, CGFloat *alpha)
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

static void dk6_color_store(CGContextRef context, UIColor *color)
{
    CGFloat red, green, blue, alpha;
    if (context == NULL || !dk6_color_components(color, &red, &green, &blue, &alpha))
        return;

    dk6_text_color_slot *slot = &g_color_slots[g_color_slot_cursor % DK6_TEXT_COLOR_SLOTS];
    g_color_slot_cursor++;
    slot->context = context;
    slot->red = red;
    slot->green = green;
    slot->blue = blue;
    slot->alpha = alpha;
    slot->valid = YES;
}

static BOOL dk6_color_lookup(CGContextRef context, CGFloat *red, CGFloat *green, CGFloat *blue, CGFloat *alpha)
{
    if (context == NULL)
        return NO;

    for (int i = 0; i < DK6_TEXT_COLOR_SLOTS; i++) {
        dk6_text_color_slot *slot = &g_color_slots[i];
        if (!slot->valid || slot->context != context)
            continue;
        *red = slot->red;
        *green = slot->green;
        *blue = slot->blue;
        *alpha = slot->alpha;
        return YES;
    }
    return NO;
}

// the original only themed custom drawn text in cydia and in the music player
static BOOL dk6_text_theme_active(void)
{
    if (!darkos6_theme_enabled() || darkos6_is_springboard)
        return NO;
    if (darkos6_is_cydia)
        return YES;
    if (darkos6_is_music)
        return darkos6_app_enabled([[NSBundle mainBundle] bundleIdentifier]);
    return NO;
}

static BOOL dk6_color_hook_active(void)
{
    return darkos6_theme_enabled() && !darkos6_is_springboard ? YES : NO;
}

// nil when the colour already suits the panel
static UIColor *dk6_light_replacement(UIColor *color, UIColor *panel)
{
    if (color == nil || panel == nil)
        return nil;

    CGColorRef cg = [color CGColor];
    if (cg == NULL)
        return nil;
    if (CGColorGetPattern(cg) != NULL)
        return panel;
    if (!dk6_color_is_light(color))
        return nil;

    // a translucent separator has to stay translucent on the panel
    CGFloat red, green, blue, alpha;
    if (!dk6_color_components(color, &red, &green, &blue, &alpha))
        return panel;
    if (alpha < 0.999f)
        return [panel colorWithAlphaComponent:alpha];
    return panel;
}

// dark text on the new panel becomes one of the palette text tones, keeping
// its alpha so disabled labels stay dim
static UIColor *dk6_text_replacement(CGFloat red, CGFloat green, CGFloat blue, CGFloat luma, CGFloat alpha)
{
    if (blue > red + 0.14f && blue > green + 0.10f)
        return [darkos6_color_accent() colorWithAlphaComponent:alpha];
    if (luma < 0.30f)
        return [darkos6_color_text_primary() colorWithAlphaComponent:alpha];
    if (luma < 0.45f)
        return [darkos6_color_text_secondary() colorWithAlphaComponent:alpha];
    return [darkos6_color_text_tertiary() colorWithAlphaComponent:alpha];
}

// the palette tone for one attributed foreground colour, nil when it fits
static UIColor *dk6_attributed_replacement(id value)
{
    if (![value isKindOfClass:[UIColor class]])
        return nil;

    CGFloat red, green, blue, alpha;
    if (!dk6_color_components(value, &red, &green, &blue, &alpha))
        return nil;
    if (alpha <= 0.05f)
        return nil;

    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    if (luma >= 0.55f)
        return nil;
    return dk6_text_replacement(red, green, blue, luma, alpha);
}

// runs with explicit dark attributes bypass the context fill, so they are
// rewritten on a copy before the original draw runs
static NSAttributedString *dk6_themed_attributed_string(NSAttributedString *text)
{
    NSUInteger length = [text length];
    if (length == 0)
        return nil;

    __block BOOL needs_recolour = NO;
    [text enumerateAttribute:NSForegroundColorAttributeName
                     inRange:NSMakeRange(0, length)
                     options:0
                  usingBlock:^(id value, NSRange range, BOOL *stop) {
        if (dk6_attributed_replacement(value) != nil) {
            needs_recolour = YES;
            *stop = YES;
        }
    }];
    if (!needs_recolour)
        return nil;

    NSMutableAttributedString *copy = [[text mutableCopy] autorelease];
    [copy enumerateAttribute:NSForegroundColorAttributeName
                     inRange:NSMakeRange(0, length)
                     options:0
                  usingBlock:^(id value, NSRange range, BOOL *stop) {
        UIColor *replacement = dk6_attributed_replacement(value);
        if (replacement != nil)
            [copy addAttribute:NSForegroundColorAttributeName value:replacement range:range];
    }];
    return copy;
}

// replaces the context fill when the pending text colour is too dark for the
// panel, returns the colour that has to be put back afterwards
static BOOL dk6_prepare_text_fill(CGContextRef context, CGFloat saved[4])
{
    if (context == NULL || g_in_text_draw || !dk6_text_theme_active())
        return NO;
    // the original only touched the fill from the main thread
    if (![NSThread isMainThread])
        return NO;

    CGFloat red, green, blue, alpha;
    if (!dk6_color_lookup(context, &red, &green, &blue, &alpha))
        return NO;
    if (alpha <= 0.05f)
        return NO;

    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    if (luma >= 0.55f)
        return NO;

    UIColor *replacement = dk6_text_replacement(red, green, blue, luma, alpha);
    CGFloat new_red, new_green, new_blue, new_alpha;
    if (!dk6_color_components(replacement, &new_red, &new_green, &new_blue, &new_alpha))
        return NO;

    saved[0] = red;
    saved[1] = green;
    saved[2] = blue;
    saved[3] = alpha;
    CGContextSetRGBFillColor(context, new_red, new_green, new_blue, alpha);
    return YES;
}

static void dk6_restore_text_fill(CGContextRef context, BOOL adapted, const CGFloat saved[4])
{
    if (!adapted || context == NULL)
        return;
    CGContextSetRGBFillColor(context, saved[0], saved[1], saved[2], saved[3]);
}

static void dk6_ui_color_set(id self, SEL _cmd, UIColor *color);
static void dk6_ui_color_set_fill(id self, SEL _cmd, UIColor *color);
static void dk6_ui_color_set_stroke(id self, SEL _cmd, UIColor *color);
static void dk6_attributed_draw_in_rect(NSAttributedString *self, SEL _cmd, CGRect rect);
static void dk6_attributed_draw_at_point(NSAttributedString *self, SEL _cmd, CGPoint point);
static CGSize dk6_string_draw_in_rect_font(NSString *self, SEL _cmd, CGRect rect, UIFont *font);
static CGSize dk6_string_draw_in_rect_font_mode(NSString *self, SEL _cmd, CGRect rect, UIFont *font,
                                               UILineBreakMode mode);
static CGSize dk6_string_draw_in_rect_font_mode_alignment(NSString *self, SEL _cmd, CGRect rect, UIFont *font,
                                                          UILineBreakMode mode, UITextAlignment alignment);
static CGSize dk6_string_draw_at_point_font(NSString *self, SEL _cmd, CGPoint point, UIFont *font);
static CGSize dk6_string_draw_at_point_width_font_mode(NSString *self, SEL _cmd, CGPoint point, CGFloat width,
                                                       UIFont *font, UILineBreakMode mode);
static CGSize dk6_string_draw_at_point_width_font_size(NSString *self, SEL _cmd, CGPoint point, CGFloat width,
                                                       UIFont *font, CGFloat fontSize, UILineBreakMode mode,
                                                       UIBaselineAdjustment adjustment);
static CGSize dk6_string_draw_at_point_width_font_min_size(NSString *self, SEL _cmd, CGPoint point, CGFloat width,
                                                           UIFont *font, CGFloat minFontSize,
                                                           CGFloat *actualFontSize, UILineBreakMode mode,
                                                           UIBaselineAdjustment adjustment);

static void (*tx_55)(id, SEL, UIColor *);
static void (*tx_56)(id, SEL, UIColor *);
static void (*tx_57)(id, SEL, UIColor *);
static void (*tx_58)(id, SEL, CGRect);
static void (*tx_59)(id, SEL, CGPoint);
static CGSize (*tx_60)(id, SEL, CGRect, UIFont *);
static CGSize (*tx_61)(id, SEL, CGRect, UIFont *, UILineBreakMode);
static CGSize (*tx_62)(id, SEL, CGRect, UIFont *, UILineBreakMode, UITextAlignment);
static CGSize (*tx_63)(id, SEL, CGPoint, UIFont *);
static CGSize (*tx_64)(id, SEL, CGPoint, CGFloat, UIFont *, UILineBreakMode);
static CGSize (*tx_65)(id, SEL, CGPoint, CGFloat, UIFont *, CGFloat, UILineBreakMode, UIBaselineAdjustment);
static CGSize (*tx_66)(id, SEL, CGPoint, CGFloat, UIFont *, CGFloat, CGFloat *, UILineBreakMode,
                       UIBaselineAdjustment);

static void dk6_ui_color_set(id self, SEL _cmd, UIColor *color)
{
    if (dk6_color_hook_active()) {
        UIColor *replacement = g_in_text_draw ? nil : dk6_light_replacement(color, darkos6_color_panel());
        // the draw hooks must remember the colour the context really receives
        if ([NSThread isMainThread])
            dk6_color_store(UIGraphicsGetCurrentContext(), replacement != nil ? replacement : color);
        if (replacement != nil) {
            tx_55(self, _cmd, replacement);
            return;
        }
    }
    tx_55(self, _cmd, color);
}

static void dk6_ui_color_set_fill(id self, SEL _cmd, UIColor *color)
{
    if (dk6_color_hook_active()) {
        UIColor *replacement = g_in_text_draw ? nil : dk6_light_replacement(color, darkos6_color_panel());
        if ([NSThread isMainThread])
            dk6_color_store(UIGraphicsGetCurrentContext(), replacement != nil ? replacement : color);
        if (replacement != nil) {
            tx_56(self, _cmd, replacement);
            return;
        }
    }
    tx_56(self, _cmd, color);
}

static void dk6_ui_color_set_stroke(id self, SEL _cmd, UIColor *color)
{
    if (dk6_color_hook_active() && !g_in_text_draw) {
        UIColor *replacement = dk6_light_replacement(color, darkos6_color_panel_alt());
        if (replacement != nil) {
            tx_57(self, _cmd, replacement);
            return;
        }
    }
    tx_57(self, _cmd, color);
}

static void dk6_attributed_draw_in_rect(NSAttributedString *self, SEL _cmd, CGRect rect)
{
    NSAttributedString *themed = dk6_text_theme_active() ? dk6_themed_attributed_string(self) : nil;
    [themed retain];
    NSAttributedString *target = themed != nil ? themed : self;

    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    tx_58(target, _cmd, rect);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    [themed release];
}

static void dk6_attributed_draw_at_point(NSAttributedString *self, SEL _cmd, CGPoint point)
{
    NSAttributedString *themed = dk6_text_theme_active() ? dk6_themed_attributed_string(self) : nil;
    [themed retain];
    NSAttributedString *target = themed != nil ? themed : self;

    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    tx_59(target, _cmd, point);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    [themed release];
}

static CGSize dk6_string_draw_in_rect_font(NSString *self, SEL _cmd, CGRect rect, UIFont *font)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_60(self, _cmd, rect, font);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

static CGSize dk6_string_draw_in_rect_font_mode(NSString *self, SEL _cmd, CGRect rect, UIFont *font,
                                               UILineBreakMode mode)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_61(self, _cmd, rect, font, mode);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

static CGSize dk6_string_draw_in_rect_font_mode_alignment(NSString *self, SEL _cmd, CGRect rect, UIFont *font,
                                                          UILineBreakMode mode, UITextAlignment alignment)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_62(self, _cmd, rect, font, mode, alignment);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

static CGSize dk6_string_draw_at_point_font(NSString *self, SEL _cmd, CGPoint point, UIFont *font)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_63(self, _cmd, point, font);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

static CGSize dk6_string_draw_at_point_width_font_mode(NSString *self, SEL _cmd, CGPoint point, CGFloat width,
                                                       UIFont *font, UILineBreakMode mode)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_64(self, _cmd, point, width, font, mode);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

static CGSize dk6_string_draw_at_point_width_font_size(NSString *self, SEL _cmd, CGPoint point, CGFloat width,
                                                       UIFont *font, CGFloat fontSize, UILineBreakMode mode,
                                                       UIBaselineAdjustment adjustment)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_65(self, _cmd, point, width, font, fontSize, mode, adjustment);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

static CGSize dk6_string_draw_at_point_width_font_min_size(NSString *self, SEL _cmd, CGPoint point, CGFloat width,
                                                           UIFont *font, CGFloat minFontSize,
                                                           CGFloat *actualFontSize, UILineBreakMode mode,
                                                           UIBaselineAdjustment adjustment)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGFloat saved[4] = {0, 0, 0, 0};
    BOOL adapted = dk6_prepare_text_fill(context, saved);

    BOOL previous = g_in_text_draw;
    g_in_text_draw = YES;
    CGSize size = tx_66(self, _cmd, point, width, font, minFontSize, actualFontSize, mode, adjustment);
    g_in_text_draw = previous;

    dk6_restore_text_fill(context, adapted, saved);
    return size;
}

const dk6_hook_t *dk6_text_hooks(size_t *count)
{
    static const dk6_hook_t hooks[] = {
        { "UIColor", "set", (IMP)dk6_ui_color_set, (IMP *)&tx_55 },
        { "UIColor", "setFill", (IMP)dk6_ui_color_set_fill, (IMP *)&tx_56 },
        { "UIColor", "setStroke", (IMP)dk6_ui_color_set_stroke, (IMP *)&tx_57 },
        { "NSAttributedString", "drawInRect:", (IMP)dk6_attributed_draw_in_rect, (IMP *)&tx_58 },
        { "NSAttributedString", "drawAtPoint:", (IMP)dk6_attributed_draw_at_point, (IMP *)&tx_59 },
        { "NSString", "drawInRect:withFont:", (IMP)dk6_string_draw_in_rect_font, (IMP *)&tx_60 },
        { "NSString", "drawInRect:withFont:lineBreakMode:", (IMP)dk6_string_draw_in_rect_font_mode,
          (IMP *)&tx_61 },
        { "NSString", "drawInRect:withFont:lineBreakMode:alignment:",
          (IMP)dk6_string_draw_in_rect_font_mode_alignment, (IMP *)&tx_62 },
        { "NSString", "drawAtPoint:withFont:", (IMP)dk6_string_draw_at_point_font, (IMP *)&tx_63 },
        { "NSString", "drawAtPoint:forWidth:withFont:lineBreakMode:",
          (IMP)dk6_string_draw_at_point_width_font_mode, (IMP *)&tx_64 },
        { "NSString", "drawAtPoint:forWidth:withFont:fontSize:lineBreakMode:baselineAdjustment:",
          (IMP)dk6_string_draw_at_point_width_font_size, (IMP *)&tx_65 },
        { "NSString",
          "drawAtPoint:forWidth:withFont:minFontSize:actualFontSize:lineBreakMode:baselineAdjustment:",
          (IMP)dk6_string_draw_at_point_width_font_min_size, (IMP *)&tx_66 },
    };

    if (count != NULL)
        *count = sizeof(hooks) / sizeof(hooks[0]);
    return hooks;
}
