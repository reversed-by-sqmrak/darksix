// music process hooks, one entry per row of the music cluster
// the colour rows share one palette helper because the original did the same

#import "darkos6.h"
#import "darkos6_engine.h"
#import "darkos6_hooks.h"
#import "darkos6_rules.h"
#import "darkos6_substrate.h"

// true only when the palette applies to the music process
static BOOL music_theme_on(void)
{
    return darkos6_theme_enabled() && darkos6_is_music;
}

// maps a system label colour to the dark palette after the original ran
static UIColor *dk6_music_label_color(UIColor *color, NSInteger index, NSInteger modifiers)
{
    if (!darkos6_theme_enabled())
        return color;
    if ((modifiers & 1) != 0)
        return [UIColor whiteColor];
    if ((modifiers & 2) != 0)
        return darkos6_color_text_secondary();
    if (color == nil)
        return nil;

    CGColorRef cg = [color CGColor];
    if (cg == NULL)
        return color;
    size_t count = CGColorGetNumberOfComponents(cg);
    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL || count < 2)
        return color;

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

    // dark rows flip to the light palette, already light rows stay
    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    if (alpha <= 0.05f || luma >= 0.56f)
        return color;

    CGFloat max_component = red > green ? red : green;
    if (blue > max_component)
        max_component = blue;
    CGFloat min_component = red < green ? red : green;
    if (blue < min_component)
        min_component = blue;
    CGFloat spread = max_component - min_component;

    // blue links carry the accent, green tinted rows read as secondary
    if (blue > red + 0.15f && spread > 0.22f)
        return darkos6_color_accent();
    if (green > red + 0.15f && spread > 0.22f)
        return darkos6_color_text_secondary();
    if (index == 0)
        return darkos6_color_text_primary();
    return darkos6_color_text_tertiary();
}

// the base shadow is tuned for the white table, drop it when it reads light
static UIColor *dk6_music_shadow_color(NSInteger index, UIColor *color)
{
    (void)index;
    if (!darkos6_theme_enabled() || color == nil)
        return color;
    if (![color isKindOfClass:[UIColor class]])
        return color;

    CGColorRef cg = [color CGColor];
    if (cg == NULL)
        return color;
    size_t count = CGColorGetNumberOfComponents(cg);
    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL || count < 2)
        return color;

    CGFloat luma;
    if (count >= 4)
        luma = 0.299f * components[0] + 0.587f * components[1] + 0.114f * components[2];
    else
        luma = components[0];
    if (luma > 0.45f)
        return nil;
    return color;
}

// fills the requested dirty rect in the current graphics context
static void music_fill_rect(CGRect rect, UIColor *color)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (context == NULL || color == nil)
        return;

    CGContextSaveGState(context);
    CGContextSetFillColorWithColor(context, [color CGColor]);
    CGContextFillRect(context, rect);
    CGContextRestoreGState(context);
}

// bar buttons keep rounded edges instead of the light gradient
static void music_fill_rounded_rect(CGRect rect, UIColor *color, CGFloat radius)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (context == NULL || color == nil)
        return;

    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius];
    CGContextSaveGState(context);
    CGContextSetFillColorWithColor(context, [color CGColor]);
    CGContextAddPath(context, [path CGPath]);
    CGContextFillPath(context);
    CGContextRestoreGState(context);
}

// walks labels without ever entering an image view, album art keeps its pixels
static void music_style_labels(id view, unsigned depth)
{
    if (view == nil || depth > 4)
        return;

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews) {
        if ([sub isKindOfClass:[UILabel class]]) {
            UILabel *label = (UILabel *)sub;
            [label setTextColor:darkos6_color_text_primary()];
            [label setShadowColor:nil];
            [label setBackgroundColor:[UIColor clearColor]];
            [label setOpaque:NO];
        } else if (![sub isKindOfClass:[UIImageView class]]) {
            music_style_labels(sub, depth + 1);
        }
    }
}

// buttons in the playback chrome draw their own artwork, only their title follows the palette
static void music_style_controls(id view, unsigned depth)
{
    if (view == nil || depth > 4)
        return;

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews) {
        if ([sub isKindOfClass:[UIButton class]]) {
            [(UIButton *)sub setBackgroundColor:[UIColor clearColor]];
            [(UIButton *)sub setOpaque:NO];
        } else if (![sub isKindOfClass:[UILabel class]]
                   && ![sub isKindOfClass:[UISlider class]]
                   && ![sub isKindOfClass:[UIImageView class]]) {
            music_style_controls(sub, depth + 1);
        }
    }
}

// tables need the separator too, otherwise the light lines cut through the panel
static void music_style_table(id table)
{
    if (table == nil || !music_theme_on() || dk6_view_is_music_artwork(table))
        return;
    if (![table isKindOfClass:[UITableView class]])
        return;

    UITableView *view = (UITableView *)table;
    [view setBackgroundColor:darkos6_color_panel()];
    [view setSeparatorColor:darkos6_color_panel_alt()];
}

// solid surface used by headers, album backs and navigation chrome
static void music_style_view(id view)
{
    if (view == nil || !music_theme_on() || dk6_view_is_music_artwork(view))
        return;

    if ([view isKindOfClass:[UITableView class]]) {
        music_style_table(view);
        return;
    }

    if ([view respondsToSelector:@selector(setBackgroundColor:)])
        [view setBackgroundColor:darkos6_color_panel()];
    if ([view respondsToSelector:@selector(setOpaque:)])
        [view setOpaque:NO];
    music_style_labels(view, 0);
    music_style_controls(view, 0);
}

