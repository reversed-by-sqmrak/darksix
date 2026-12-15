// CoreGraphics function hooks
// the original wrapped the fill and stroke setters so drawn textures follow the palette

#import "darkos6.h"
#import "darkos6_engine.h"
#import "darkos6_substrate.h"
#import <CoreGraphics/CoreGraphics.h>

typedef void (*dk6_rgba_fn)(CGContextRef context, CGFloat red, CGFloat green, CGFloat blue, CGFloat alpha);
typedef void (*dk6_gray_fn)(CGContextRef context, CGFloat gray, CGFloat alpha);
typedef void (*dk6_color_fn)(CGContextRef context, CGColorRef color);
typedef void (*dk6_fill_rect_fn)(CGContextRef context, CGRect rect);
typedef void (*dk6_fill_rects_fn)(CGContextRef context, const CGRect *rects, size_t count);
typedef void (*dk6_fill_path_fn)(CGContextRef context);
typedef CGGradientRef (*dk6_gradient_components_fn)(CGColorSpaceRef space, const CGFloat *components,
                                                    const CGFloat *locations, size_t count);
typedef CGGradientRef (*dk6_gradient_colors_fn)(CGColorSpaceRef space, CFArrayRef colors,
                                                const CGFloat *locations);
typedef void (*dk6_shadow_fn)(CGContextRef context, CGSize offset, CGFloat blur, CGColorRef color);

static dk6_rgba_fn orig_set_rgb_fill;
static dk6_rgba_fn orig_set_rgb_stroke;
static dk6_gray_fn orig_set_gray_fill;
static dk6_gray_fn orig_set_gray_stroke;
static dk6_color_fn orig_set_fill_color;
static dk6_color_fn orig_set_stroke_color;
static dk6_fill_rect_fn orig_fill_rect;
static dk6_fill_rects_fn orig_fill_rects;
static dk6_fill_path_fn orig_fill_path;
static dk6_fill_path_fn orig_eo_fill_path;
static dk6_gradient_components_fn orig_gradient_components;
static dk6_gradient_colors_fn orig_gradient_colors;
static dk6_shadow_fn orig_set_shadow;

// a recursive fill must not recolour twice
static BOOL g_in_graphics_hook;

// the original cached the drawing colour per context so a filled rect could be
// restored after the fill; a small fixed table keeps that behaviour bounded
#define DK6_FILL_CACHE_SIZE 16

typedef struct {
    CGContextRef context;
    CGFloat red;
    CGFloat green;
    CGFloat blue;
    CGFloat alpha;
    BOOL valid;
} dk6_fill_entry;

static dk6_fill_entry g_fill_cache[DK6_FILL_CACHE_SIZE];
static unsigned g_fill_cursor;

static BOOL graphics_allowed(void)
{
    if (!darkos6_theme_enabled())
        return NO;
    if (g_in_graphics_hook)
        return NO;
    if (![NSThread isMainThread])
        return NO;
    if (!darkos6_is_music && !darkos6_is_cydia)
        return NO;
    return YES;
}

static BOOL color_reads_light(CGFloat red, CGFloat green, CGFloat blue, CGFloat alpha)
{
    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    if (alpha < 0.08f)
        return NO;
    if (luma <= 0.5f)
        return NO;

    // near neutral fills are the panel textures, saturated ones are app chrome
    CGFloat high = fmaxf(red, fmaxf(green, blue));
    CGFloat low = fminf(red, fminf(green, blue));
    return (high - low) <= 0.16f;
}

static void palette_components(CGFloat *red, CGFloat *green, CGFloat *blue)
{
    CGFloat intensity = darkos6_intensity();
    CGFloat base = 0.23f - 0.17f * intensity;
    *red = base;
    *green = base;
    *blue = fminf(base + 0.02f + 0.145f, 1);
}

static void cache_fill(CGContextRef context, CGFloat red, CGFloat green, CGFloat blue, CGFloat alpha)
{
    dk6_fill_entry *entry = &g_fill_cache[g_fill_cursor % DK6_FILL_CACHE_SIZE];
    g_fill_cursor++;
    entry->context = context;
    entry->red = red;
    entry->green = green;
    entry->blue = blue;
    entry->alpha = alpha;
    entry->valid = YES;
}

