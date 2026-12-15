// shared theming engine
// the original repeated the same decisions inside the springboard, table and
// canvas hooks; one implementation keeps every surface consistent

#import "darkos6.h"
#import "darkos6_rules.h"
#import "darkos6_engine.h"
#import "darkos6_image.h"

static const NSInteger kIconOverlayTag = 9001;

#pragma mark - colour adaptation

// returns nil when the colour is already dark enough to keep
UIColor *dk6_adapted_color(UIColor *color)
{
    if (color == nil)
        return nil;

    CGColorRef cg = [color CGColor];
    if (cg == NULL)
        return nil;
    if (CGColorGetPattern(cg) != NULL)
        return darkos6_color_panel();

    size_t count = CGColorGetNumberOfComponents(cg);
    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL || count < 2)
        return nil;

    CGFloat red, green, blue, alpha;
    if (count >= 4) {
        red = components[0];
        green = components[1];
        blue = components[2];
        alpha = components[3];
    } else {
        red = green = blue = components[0];
        alpha = components[1];
    }

    if (alpha < 0.02f)
        return nil;

    // luma decides whether the surface reads as light
    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    if (luma < 0.62f)
        return nil;

    // keep the hue of tinted surfaces instead of flattening everything to grey
    if (red > green + 0.06f && red > blue + 0.06f)
        return [UIColor colorWithRed:0.18f green:0.11f blue:0.12f alpha:alpha];
    if (green > red + 0.06f && green > blue + 0.04f)
        return [UIColor colorWithRed:0.10f green:0.17f blue:0.12f alpha:alpha];
    if (blue > red + 0.06f && blue > green + 0.04f)
        return [UIColor colorWithRed:0.10f green:0.13f blue:0.20f alpha:alpha];

    return [UIColor colorWithRed:0.f green:0.f blue:0.f alpha:alpha];
}

BOOL dk6_color_is_light(UIColor *color)
{
    CGColorRef cg = [color CGColor];
    if (cg == NULL || CGColorGetNumberOfComponents(cg) < 2)
        return NO;

    const CGFloat *components = CGColorGetComponents(cg);
    CGFloat luma;
    if (CGColorGetNumberOfComponents(cg) >= 4)
        luma = 0.299f * components[0] + 0.587f * components[1] + 0.114f * components[2];
    else
        luma = components[0];
    return luma > 0.62f;
}

#pragma mark - images

// the original analyzed the pixels to decide how far to darken
UIImage *dk6_darkened_image(UIImage *image, CGFloat amount)
{
    (void)amount;
    return dk6_darken_image(image, NO, dk6_image_max_analysis_pixels());
}

#pragma mark - springboard icons

BOOL dk6_is_folder_or_newsstand(id view)
{
    if (view == nil)
        return NO;
    return dk6_is_kind_of(view, "SBFolderIconView")
        || dk6_is_kind_of(view, "SBNewsstandIconView")
        || dk6_is_kind_of(view, "SBFolderIconImageView");
}

static void remove_icon_overlay(id view)
{
    UIView *overlay = [view viewWithTag:kIconOverlayTag];
    if (overlay != nil)
        [overlay removeFromSuperview];
}

// applies the icon tint to one image view
void dk6_theme_icon_image_view(id image_view)
{
    if (image_view == nil || ![image_view isKindOfClass:[UIView class]])
        return;

    remove_icon_overlay(image_view);

    if (!darkos6_theme_enabled() || !darkos6_icon_tint_enabled())
        return;
    if (dk6_is_folder_or_newsstand(image_view))
        return;

    CGFloat intensity = darkos6_icon_tint_intensity();
    if (intensity <= 0.01f)
        return;

    UIView *overlay = [[UIView alloc] initWithFrame:[image_view bounds]];
    [overlay setTag:kIconOverlayTag];
    [overlay setBackgroundColor:[UIColor blackColor]];
    [overlay setAlpha:intensity];
    [overlay setUserInteractionEnabled:NO];
    [overlay setAutoresizingMask:(UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight)];
    [image_view addSubview:overlay];
    [overlay release];
}