// titles and flips sit on top of artwork, a background would cover the image
static void music_style_transparent_view(id view)
{
    if (view == nil || !music_theme_on() || dk6_view_is_music_artwork(view))
        return;

    [view setBackgroundColor:[UIColor clearColor]];
    [view setOpaque:NO];
    music_style_labels(view, 0);
}

// a cell needs a clear content view or the system draws its own white sheet
static void music_style_cell(id cell)
{
    if (cell == nil || !music_theme_on() || dk6_view_is_music_artwork(cell))
        return;

    [cell setBackgroundColor:darkos6_color_panel()];
    [cell setOpaque:NO];
    if ([cell isKindOfClass:[UITableViewCell class]]) {
        UITableViewCell *real_cell = (UITableViewCell *)cell;
        UIView *content = [real_cell contentView];
        if (content != nil) {
            [content setBackgroundColor:[UIColor clearColor]];
            [content setOpaque:NO];
        }

        // the system selection sheet would stay white without its own fill
        UIView *selection = [real_cell selectedBackgroundView];
        if (selection == nil) {
            selection = [[UIView alloc] init];
            [selection setBackgroundColor:darkos6_color_panel_alt()];
            [real_cell setSelectedBackgroundView:selection];
            [selection release];
        } else {
            [selection setBackgroundColor:darkos6_color_panel_alt()];
        }
    }
    music_style_labels(cell, 0);
}

// selected and highlighted rows keep the system overlay, only the labels change
static void music_style_cell_text(id cell)
{
    if (cell == nil || !music_theme_on() || dk6_view_is_music_artwork(cell))
        return;

    if ([cell isKindOfClass:[UITableViewCell class]]) {
        UITableViewCell *real_cell = (UITableViewCell *)cell;
        UILabel *text = [real_cell textLabel];
        if (text != nil) {
            [text setTextColor:darkos6_color_text_primary()];
            [text setShadowColor:nil];
        }
        UILabel *detail = [real_cell detailTextLabel];
        if (detail != nil) {
            [detail setTextColor:darkos6_color_text_secondary()];
            [detail setShadowColor:nil];
        }
    }
    music_style_labels(cell, 0);
}

// tab and navigation bars are rebuilt by the controller, colour them after the original
static void music_style_bar(id bar)
{
    if (bar == nil || !music_theme_on() || dk6_view_is_music_artwork(bar))
        return;

    [bar setBackgroundColor:darkos6_color_panel()];
    [bar setOpaque:NO];
    music_style_labels(bar, 0);
}

// flipper and navigation tab buttons keep their images, only the title changes
static void music_style_button(id button)
{
    if (button == nil || !music_theme_on() || dk6_view_is_music_artwork(button))
        return;

    [button setBackgroundColor:darkos6_color_panel()];
    [button setOpaque:NO];
    if ([button isKindOfClass:[UIButton class]]) {
        UIButton *real_button = (UIButton *)button;
        [real_button setTitleColor:darkos6_color_text_primary() forState:UIControlStateNormal];
        [real_button setTitleColor:darkos6_color_text_on_panel() forState:UIControlStateHighlighted];
        [real_button setTitleColor:darkos6_color_text_on_panel() forState:UIControlStateSelected];
    }
    music_style_labels(button, 0);
}

// playback chrome only needs its labels and button plates, the bar sits on artwork
static void music_style_playback_view(id view)
{
    if (view == nil || !music_theme_on() || dk6_view_is_music_artwork(view))
        return;

    music_style_labels(view, 0);
    music_style_controls(view, 0);
}

// the search field is a text field inside a bar, both need the dark fill
static void music_style_search_field(id field)
{
    if (field == nil || !music_theme_on() || dk6_view_is_music_artwork(field))
        return;

    [field setBackgroundColor:darkos6_color_panel()];
    [field setOpaque:NO];

    NSArray *subviews = [field subviews];
    for (UIView *sub in subviews) {
        if (![sub isKindOfClass:[UITextField class]])
            continue;
        UITextField *text = (UITextField *)sub;
        [text setTextColor:darkos6_color_text_primary()];
        [text setBackgroundColor:darkos6_color_panel_alt()];
        [text setKeyboardAppearance:UIKeyboardAppearanceAlert];
    }
    music_style_labels(field, 0);
}