static BOOL lookup_fill(CGContextRef context, CGFloat *red, CGFloat *green, CGFloat *blue, CGFloat *alpha)
{
    if (context == NULL)
        return NO;
    for (int i = 0; i < DK6_FILL_CACHE_SIZE; i++) {
        dk6_fill_entry *entry = &g_fill_cache[i];
        if (entry->valid && entry->context == context) {
            *red = entry->red;
            *green = entry->green;
            *blue = entry->blue;
            *alpha = entry->alpha;
            return YES;
        }
    }
    return NO;
}

static void hook_set_rgb_fill(CGContextRef context, CGFloat red, CGFloat green, CGFloat blue, CGFloat alpha)
{
    if (graphics_allowed()) {
        cache_fill(context, red, green, blue, alpha);
        if (color_reads_light(red, green, blue, alpha))
            palette_components(&red, &green, &blue);
    }
    orig_set_rgb_fill(context, red, green, blue, alpha);
}

static void hook_set_rgb_stroke(CGContextRef context, CGFloat red, CGFloat green, CGFloat blue, CGFloat alpha)
{
    if (graphics_allowed() && color_reads_light(red, green, blue, alpha))
        palette_components(&red, &green, &blue);
    orig_set_rgb_stroke(context, red, green, blue, alpha);
}

static void hook_set_gray_fill(CGContextRef context, CGFloat gray, CGFloat alpha)
{
    if (graphics_allowed()) {
        cache_fill(context, gray, gray, gray, alpha);
        if (gray > 0.5f && alpha > 0.08f) {
            CGFloat red, green, blue;
            palette_components(&red, &green, &blue);
            orig_set_rgb_fill(context, red, green, blue, alpha);
            return;
        }
    }
    orig_set_gray_fill(context, gray, alpha);
}

static void hook_set_gray_stroke(CGContextRef context, CGFloat gray, CGFloat alpha)
{
    if (graphics_allowed() && gray > 0.5f && alpha > 0.08f) {
        CGFloat red, green, blue;
        palette_components(&red, &green, &blue);
        orig_set_rgb_fill(context, red, green, blue, alpha);
        return;
    }
    orig_set_gray_stroke(context, gray, alpha);
}

static void hook_set_fill_color(CGContextRef context, CGColorRef color)
{
    if (graphics_allowed() && color != NULL) {
        size_t count = CGColorGetNumberOfComponents(color);
        const CGFloat *components = CGColorGetComponents(color);
        if (components != NULL && count >= 2) {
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
            cache_fill(context, red, green, blue, alpha);
            if (color_reads_light(red, green, blue, alpha)) {
                palette_components(&red, &green, &blue);
                CGFloat space_components[4] = {red, green, blue, alpha};
                CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
                CGColorRef replacement = CGColorCreate(space, space_components);
                CGColorSpaceRelease(space);
                if (replacement != NULL) {
                    orig_set_fill_color(context, replacement);
                    CGColorRelease(replacement);
                    return;
                }
            }
        }
    }
    orig_set_fill_color(context, color);
}

static void hook_set_stroke_color(CGContextRef context, CGColorRef color)
{
    if (graphics_allowed() && color != NULL) {
        size_t count = CGColorGetNumberOfComponents(color);
        const CGFloat *components = CGColorGetComponents(color);
        if (components != NULL && count >= 2) {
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
            if (color_reads_light(red, green, blue, alpha)) {
                palette_components(&red, &green, &blue);
                CGFloat space_components[4] = {red, green, blue, alpha};
                CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
                CGColorRef replacement = CGColorCreate(space, space_components);
                CGColorSpaceRelease(space);
                if (replacement != NULL) {
                    orig_set_stroke_color(context, replacement);
                    CGColorRelease(replacement);
                    return;
                }
            }
        }
    }
    orig_set_stroke_color(context, color);
}

