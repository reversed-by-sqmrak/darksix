// calayer and uiview surfaces reached by mediaplayer and springboard drawing
// the original substituted calm, light fills with palette tones before drawing

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"
#import "darkos6_rules.h"
#import "darkos6_substrate.h"
#import <QuartzCore/QuartzCore.h>

// original implementations, one slot per decompiled callback
static IMP cl_30ac0;
static IMP cl_30d9c;
static IMP cl_31364;
static IMP cl_31720;
static IMP cl_31e64;
static IMP cl_32514;

// the original guarded the substituted call so a palette colour could not recurse
static BOOL cl_substituting;

static UIView *dk6_layer_view(CALayer *layer)
{
    id delegate = [layer delegate];
    if ([delegate isKindOfClass:[UIView class]])
        return delegate;

    CALayer *current = [layer superlayer];
    for (unsigned depth = 0; current != nil && depth < 4; depth++) {
        delegate = [current delegate];
        if ([delegate isKindOfClass:[UIView class]])
            return delegate;
        current = [current superlayer];
    }
    return nil;
}

static BOOL dk6_color_components(UIColor *color, CGFloat *red, CGFloat *green, CGFloat *blue, CGFloat *alpha)
{
    if (color == nil)
        return NO;
    CGColorRef cg = [color CGColor];
    if (cg == NULL)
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
    } else {
        *red = *green = *blue = components[0];
        *alpha = components[1];
    }
    return YES;
}

static UIColor *dk6_color_with_alpha(UIColor *color, CGFloat alpha)
{
    CGFloat red, green, blue, old_alpha;
    if (!dk6_color_components(color, &red, &green, &blue, &old_alpha))
        return color;
    return [UIColor colorWithRed:red green:green blue:blue alpha:alpha];
}

// the original only replaced surfaces that read as light and nearly grey
static BOOL dk6_color_is_calm_light(UIColor *color, CGFloat min_luma, CGFloat max_spread, CGFloat min_alpha)
{
    CGFloat red, green, blue, alpha;
    if (!dk6_color_components(color, &red, &green, &blue, &alpha))
        return NO;
    if (alpha <= min_alpha)
        return NO;

    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    if (luma <= min_luma)
        return NO;

    CGFloat low = fminf(red, fminf(green, blue));
    CGFloat high = fmaxf(red, fmaxf(green, blue));
    return (high - low) <= max_spread;
}

static void dk6_layer_set_border_color(CALayer *self, SEL _cmd, CGColorRef color)
{
    if (color == NULL || cl_substituting || !darkos6_theme_enabled()) {
        ((void (*)(id, SEL, CGColorRef))cl_30ac0)(self, _cmd, color);
        return;
    }

    UIView *view = dk6_layer_view(self);
    if (dk6_view_is_web_browser(view) || dk6_view_is_in_titles_view(view) || dk6_view_is_control(view)) {
        ((void (*)(id, SEL, CGColorRef))cl_30ac0)(self, _cmd, color);
        return;
    }

    UIColor *current = [UIColor colorWithCGColor:color];
    if (dk6_color_is_calm_light(current, 0.55f, 0.18f, 0.08f))
        color = [darkos6_color_panel_highlight() CGColor];

    cl_substituting = YES;
    ((void (*)(id, SEL, CGColorRef))cl_30ac0)(self, _cmd, color);
    cl_substituting = NO;
}

static void dk6_layer_set_background_color(CALayer *self, SEL _cmd, CGColorRef color)
{
    if (color == NULL || cl_substituting || !darkos6_theme_enabled()) {
        ((void (*)(id, SEL, CGColorRef))cl_30d9c)(self, _cmd, color);
        return;
    }

    UIView *view = dk6_layer_view(self);
    if (view != nil) {
        BOOL keep = dk6_view_is_web_browser(view)
            || dk6_view_is_in_titles_view(view)
            || dk6_view_is_control(view)
            || dk6_view_is_navigation_container(view)
            || [view isKindOfClass:[UILabel class]]
            || [view isKindOfClass:[UIWindow class]]
            || ([view isKindOfClass:[UIImageView class]] && !dk6_view_is_music_drawn_header(view));
        if (keep) {
            ((void (*)(id, SEL, CGColorRef))cl_30d9c)(self, _cmd, color);
            return;
        }
    }

    UIColor *current = [UIColor colorWithCGColor:color];
    if (!dk6_color_is_calm_light(current, 0.58f, 0.16f, 0.08f)) {
        ((void (*)(id, SEL, CGColorRef))cl_30d9c)(self, _cmd, color);
        return;
    }

    CGRect bounds = [self bounds];
    CGFloat width = bounds.size.width;
    CGFloat height = bounds.size.height;
    UIColor *replacement = nil;

    // hairline separators keep the lighter panel tone
    if (width > 0 && width <= 4 && height >= 8) {
        replacement = darkos6_color_panel_highlight();
    } else if (width > 0 && width <= 8 && height > 0 && height <= 4) {
        replacement = darkos6_color_panel_highlight();
    } else if (width >= 20) {
        BOOL cell = dk6_is_kind_of(view, "UITableViewCell") || dk6_view_is_prefs_cell(view);
        replacement = cell ? darkos6_color_panel_alt() : darkos6_color_panel();
    }

    if (replacement == nil) {
        ((void (*)(id, SEL, CGColorRef))cl_30d9c)(self, _cmd, color);
        return;
    }

    cl_substituting = YES;
    ((void (*)(id, SEL, CGColorRef))cl_30d9c)(self, _cmd, [replacement CGColor]);
    cl_substituting = NO;
}