static IMP mus_2c0f4;
static IMP mus_2c1c4;
static IMP mus_2c2a4;
static IMP mus_2c400;
static IMP mus_2c5c8;
static IMP mus_2c6d4;
static IMP mus_2c7a8;
static IMP mus_2c7d0;
static IMP mus_2c818;
static IMP mus_2c840;
static IMP mus_2c868;
static IMP mus_2c8b0;
static IMP mus_2cb2c;
static IMP mus_2cdb0;
static IMP mus_2cebc;
static IMP mus_2cfc8;
static IMP mus_2d0d4;
static IMP mus_2d1e0;
static IMP mus_2d2c0;
static IMP mus_2d2e8;
static IMP mus_2d310;
static IMP mus_2d3f0;
static IMP mus_2d418;
static IMP mus_2d440;
static IMP mus_2d4e8;
static IMP mus_2d574;
static IMP mus_2d658;
static IMP mus_2d774;
static IMP mus_2d79c;
static IMP mus_2d7c4;
static IMP mus_2d7ec;
static IMP mus_2d814;
static IMP mus_2d85c;
static IMP mus_2d984;
static IMP mus_2db04;
static IMP mus_2e098;
static IMP mus_2e21c;
static IMP mus_2e2fc;
static IMP mus_2e330;
static IMP mus_2e410;
static IMP mus_2e444;
static IMP mus_2e524;
static IMP mus_2e558;
static IMP mus_2e638;
static IMP mus_2e66c;
static IMP mus_2e74c;
static IMP mus_2e780;
static IMP mus_2e860;
static IMP mus_2e894;
static IMP mus_2e974;
static IMP mus_2e9a8;
static IMP mus_2ea88;
static IMP mus_2eabc;
static IMP mus_2eb9c;
static IMP mus_2ebd0;
static IMP mus_2ecb0;
static IMP mus_2ece4;
static IMP mus_2edc4;
static IMP mus_2eea4;
static IMP mus_2ef84;
static IMP mus_2f064;
static IMP mus_2f144;
static IMP mus_2f224;
static IMP mus_2f304;
static IMP mus_2f3e4;
static IMP mus_2f4c4;
static IMP mus_2f5a4;
static IMP mus_2f684;
static IMP mus_2f6d8;
static IMP mus_2f72c;
static IMP mus_2f7b2;
static IMP mus_2f7e4;
static IMP mus_2f864;
static IMP mus_2f950;
static IMP mus_2f9d0;
static IMP mus_2fa6e;
static IMP mus_2fb0c;
static IMP mus_2fc68;
static IMP mus_2fd78;
static IMP mus_2fde8;
static IMP mus_2fe58;
static IMP mus_2ff74;
static IMP mus_30090;
static IMP mus_30100;
static IMP mus_30190;
static IMP mus_301b8;
static IMP mus_301f0;
static IMP mus_30218;
static IMP mus_30260;
static IMP mus_30288;
static IMP mus_302d0;
static IMP mus_30424;
static IMP mus_3044c;
static IMP mus_30474;
static IMP mus_3049c;
static IMP mus_304e4;
static IMP mus_30638;
static IMP mus_30660;
static IMP mus_30688;
static IMP mus_306b0;
static IMP mus_306f8;
static IMP mus_3084c;
static IMP mus_30874;
static IMP mus_3089c;
static IMP mus_308c4;
static IMP mus_3090c;
static IMP mus_30988;
static IMP mus_30a44;
static IMP mus_30a72;

static id dk6_mus_2c0f4(id self, SEL _cmd)
{
    id result = ((id (*)(id, SEL))mus_2c0f4)(self, _cmd);
    if (result != nil)
        music_style_view(result);
    return result;
}

static id dk6_mus_2c1c4(id self, SEL _cmd, CGRect frame)
{
    id result = ((id (*)(id, SEL, CGRect))mus_2c1c4)(self, _cmd, frame);
    if (result != nil)
        music_style_view(result);
    return result;
}

static id dk6_mus_2c2a4(id self, SEL _cmd, UIImage *image)
{
    id result = ((id (*)(id, SEL, UIImage *))mus_2c2a4)(self, _cmd, image);
    if (result != nil)
        music_style_view(result);
    return result;
}

static id dk6_mus_2c400(id self, SEL _cmd, UIImage *image, UIImage *highlighted)
{
    id result = ((id (*)(id, SEL, UIImage *, UIImage *))mus_2c400)(self, _cmd, image, highlighted);
    if (result != nil)
        music_style_view(result);
    return result;
}

static void dk6_mus_2c5c8(id self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))mus_2c5c8)(self, _cmd, image);
    music_style_view(self);
}

static void dk6_mus_2c6d4(id self, SEL _cmd, NSString *title)
{
    ((void (*)(id, SEL, NSString *))mus_2c6d4)(self, _cmd, title);
    music_style_view(self);
}

static void dk6_mus_2c7a8(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2c7a8)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2c7d0(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2c7d0)(self, _cmd);
    if ([self window] != nil)
        music_style_view(self);
}

static void dk6_mus_2c818(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2c818)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2c840(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2c840)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2c868(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2c868)(self, _cmd);
    if ([self window] != nil)
        music_style_view(self);
}

static void dk6_mus_2c8b0(id self, SEL _cmd, CGRect rect, NSInteger style)
{
    ((void (*)(id, SEL, CGRect, NSInteger))mus_2c8b0)(self, _cmd, rect, style);
    if (!music_theme_on() || dk6_view_is_music_artwork(self))
        return;
    music_fill_rect(rect, darkos6_color_panel());
}

static void dk6_mus_2cb2c(id self, SEL _cmd, CGRect rect, NSInteger style, BOOL pressed)
{
    ((void (*)(id, SEL, CGRect, NSInteger, BOOL))mus_2cb2c)(self, _cmd, rect, style, pressed);
    if (!music_theme_on() || dk6_view_is_music_artwork(self))
        return;
    music_fill_rounded_rect(rect, pressed ? darkos6_color_panel_highlight() : darkos6_color_panel_alt(), 6);
}

static void dk6_mus_2cdb0(id self, SEL _cmd, NSInteger style)
{
    ((void (*)(id, SEL, NSInteger))mus_2cdb0)(self, _cmd, style);
    if (!music_theme_on())
        return;
    UITabBar *bar = [self tabBar];
    if (bar != nil)
        music_style_bar(bar);
}