// fills swap the cached background for the palette and restore it afterwards
static void hook_fill_rect(CGContextRef context, CGRect rect)
{
    CGFloat red, green, blue, alpha;
    if (!graphics_allowed() || !lookup_fill(context, &red, &green, &blue, &alpha)
        || !color_reads_light(red, green, blue, alpha)) {
        orig_fill_rect(context, rect);
        return;
    }

    CGFloat dark_red, dark_green, dark_blue;
    palette_components(&dark_red, &dark_green, &dark_blue);

    g_in_graphics_hook = YES;
    orig_set_rgb_fill(context, dark_red, dark_green, dark_blue, alpha);
    orig_fill_rect(context, rect);
    orig_set_rgb_fill(context, red, green, blue, alpha);
    g_in_graphics_hook = NO;
}

static void hook_fill_rects(CGContextRef context, const CGRect *rects, size_t count)
{
    CGFloat red, green, blue, alpha;
    if (!graphics_allowed() || !lookup_fill(context, &red, &green, &blue, &alpha)
        || !color_reads_light(red, green, blue, alpha)) {
        orig_fill_rects(context, rects, count);
        return;
    }

    CGFloat dark_red, dark_green, dark_blue;
    palette_components(&dark_red, &dark_green, &dark_blue);

    g_in_graphics_hook = YES;
    orig_set_rgb_fill(context, dark_red, dark_green, dark_blue, alpha);
    orig_fill_rects(context, rects, count);
    orig_set_rgb_fill(context, red, green, blue, alpha);
    g_in_graphics_hook = NO;
}

// a filled path ends the same drawing pass, the cache is left untouched
static void hook_fill_path(CGContextRef context)
{
    orig_fill_path(context);
}

static void hook_eo_fill_path(CGContextRef context)
{
    orig_eo_fill_path(context);
}

static CGGradientRef hook_gradient_components(CGColorSpaceRef space, const CGFloat *components,
                                              const CGFloat *locations, size_t count)
{
    if (!graphics_allowed() || components == NULL || count == 0)
        return orig_gradient_components(space, components, locations, count);

    size_t components_per_color = CGColorSpaceGetNumberOfComponents(space) + 1;
    size_t total = count * components_per_color;
    if (components_per_color == 0 || total > 64)
        return orig_gradient_components(space, components, locations, count);

    CGFloat scaled[64];
    for (size_t i = 0; i < count; i++) {
        for (size_t c = 0; c < components_per_color; c++)
            scaled[i * components_per_color + c] = components[i * components_per_color + c];
        // dim the stops, the palette keeps a little hue separation between them
        scaled[i * components_per_color + 0] *= 0.28f;
        if (components_per_color >= 3) {
            scaled[i * components_per_color + 1] *= 0.28f;
            scaled[i * components_per_color + 2] = scaled[i * components_per_color + 2] * 0.28f + 0.02f;
        }
    }
    return orig_gradient_components(space, scaled, locations, count);
}

static CGGradientRef hook_gradient_colors(CGColorSpaceRef space, CFArrayRef colors,
                                          const CGFloat *locations)
{
    if (!graphics_allowed() || colors == NULL)
        return orig_gradient_colors(space, colors, locations);

    CFIndex count = CFArrayGetCount(colors);
    if (count <= 0 || count > 16)
        return orig_gradient_colors(space, colors, locations);

    CFMutableArrayRef dimmed = CFArrayCreateMutable(kCFAllocatorDefault, count, &kCFTypeArrayCallBacks);
    if (dimmed == NULL)
        return orig_gradient_colors(space, colors, locations);

    for (CFIndex i = 0; i < count; i++) {
        CGColorRef color = (CGColorRef)CFArrayGetValueAtIndex(colors, i);
        if (color == NULL || CGColorGetNumberOfComponents(color) < 4) {
            CFArrayAppendValue(dimmed, color);
            continue;
        }
        const CGFloat *components = CGColorGetComponents(color);
        CGFloat space_components[4] = {components[0] * 0.28f, components[1] * 0.28f,
                                       components[2] * 0.28f + 0.02f, components[3]};
        CGColorRef replacement = CGColorCreate(space, space_components);
        if (replacement != NULL) {
            CFArrayAppendValue(dimmed, replacement);
            CGColorRelease(replacement);
        } else {
            CFArrayAppendValue(dimmed, color);
        }
    }

    CGGradientRef gradient = orig_gradient_colors(space, dimmed, locations);
    CFRelease(dimmed);
    return gradient;
}