static void dk6_layer_set_contents(CALayer *self, SEL _cmd, id contents)
{
    if (contents == NULL || cl_substituting || !darkos6_theme_enabled()) {
        ((void (*)(id, SEL, id))cl_31364)(self, _cmd, contents);
        return;
    }

    UIView *view = dk6_layer_view(self);
    if (view == nil
        || dk6_view_is_web_browser(view)
        || dk6_view_is_in_titles_view(view)
        || dk6_view_is_control(view)
        || dk6_view_is_navigation_container(view)
        || [view isKindOfClass:[UILabel class]]
        || [view isKindOfClass:[UIWindow class]]
        || (!dk6_view_is_music_drawn_header(view) && [view isKindOfClass:[UIImageView class]])) {
        ((void (*)(id, SEL, id))cl_31364)(self, _cmd, contents);
        return;
    }

    NSString *name = dk6_class_name(view);
    if ([name rangeOfString:@"GridView"].location != NSNotFound) {
        ((void (*)(id, SEL, id))cl_31364)(self, _cmd, contents);
        return;
    }

    if (CFGetTypeID((CFTypeRef)contents) != CGImageGetTypeID()) {
        ((void (*)(id, SEL, id))cl_31364)(self, _cmd, contents);
        return;
    }

    // oversized artwork is left alone so old devices do not re-decode it
    CGImageRef image = (CGImageRef)contents;
    BOOL header = dk6_view_is_music_drawn_header(view);
    if (!header && CGImageGetWidth(image) >= 129 && CGImageGetHeight(image) > 88) {
        ((void (*)(id, SEL, id))cl_31364)(self, _cmd, contents);
        return;
    }

    UIImage *source = [UIImage imageWithCGImage:image];
    UIImage *darkened = dk6_darkened_image(source, darkos6_intensity());
    if (darkened == nil || darkened == source) {
        ((void (*)(id, SEL, id))cl_31364)(self, _cmd, contents);
        return;
    }

    cl_substituting = YES;
    ((void (*)(id, SEL, id))cl_31364)(self, _cmd, (id)[darkened CGImage]);
    cl_substituting = NO;
}

static void dk6_gradient_set_colors(CAGradientLayer *self, SEL _cmd, NSArray *colors)
{
    if (colors == nil || [colors count] == 0 || cl_substituting || !darkos6_theme_enabled()) {
        ((void (*)(id, SEL, NSArray *))cl_31720)(self, _cmd, colors);
        return;
    }

    UIView *view = dk6_layer_view(self);
    if (dk6_view_is_web_browser(view) || dk6_view_is_in_titles_view(view) || dk6_view_is_control(view)) {
        ((void (*)(id, SEL, NSArray *))cl_31720)(self, _cmd, colors);
        return;
    }

    BOOL replaced = NO;
    NSMutableArray *substituted = [NSMutableArray arrayWithCapacity:[colors count]];
    for (id entry in colors) {
        if (![entry isKindOfClass:[UIColor class]]) {
            [substituted addObject:entry];
            continue;
        }
        UIColor *color = (UIColor *)entry;
        if (!dk6_color_is_calm_light(color, 0.48f, 0.16f, 0.05f)) {
            [substituted addObject:color];
            continue;
        }
        CGFloat red, green, blue, alpha;
        if (!dk6_color_components(color, &red, &green, &blue, &alpha)) {
            [substituted addObject:color];
            continue;
        }
        [substituted addObject:dk6_color_with_alpha(darkos6_color_panel_alt(), alpha)];
        replaced = YES;
    }

    if (!replaced) {
        ((void (*)(id, SEL, NSArray *))cl_31720)(self, _cmd, colors);
        return;
    }

    cl_substituting = YES;
    ((void (*)(id, SEL, NSArray *))cl_31720)(self, _cmd, substituted);
    cl_substituting = NO;
}