static void dk6_mus_2cebc(id self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))mus_2cebc)(self, _cmd, animated);
    if (!music_theme_on())
        return;
    UITabBar *bar = [self tabBar];
    if (bar != nil)
        music_style_bar(bar);
}

static void dk6_mus_2cfc8(id self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))mus_2cfc8)(self, _cmd, animated);
    if (!music_theme_on())
        return;
    UITabBar *bar = [self tabBar];
    if (bar != nil)
        music_style_bar(bar);
}

static void dk6_mus_2d0d4(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d0d4)(self, _cmd);
    if (!music_theme_on())
        return;
    UIView *view = [self view];
    if (view != nil)
        music_style_view(view);
}

static id dk6_mus_2d1e0(id self, SEL _cmd, CGRect frame)
{
    id result = ((id (*)(id, SEL, CGRect))mus_2d1e0)(self, _cmd, frame);
    if (result != nil)
        music_style_transparent_view(result);
    return result;
}

static void dk6_mus_2d2c0(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d2c0)(self, _cmd);
    music_style_transparent_view(self);
}

static void dk6_mus_2d2e8(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d2e8)(self, _cmd);
    music_style_transparent_view(self);
}

static id dk6_mus_2d310(id self, SEL _cmd, CGRect frame)
{
    id result = ((id (*)(id, SEL, CGRect))mus_2d310)(self, _cmd, frame);
    if (result != nil)
        music_style_transparent_view(result);
    return result;
}

static void dk6_mus_2d3f0(id self, SEL _cmd, NSInteger style)
{
    ((void (*)(id, SEL, NSInteger))mus_2d3f0)(self, _cmd, style);
    music_style_transparent_view(self);
}

static void dk6_mus_2d418(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d418)(self, _cmd);
    music_style_transparent_view(self);
}

static void dk6_mus_2d440(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d440)(self, _cmd);
    music_style_transparent_view(self);
}

static CGSize dk6_mus_2d4e8(id self, SEL _cmd)
{
    CGSize size = ((CGSize (*)(id, SEL))mus_2d4e8)(self, _cmd);
    if (music_theme_on() && size.height > 120 && size.height < 420)
        size.height += 10;
    return size;
}

static void dk6_mus_2d574(id self, SEL _cmd, UIView *header)
{
    ((void (*)(id, SEL, UIView *))mus_2d574)(self, _cmd, header);
    if (header != nil)
        music_style_view(header);
}

static void dk6_mus_2d658(id self, SEL _cmd, CGRect rect)
{
    ((void (*)(id, SEL, CGRect))mus_2d658)(self, _cmd, rect);
    if (!music_theme_on() || dk6_view_is_music_artwork(self))
        return;
    music_fill_rect(rect, darkos6_color_panel());
}

static void dk6_mus_2d774(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d774)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2d79c(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d79c)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2d7c4(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d7c4)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2d7ec(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d7ec)(self, _cmd);
    music_style_view(self);
}

static void dk6_mus_2d814(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2d814)(self, _cmd);
    if ([self window] != nil)
        music_style_view(self);
}

static id dk6_mus_2d85c(id self, SEL _cmd, UIImage *image)
{
    id result = ((id (*)(id, SEL, UIImage *))mus_2d85c)(self, _cmd, image);
    if (result != nil)
        music_style_button(result);
    return result;
}

static void dk6_mus_2d984(id self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))mus_2d984)(self, _cmd, image);
    music_style_button(self);
}

static UITabBarItem *dk6_mus_2db04(id self, SEL _cmd)
{
    UITabBarItem *item = ((UITabBarItem *(*)(id, SEL))mus_2db04)(self, _cmd);
    if (item == nil || !music_theme_on())
        return item;

    NSDictionary *normal = [NSDictionary dictionaryWithObjectsAndKeys:
        darkos6_color_text_primary(), UITextAttributeTextColor,
        [NSValue valueWithUIOffset:UIOffsetMake(0, 0)], UITextAttributeTextShadowOffset,
        nil];
    [item setTitleTextAttributes:normal forState:UIControlStateNormal];

    NSDictionary *selected = [NSDictionary dictionaryWithObjectsAndKeys:
        darkos6_color_text_on_panel(), UITextAttributeTextColor,
        [NSValue valueWithUIOffset:UIOffsetMake(0, 0)], UITextAttributeTextShadowOffset,
        nil];
    [item setTitleTextAttributes:selected forState:UIControlStateSelected];
    return item;
}

static UIImage *dk6_mus_2e098(id self, SEL _cmd, NSUInteger index, NSUInteger modifiers)
{
    // the array can hold album art, the image keeps its pixels
    return ((UIImage *(*)(id, SEL, NSUInteger, NSUInteger))mus_2e098)(self, _cmd, index, modifiers);
}

static UIColor *dk6_mus_2e21c(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e21c)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e2fc(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e2fc)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e330(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e330)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e410(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e410)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e444(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e444)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e524(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e524)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e558(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e558)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e638(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e638)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e66c(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e66c)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e74c(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e74c)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e780(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e780)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e860(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e860)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e894(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e894)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2e974(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2e974)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2e9a8(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2e9a8)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2ea88(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2ea88)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2eabc(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2eabc)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2eb9c(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2eb9c)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2ebd0(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2ebd0)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2ecb0(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2ecb0)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static UIColor *dk6_mus_2ece4(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2ece4)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2edc4(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2edc4)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2eea4(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2eea4)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2ef84(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2ef84)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f064(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f064)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f144(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f144)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f224(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f224)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f304(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f304)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f3e4(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f3e4)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f4c4(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f4c4)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f5a4(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f5a4)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static UIColor *dk6_mus_2f684(id self, SEL _cmd, NSUInteger modifiers)
{
    if (!music_theme_on())
        return ((UIColor *(*)(id, SEL, NSUInteger))mus_2f684)(self, _cmd, modifiers);
    if ((modifiers & 4) != 0)
        return darkos6_color_panel_alt();
    return darkos6_color_panel();
}