static void hook_set_shadow(CGContextRef context, CGSize offset, CGFloat blur, CGColorRef color)
{
    if (!darkos6_theme_enabled() || color == NULL) {
        orig_set_shadow(context, offset, blur, color);
        return;
    }

    size_t count = CGColorGetNumberOfComponents(color);
    const CGFloat *components = CGColorGetComponents(color);
    if (components == NULL)
        return orig_set_shadow(context, offset, blur, color);

    CGFloat alpha = 1;
    if (count == 2)
        alpha = components[1];
    else if (count >= 4)
        alpha = components[3];
    if (alpha <= 0.2f || components[0] <= 0.6f)
        return orig_set_shadow(context, offset, blur, color);

    orig_set_shadow(context, offset, blur, [[UIColor blackColor] CGColor]);
}

void dk6_graphics_install(void)
{
    if (darkos6_is_springboard)
        return;

    BOOL pad = ([UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad);

    // the full set was only reachable in the music app on ipad, cydia got the
    // three fill setters, every other process only the shadow substitution
    if (darkos6_is_music) {
        if (pad) {
            MSHookFunction((void *)CGContextSetRGBFillColor, (void *)hook_set_rgb_fill,
                           (void **)&orig_set_rgb_fill);
            MSHookFunction((void *)CGContextSetGrayFillColor, (void *)hook_set_gray_fill,
                           (void **)&orig_set_gray_fill);
            MSHookFunction((void *)CGContextSetFillColorWithColor, (void *)hook_set_fill_color,
                           (void **)&orig_set_fill_color);
            MSHookFunction((void *)CGContextSetRGBStrokeColor, (void *)hook_set_rgb_stroke,
                           (void **)&orig_set_rgb_stroke);
            MSHookFunction((void *)CGContextSetGrayStrokeColor, (void *)hook_set_gray_stroke,
                           (void **)&orig_set_gray_stroke);
            MSHookFunction((void *)CGContextSetStrokeColorWithColor, (void *)hook_set_stroke_color,
                           (void **)&orig_set_stroke_color);
            MSHookFunction((void *)CGContextFillRect, (void *)hook_fill_rect, (void **)&orig_fill_rect);
            MSHookFunction((void *)CGContextFillRects, (void *)hook_fill_rects, (void **)&orig_fill_rects);
            MSHookFunction((void *)CGContextFillPath, (void *)hook_fill_path, (void **)&orig_fill_path);
            MSHookFunction((void *)CGContextEOFillPath, (void *)hook_eo_fill_path,
                           (void **)&orig_eo_fill_path);
            MSHookFunction((void *)CGGradientCreateWithColorComponents, (void *)hook_gradient_components,
                           (void **)&orig_gradient_components);
            MSHookFunction((void *)CGGradientCreateWithColors, (void *)hook_gradient_colors,
                           (void **)&orig_gradient_colors);
        }
    } else if (darkos6_is_cydia) {
        MSHookFunction((void *)CGContextSetRGBFillColor, (void *)hook_set_rgb_fill,
                       (void **)&orig_set_rgb_fill);
        MSHookFunction((void *)CGContextSetGrayFillColor, (void *)hook_set_gray_fill,
                       (void **)&orig_set_gray_fill);
        MSHookFunction((void *)CGContextSetFillColorWithColor, (void *)hook_set_fill_color,
                       (void **)&orig_set_fill_color);
    }

    MSHookFunction((void *)CGContextSetShadowWithColor, (void *)hook_set_shadow,
                   (void **)&orig_set_shadow);
}