// every view lays out, so match the class name without building a string
static BOOL dk6_view_is_music_surface(UIView *view)
{
    if (view == nil)
        return NO;

    const char *name = class_getName([view class]);
    if (name == NULL)
        return NO;
    if (strncmp(name, "Music", 5) == 0 || strncmp(name, "IU", 2) == 0)
        return YES;

    // the remaining names are mediaplayer's own view classes
    if (!darkos6_is_music)
        return NO;

    return dk6_str_contains(name, "MusicTitles")
        || dk6_str_contains(name, "NavigationTab")
        || dk6_str_contains(name, "TabBar")
        || dk6_str_contains(name, "BottomBar")
        || dk6_str_contains(name, "SearchField")
        || dk6_str_contains(name, "PlaybackControls")
        || dk6_str_contains(name, "AlbumSection")
        || dk6_str_contains(name, "ContinueSearch")
        || dk6_str_contains(name, "ScalingFlip")
        || dk6_str_contains(name, "AlbumBack")
        || dk6_str_contains(name, "Wildcat");
}

// mediaplayer repaints scrolling surfaces on every layout, so theme this subtree
static void dk6_theme_surface(UIView *view, unsigned depth)
{
    if (view == nil || depth > 4)
        return;

    if ([view isKindOfClass:[UITableView class]]) {
        UITableView *table = (UITableView *)view;
        [table setBackgroundColor:darkos6_color_panel()];
        [table setSeparatorColor:darkos6_color_panel_alt()];
    } else if ([view isKindOfClass:[UILabel class]]) {
        [(UILabel *)view setTextColor:darkos6_color_text_primary()];
    } else {
        UIColor *adapted = dk6_adapted_color([view backgroundColor]);
        if (adapted != nil && ![view isKindOfClass:[UISwitch class]]
            && ![view isKindOfClass:[UISlider class]])
            [view setBackgroundColor:adapted];
    }

    for (UIView *sub in [view subviews])
        dk6_theme_surface(sub, depth + 1);
}

static void dk6_view_draw_layer(UIView *self, SEL _cmd, CALayer *layer, CGContextRef context)
{
    if (darkos6_theme_enabled()
        && dk6_view_is_music_surface(self)
        && ![self isKindOfClass:[UIImageView class]]
        && ![self isKindOfClass:[UISwitch class]]
        && ![self isKindOfClass:[UISlider class]]
        && ![self isKindOfClass:[UILabel class]]
        && !dk6_view_is_web_browser(self)
        && !dk6_view_is_in_titles_view(self)
        && !dk6_view_is_control(self)) {
        CGColorRef background = [layer backgroundColor];
        if (background != NULL) {
            UIColor *adapted = dk6_adapted_color([UIColor colorWithCGColor:background]);
            if (adapted != nil)
                [layer setBackgroundColor:[adapted CGColor]];
        }
    }
    ((void (*)(id, SEL, CALayer *, CGContextRef))cl_31e64)(self, _cmd, layer, context);
}

static void dk6_view_layout_subviews(UIView *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_32514)(self, _cmd);
    if (!darkos6_theme_enabled() || !dk6_view_is_music_surface(self))
        return;
    if (dk6_view_is_web_browser(self) || dk6_view_is_in_titles_view(self))
        return;
    dk6_theme_surface(self, 0);
}

static const dk6_hook_t dk6_calayer_table[] = {
    { "CALayer", "setBorderColor:", (IMP)dk6_layer_set_border_color, &cl_30ac0 },
    { "CALayer", "setBackgroundColor:", (IMP)dk6_layer_set_background_color, &cl_30d9c },
    { "CALayer", "setContents:", (IMP)dk6_layer_set_contents, &cl_31364 },
    { "CAGradientLayer", "setColors:", (IMP)dk6_gradient_set_colors, &cl_31720 },
    { "UIView", "drawLayer:inContext:", (IMP)dk6_view_draw_layer, &cl_31e64 },
    { "UIView", "layoutSubviews", (IMP)dk6_view_layout_subviews, &cl_32514 },
};

const dk6_hook_t *dk6_calayer_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(dk6_calayer_table) / sizeof(dk6_calayer_table[0]);
    return dk6_calayer_table;
}