static UIColor *dk6_mus_2f6d8(id self, SEL _cmd, NSUInteger modifiers)
{
    if (!music_theme_on())
        return ((UIColor *(*)(id, SEL, NSUInteger))mus_2f6d8)(self, _cmd, modifiers);
    if ((modifiers & 4) != 0)
        return darkos6_color_panel_alt();
    return darkos6_color_panel();
}

static UIColor *dk6_mus_2f72c(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f72c)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static BOOL dk6_mus_2f7b2(id self, SEL _cmd, UIColor **color, CGSize *offset, NSInteger index, NSUInteger modifiers)
{
    BOOL result = ((BOOL (*)(id, SEL, UIColor **, CGSize *, NSInteger, NSUInteger))mus_2f7b2)(self, _cmd, color, offset, index, modifiers);
    if (color == NULL)
        return result;

    UIColor *shadow = dk6_music_shadow_color(index, *color);
    *color = shadow;
    return result && shadow != nil;
}

static void dk6_mus_2f7e4(id self, SEL _cmd, NSUInteger modifiers)
{
    // the base class draws with the colour this file maps in backgroundColorWithModifiers:
    ((void (*)(id, SEL, NSUInteger))mus_2f7e4)(self, _cmd, modifiers);
}

static UIColor *dk6_mus_2f864(id self, SEL _cmd, NSInteger index, NSUInteger modifiers)
{
    UIColor *color = ((UIColor *(*)(id, SEL, NSInteger, NSUInteger))mus_2f864)(self, _cmd, index, modifiers);
    return dk6_music_label_color(color, index, modifiers);
}

static void dk6_mus_2f950(id self, SEL _cmd, NSUInteger modifiers)
{
    // the base class draws with the colours this file maps for the label
    ((void (*)(id, SEL, NSUInteger))mus_2f950)(self, _cmd, modifiers);
}

static void dk6_mus_2f9d0(id self, SEL _cmd, CGRect rect)
{
    ((void (*)(id, SEL, CGRect))mus_2f9d0)(self, _cmd, rect);
    if (!music_theme_on() || dk6_view_is_music_artwork(self))
        return;
    music_fill_rect(rect, darkos6_color_panel());
}

static void dk6_mus_2fa6e(id self, SEL _cmd, CGRect rect)
{
    // the cell labels already receive the palette from the configuration hooks
    ((void (*)(id, SEL, CGRect))mus_2fa6e)(self, _cmd, rect);
}

static void dk6_mus_2fb0c(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2fb0c)(self, _cmd);
    music_style_cell(self);
}

static UIButton *dk6_mus_2fc68(id self, SEL _cmd, NSInteger part)
{
    UIButton *button = ((UIButton *(*)(id, SEL, NSInteger))mus_2fc68)(self, _cmd, part);
    if (button != nil)
        music_style_button(button);
    return button;
}

static void dk6_mus_2fd78(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2fd78)(self, _cmd);
    music_style_playback_view(self);
}

static void dk6_mus_2fde8(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_2fde8)(self, _cmd);
    music_style_playback_view(self);
}

static void dk6_mus_2fe58(id self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))mus_2fe58)(self, _cmd, image);
    music_style_playback_view(self);
}

static void dk6_mus_2ff74(id self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))mus_2ff74)(self, _cmd, image);
    music_style_playback_view(self);
}

static void dk6_mus_30090(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30090)(self, _cmd);
    music_style_playback_view(self);
}

static void dk6_mus_30100(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30100)(self, _cmd);
    if ([self window] != nil)
        music_style_playback_view(self);
}

static void dk6_mus_30190(id self, SEL _cmd, BOOL reversed, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_30190)(self, _cmd, reversed, animated);
    music_style_transparent_view(self);
}

static void dk6_mus_301b8(id self, SEL _cmd, CGRect frame)
{
    ((void (*)(id, SEL, CGRect))mus_301b8)(self, _cmd, frame);
    music_style_transparent_view(self);
}

static void dk6_mus_301f0(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_301f0)(self, _cmd);
    music_style_transparent_view(self);
}

static void dk6_mus_30218(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30218)(self, _cmd);
    if ([self window] != nil)
        music_style_transparent_view(self);
}

static void dk6_mus_30260(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30260)(self, _cmd);
    music_style_transparent_view(self);
}

static void dk6_mus_30288(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30288)(self, _cmd);
    if ([self window] != nil)
        music_style_transparent_view(self);
}

static void dk6_mus_302d0(id self, SEL _cmd, UIColor *color)
{
    if (!music_theme_on()) {
        ((void (*)(id, SEL, UIColor *))mus_302d0)(self, _cmd, color);
        return;
    }

    UIColor *adapted = dk6_adapted_color(color);
    if (adapted != nil)
        color = darkos6_color_panel();
    ((void (*)(id, SEL, UIColor *))mus_302d0)(self, _cmd, color);
    music_style_cell_text(self);
}