// finds every icon image inside an icon view and themes it
void dk6_theme_icon_view(id view)
{
    if (view == nil)
        return;

    if (!darkos6_theme_enabled()) {
        remove_icon_overlay(view);
        return;
    }

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews) {
        if (dk6_is_kind_of(sub, "SBIconImageView"))
            dk6_theme_icon_image_view(sub);
    }
}

#pragma mark - icon labels

void dk6_hide_icon_labels(id view)
{
    if (view == nil || !darkos6_theme_enabled())
        return;

    BOOL hide = darkos6_hide_labels();

    if ([view respondsToSelector:@selector(setLabelHidden:)])
        [view performSelector:@selector(setLabelHidden:) withObject:(id)(hide ? (void *)1 : (void *)0)];
    if ([view respondsToSelector:@selector(labelView)]) {
        id label = [view performSelector:@selector(labelView)];
        if (label != nil) {
            [(UIView *)label setHidden:hide];
            [(UIView *)label setAlpha:hide ? 0 : 1];
        }
    }

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews) {
        NSString *name = dk6_class_name(sub);
        if ([name rangeOfString:@"Label"].location == NSNotFound)
            continue;
        [sub setHidden:hide];
        [sub setAlpha:hide ? 0 : 1];
    }
}

#pragma mark - window pass

static void apply_to_view(UIView *view, unsigned depth);

static void apply_to_layer(CALayer *layer)
{
    if (layer == nil)
        return;
    UIColor *layer_color = [layer backgroundColor];
    if (layer_color == nil)
        return;
    UIColor *background = layer_color;
    UIColor *adapted = dk6_adapted_color(background);
    if (adapted != nil)
        [layer setBackgroundColor:adapted];
}

static void apply_to_view(UIView *view, unsigned depth)
{
    if (view == nil || depth > 24)
        return;

    if ([view isKindOfClass:[UITableView class]]) {
        UITableView *table = (UITableView *)view;
        [table setBackgroundColor:darkos6_color_panel()];
        [table setSeparatorColor:darkos6_color_panel_alt()];
    } else if ([view isKindOfClass:[UILabel class]]) {
        UILabel *label = (UILabel *)view;
        if (!dk6_is_kind_of(view, "UINavigationItemView"))
            [label setTextColor:darkos6_color_text_primary()];
    } else if ([view isKindOfClass:[UIView class]]) {
        UIColor *background = [view backgroundColor];
        UIColor *adapted = dk6_adapted_color(background);
        if (adapted != nil && ![view isKindOfClass:[UISwitch class]]
            && ![view isKindOfClass:[UISlider class]])
            [view setBackgroundColor:adapted];
    }

    if ([view respondsToSelector:@selector(layer)])
        apply_to_layer([view layer]);

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews)
        apply_to_view(sub, depth + 1);
}

void dk6_apply_theme_to_window(UIWindow *window)
{
    if (window == nil)
        return;

    if (darkos6_theme_enabled()) {
        [window setBackgroundColor:darkos6_color_panel()];
        apply_to_view(window, 0);
    }
    [window setNeedsLayout];
}

#pragma mark - refresh pass

// re-applies every normal level window, the original walked the window list once
void darkos6_refresh_windows(void)
{
    static BOOL running;
    if (running)
        return;
    running = YES;

    UIApplication *application = [UIApplication sharedApplication];
    NSArray *windows = [application windows];
    for (UIWindow *window in windows) {
        if ([window windowLevel] != UIWindowLevelNormal) {
            [window setNeedsLayout];
            continue;
        }
        if (darkos6_theme_enabled())
            dk6_apply_theme_to_window(window);
        else
            [window setNeedsLayout];
    }

    running = NO;
}