static void dk6_mus_30424(id self, SEL _cmd, BOOL selected, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_30424)(self, _cmd, selected, animated);
    music_style_cell_text(self);
}

static void dk6_mus_3044c(id self, SEL _cmd, BOOL highlighted, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_3044c)(self, _cmd, highlighted, animated);
    music_style_cell_text(self);
}

static void dk6_mus_30474(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30474)(self, _cmd);
    music_style_cell(self);
}

static void dk6_mus_3049c(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_3049c)(self, _cmd);
    if ([self window] != nil)
        music_style_cell(self);
}

static void dk6_mus_304e4(id self, SEL _cmd, UIColor *color)
{
    if (!music_theme_on()) {
        ((void (*)(id, SEL, UIColor *))mus_304e4)(self, _cmd, color);
        return;
    }

    UIColor *adapted = dk6_adapted_color(color);
    if (adapted != nil)
        color = darkos6_color_panel();
    ((void (*)(id, SEL, UIColor *))mus_304e4)(self, _cmd, color);
    music_style_cell_text(self);
}

static void dk6_mus_30638(id self, SEL _cmd, BOOL selected, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_30638)(self, _cmd, selected, animated);
    music_style_cell_text(self);
}

static void dk6_mus_30660(id self, SEL _cmd, BOOL highlighted, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_30660)(self, _cmd, highlighted, animated);
    music_style_cell_text(self);
}

static void dk6_mus_30688(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30688)(self, _cmd);
    music_style_cell(self);
}

static void dk6_mus_306b0(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_306b0)(self, _cmd);
    if ([self window] != nil)
        music_style_cell(self);
}

static void dk6_mus_306f8(id self, SEL _cmd, UIColor *color)
{
    if (!music_theme_on()) {
        ((void (*)(id, SEL, UIColor *))mus_306f8)(self, _cmd, color);
        return;
    }

    UIColor *adapted = dk6_adapted_color(color);
    if (adapted != nil)
        color = darkos6_color_panel();
    ((void (*)(id, SEL, UIColor *))mus_306f8)(self, _cmd, color);
    music_style_cell_text(self);
}

static void dk6_mus_3084c(id self, SEL _cmd, BOOL selected, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_3084c)(self, _cmd, selected, animated);
    music_style_cell_text(self);
}

static void dk6_mus_30874(id self, SEL _cmd, BOOL highlighted, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))mus_30874)(self, _cmd, highlighted, animated);
    music_style_cell_text(self);
}

static void dk6_mus_3089c(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_3089c)(self, _cmd);
    music_style_cell(self);
}

static void dk6_mus_308c4(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_308c4)(self, _cmd);
    if ([self window] != nil)
        music_style_cell(self);
}

static void dk6_mus_3090c(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_3090c)(self, _cmd);
    music_style_button(self);
    music_style_controls(self, 0);
}

static void dk6_mus_30988(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30988)(self, _cmd);
    if ([self window] != nil) {
        music_style_button(self);
        music_style_controls(self, 0);
    }
}

static void dk6_mus_30a44(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30a44)(self, _cmd);
    music_style_search_field(self);
}

static void dk6_mus_30a72(id self, SEL _cmd)
{
    ((void (*)(id, SEL))mus_30a72)(self, _cmd);
    if ([self window] != nil)
        music_style_search_field(self);
}

// the cluster table shortened the long selectors, the table uses the runtime names
static const dk6_hook_t kMusicHooks[] = {
    { "IUWildcatTableHeaderView", "init", (IMP)dk6_mus_2c0f4, &mus_2c0f4 },
    { "IUWildcatTableHeaderView", "initWithFrame:", (IMP)dk6_mus_2c1c4, &mus_2c1c4 },
    { "IUWildcatTableHeaderView", "initWithImage:", (IMP)dk6_mus_2c2a4, &mus_2c2a4 },
    { "IUWildcatTableHeaderView", "initWithImage:highlightedImage:", (IMP)dk6_mus_2c400, &mus_2c400 },
    { "IUWildcatTableHeaderView", "setImage:", (IMP)dk6_mus_2c5c8, &mus_2c5c8 },
    { "IUWildcatTableHeaderView", "setTitle:", (IMP)dk6_mus_2c6d4, &mus_2c6d4 },
    { "IUWildcatTableHeaderView", "layoutSubviews", (IMP)dk6_mus_2c7a8, &mus_2c7a8 },
    { "IUWildcatTableHeaderView", "didMoveToWindow", (IMP)dk6_mus_2c7d0, &mus_2c7d0 },
    { "IUNowPlayingAlbumBackHeaderView", "_reloadViews", (IMP)dk6_mus_2c818, &mus_2c818 },
    { "IUNowPlayingAlbumBackHeaderView", "layoutSubviews", (IMP)dk6_mus_2c840, &mus_2c840 },
    { "IUNowPlayingAlbumBackHeaderView", "didMoveToWindow", (IMP)dk6_mus_2c868, &mus_2c868 },
    { "IUWildcatContainerNavigationBar", "drawBackgroundInRect:withStyle:", (IMP)dk6_mus_2c8b0, &mus_2c8b0 },
    { "IUWildcatContainerNavigationBar", "drawBackButtonBackgroundInRect:withStyle:pressed:", (IMP)dk6_mus_2cb2c, &mus_2cb2c },
    { "IUiPodTabBarController", "setStyle:", (IMP)dk6_mus_2cdb0, &mus_2cdb0 },
    { "IUiPodTabBarController", "viewWillAppear:", (IMP)dk6_mus_2cebc, &mus_2cebc },
    { "IUiPodTabBarController", "viewDidAppear:", (IMP)dk6_mus_2cfc8, &mus_2cfc8 },
    { "WildcatSegmentedViewController", "reloadSegmentedControl", (IMP)dk6_mus_2d0d4, &mus_2d0d4 },
    { "MPPlaybackTitlesView", "initWithFrame:", (IMP)dk6_mus_2d1e0, &mus_2d1e0 },
    { "MPPlaybackTitlesView", "layoutSubviews", (IMP)dk6_mus_2d2c0, &mus_2d2c0 },
    { "MPPlaybackTitlesView", "_layoutLabels", (IMP)dk6_mus_2d2e8, &mus_2d2e8 },
    { "MPScrollingTitlesView", "initWithFrame:", (IMP)dk6_mus_2d310, &mus_2d310 },
    { "MPScrollingTitlesView", "setStyle:", (IMP)dk6_mus_2d3f0, &mus_2d3f0 },
    { "MPScrollingTitlesView", "layoutSubviews", (IMP)dk6_mus_2d418, &mus_2d418 },
    { "MPScrollingTitlesView", "_updateMarqueeView", (IMP)dk6_mus_2d440, &mus_2d440 },
    { "IUiPodMoreListController", "contentSizeForViewInPopover", (IMP)dk6_mus_2d4e8, &mus_2d4e8 },
    { "UITableView", "setTableHeaderView:", (IMP)dk6_mus_2d574, &mus_2d574 },
    { "IUNowPlayingAlbumBackView", "drawRect:", (IMP)dk6_mus_2d658, &mus_2d658 },
    { "IUNowPlayingAlbumBackView", "_reloadCommonViews", (IMP)dk6_mus_2d774, &mus_2d774 },
    { "IUNowPlayingAlbumBackView", "_reloadNormalViews", (IMP)dk6_mus_2d79c, &mus_2d79c },
    { "IUNowPlayingAlbumBackView", "_reloadCoverFlowViews", (IMP)dk6_mus_2d7c4, &mus_2d7c4 },
    { "IUNowPlayingAlbumBackView", "layoutSubviews", (IMP)dk6_mus_2d7ec, &mus_2d7ec },
    { "IUNowPlayingAlbumBackView", "didMoveToWindow", (IMP)dk6_mus_2d814, &mus_2d814 },
    { "IUFlipperButton", "initWithImage:", (IMP)dk6_mus_2d85c, &mus_2d85c },
    { "IUFlipperButton", "setBackImage:", (IMP)dk6_mus_2d984, &mus_2d984 },
    { "IUiPodMoreNavigationController", "tabBarItem", (IMP)dk6_mus_2db04, &mus_2db04 },
    { "IUArrayCellConfiguration", "imageAtIndex:withModifiers:", (IMP)dk6_mus_2e098, &mus_2e098 },
    { "IUTableCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e21c, &mus_2e21c },
    { "IUTableCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e2fc, &mus_2e2fc },
    { "IUSongCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e330, &mus_2e330 },
    { "IUSongCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e410, &mus_2e410 },
    { "IUMusicMoreListCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e444, &mus_2e444 },
    { "IUMusicMoreListCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e524, &mus_2e524 },
    { "IUMusicActionRowCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e558, &mus_2e558 },
    { "IUMusicActionRowCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e638, &mus_2e638 },
    { "IUAlbumCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e66c, &mus_2e66c },
    { "IUAlbumCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e74c, &mus_2e74c },
    { "IUPlaylistCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e780, &mus_2e780 },
    { "IUPlaylistCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e860, &mus_2e860 },
    { "IUMusicGroupCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e894, &mus_2e894 },
    { "IUMusicGroupCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e974, &mus_2e974 },
    { "IUMusicSearchResultCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2e9a8, &mus_2e9a8 },
    { "IUMusicSearchResultCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2ea88, &mus_2ea88 },
    { "IUMusicPodcastCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2eabc, &mus_2eabc },
    { "IUMusicPodcastCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2eb9c, &mus_2eb9c },
    { "IUHyperlinkCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2ebd0, &mus_2ebd0 },
    { "IUHyperlinkCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2ecb0, &mus_2ecb0 },
    { "IUMusicSimpleGroupCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2ece4, &mus_2ece4 },
    { "IUGroupCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2edc4, &mus_2edc4 },
    { "IUSimpleCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2eea4, &mus_2eea4 },
    { "IUSearchResultCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2ef84, &mus_2ef84 },
    { "IUPodcastCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f064, &mus_2f064 },
    { "IUAudioBookCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f144, &mus_2f144 },
    { "IUMovieCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f224, &mus_2f224 },
    { "IUMusicVideoCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f304, &mus_2f304 },
    { "IUTelevisionCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f3e4, &mus_2f3e4 },
    { "SharedLibraryCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f4c4, &mus_2f4c4 },
    { "HomeSharingActionRowCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f5a4, &mus_2f5a4 },
    { "UIColor", "backgroundColorWithModifiers:", (IMP)dk6_mus_2f684, &mus_2f684 },
    { "IUTrackInAlbumCellConfiguration", "backgroundColorWithModifiers:", (IMP)dk6_mus_2f6d8, &mus_2f6d8 },
    { "IUTrackInAlbumCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f72c, &mus_2f72c },
    { "IUTrackInAlbumCellConfiguration", "getShadowColor:offset:forLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f7b2, &mus_2f7b2 },
    { "IUTrackInAlbumCellConfiguration", "drawBackgroundWithModifiers:", (IMP)dk6_mus_2f7e4, &mus_2f7e4 },
    { "IUBackOfAlbumCellConfiguration", "colorForLabelAtIndex:withModifiers:", (IMP)dk6_mus_2f864, &mus_2f864 },
    { "IUBackOfAlbumCellConfiguration", "drawWithModifiers:", (IMP)dk6_mus_2f950, &mus_2f950 },
    { "IUMediaTableCellContentView", "drawBackgroundInRect:", (IMP)dk6_mus_2f9d0, &mus_2f9d0 },
    { "IUMediaTableCellContentView", "drawContentInRect:", (IMP)dk6_mus_2fa6e, &mus_2fa6e },
    { "IUMediaTableCellContentView", "_updateSubviewBackgrounds", (IMP)dk6_mus_2fb0c, &mus_2fb0c },
    { "MPPlaybackControlsView", "newButtonForPart:", (IMP)dk6_mus_2fc68, &mus_2fc68 },
    { "MPPlaybackControlsView", "reloadView", (IMP)dk6_mus_2fd78, &mus_2fd78 },
    { "MPPlaybackControlsView", "_updateButtonVisibility", (IMP)dk6_mus_2fde8, &mus_2fde8 },
    { "MPPlaybackControlsView", "_changeGeniusImageToNormalImage:", (IMP)dk6_mus_2fe58, &mus_2fe58 },
    { "MPPlaybackControlsView", "_changeGeniusImageToPressedImage:", (IMP)dk6_mus_2ff74, &mus_2ff74 },
    { "MPPlaybackControlsView", "layoutSubviews", (IMP)dk6_mus_30090, &mus_30090 },
    { "MPPlaybackControlsView", "didMoveToWindow", (IMP)dk6_mus_30100, &mus_30100 },
    { "MusicScalingFlipView", "_performFlipReversed:animated:", (IMP)dk6_mus_30190, &mus_30190 },
    { "MusicScalingFlipView", "setFrame:", (IMP)dk6_mus_301b8, &mus_301b8 },
    { "MusicScalingFlipView", "layoutSubviews", (IMP)dk6_mus_301f0, &mus_301f0 },
    { "MusicScalingFlipView", "didMoveToWindow", (IMP)dk6_mus_30218, &mus_30218 },
    { "MusicAlbumSectionView", "layoutSubviews", (IMP)dk6_mus_30260, &mus_30260 },
    { "MusicAlbumSectionView", "didMoveToWindow", (IMP)dk6_mus_30288, &mus_30288 },
    { "MusicAlbumTableViewCell", "setBackgroundColor:", (IMP)dk6_mus_302d0, &mus_302d0 },
    { "MusicAlbumTableViewCell", "setSelected:animated:", (IMP)dk6_mus_30424, &mus_30424 },
    { "MusicAlbumTableViewCell", "setHighlighted:animated:", (IMP)dk6_mus_3044c, &mus_3044c },
    { "MusicAlbumTableViewCell", "layoutSubviews", (IMP)dk6_mus_30474, &mus_30474 },
    { "MusicAlbumTableViewCell", "didMoveToWindow", (IMP)dk6_mus_3049c, &mus_3049c },
    { "MusicSongTableViewCell", "setBackgroundColor:", (IMP)dk6_mus_304e4, &mus_304e4 },
    { "MusicSongTableViewCell", "setSelected:animated:", (IMP)dk6_mus_30638, &mus_30638 },
    { "MusicSongTableViewCell", "setHighlighted:animated:", (IMP)dk6_mus_30660, &mus_30660 },
    { "MusicSongTableViewCell", "layoutSubviews", (IMP)dk6_mus_30688, &mus_30688 },
    { "MusicSongTableViewCell", "didMoveToWindow", (IMP)dk6_mus_306b0, &mus_306b0 },
    { "MusicPlaylistSongTableViewCell", "setBackgroundColor:", (IMP)dk6_mus_306f8, &mus_306f8 },
    { "MusicPlaylistSongTableViewCell", "setSelected:animated:", (IMP)dk6_mus_3084c, &mus_3084c },
    { "MusicPlaylistSongTableViewCell", "setHighlighted:animated:", (IMP)dk6_mus_30874, &mus_30874 },
    { "MusicPlaylistSongTableViewCell", "layoutSubviews", (IMP)dk6_mus_3089c, &mus_3089c },
    { "MusicPlaylistSongTableViewCell", "didMoveToWindow", (IMP)dk6_mus_308c4, &mus_308c4 },
    { "MusicNavigationTabButton", "layoutSubviews", (IMP)dk6_mus_3090c, &mus_3090c },
    { "MusicNavigationTabButton", "didMoveToWindow", (IMP)dk6_mus_30988, &mus_30988 },
    { "MusicSearchField", "layoutSubviews", (IMP)dk6_mus_30a44, &mus_30a44 },
    { "MusicSearchField", "didMoveToWindow", (IMP)dk6_mus_30a72, &mus_30a72 },
};

const dk6_hook_t *dk6_music_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(kMusicHooks) / sizeof(kMusicHooks[0]);
    return kMusicHooks;
}
