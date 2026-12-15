// bar and control hooks, registered in the order the original installed them
// every replacement forwards to the method it replaced and only changes the
// arguments the palette owns

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"
#import "darkos6_rules.h"

#pragma mark - navigation bar

static IMP br_nav_set_translucent;
static IMP br_nav_set_background_image;
static IMP br_nav_set_shadow_image;
static IMP br_nav_layout_subviews;

static void dk6_nav_set_translucent(UINavigationBar *self, SEL _cmd, BOOL translucent)
{
    // a translucent bar would let the light content behind it show through
    if (darkos6_theme_enabled())
        translucent = NO;
    ((void (*)(id, SEL, BOOL))br_nav_set_translucent)(self, _cmd, translucent);
}

static void dk6_nav_set_background_image(UINavigationBar *self, SEL _cmd, UIImage *image,
                                         UIBarMetrics metrics)
{
    // a nil image drops the stock gradient for every metric
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *, UIBarMetrics))br_nav_set_background_image)(self, _cmd, image,
                                                                             metrics);
}

static void dk6_nav_set_shadow_image(UINavigationBar *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_nav_set_shadow_image)(self, _cmd, image);
}

static void dk6_nav_layout_subviews(UINavigationBar *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_nav_layout_subviews)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    if ([self isTranslucent])
        [self setTranslucent:NO];
    if ([self barStyle] != UIBarStyleBlack)
        [self setBarStyle:UIBarStyleBlack];

    [self setBackgroundImage:nil forBarMetrics:UIBarMetricsDefault];
    [self setBackgroundImage:nil forBarMetrics:UIBarMetricsLandscapePhone];
    [self setShadowImage:nil];
    [self setTintColor:darkos6_color_panel_alt()];

    NSMutableDictionary *attributes = [NSMutableDictionary dictionary];
    [attributes setObject:darkos6_color_text_primary() forKey:UITextAttributeTextColor];
    [attributes setObject:darkos6_color_shadow() forKey:UITextAttributeTextShadowColor];
    [attributes setObject:[NSValue valueWithUIOffset:UIOffsetMake(0, -1)]
                   forKey:UITextAttributeTextShadowOffset];
    [self setTitleTextAttributes:attributes];
}

#pragma mark - navigation item

static IMP br_nav_item_title_color;
static IMP br_nav_item_default_font_color;
static IMP br_nav_item_use_silver_look;
static IMP br_nav_item_text_color;
static IMP br_nav_item_text_shadow_color;
static IMP br_nav_item_text_shadow_offset;
static IMP br_nav_item_layout_subviews;

static UIColor *dk6_nav_item_title_color(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_primary();
    return ((UIColor *(*)(id, SEL))br_nav_item_title_color)(self, _cmd);
}

static UIColor *dk6_nav_item_default_font_color(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_primary();
    return ((UIColor *(*)(id, SEL))br_nav_item_default_font_color)(self, _cmd);
}

static BOOL dk6_nav_item_use_silver_look(id self, SEL _cmd, UIBarStyle style)
{
    if (darkos6_theme_enabled())
        return NO;
    return ((BOOL (*)(id, SEL, UIBarStyle))br_nav_item_use_silver_look)(self, _cmd, style);
}

static UIColor *dk6_nav_item_text_color(id self, SEL _cmd, UIBarStyle style)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_primary();
    return ((UIColor *(*)(id, SEL, UIBarStyle))br_nav_item_text_color)(self, _cmd, style);
}

static UIColor *dk6_nav_item_text_shadow_color(id self, SEL _cmd, UIBarStyle style)
{
    if (darkos6_theme_enabled())
        return darkos6_color_shadow();
    return ((UIColor *(*)(id, SEL, UIBarStyle))br_nav_item_text_shadow_color)(self, _cmd, style);
}

// the method returns uioffset through a hidden buffer on armv7, so the hook keeps
// the same abi instead of using the normal struct return
static void dk6_nav_item_text_shadow_offset(UIOffset *offset, id self, SEL _cmd, UIBarStyle style)
{
    if (darkos6_theme_enabled()) {
        offset->horizontal = 0;
        offset->vertical = -1;
        return;
    }
    ((void (*)(UIOffset *, id, SEL, UIBarStyle))br_nav_item_text_shadow_offset)(offset, self, _cmd,
                                                                                style);
}

static void dk6_nav_item_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_nav_item_layout_subviews)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    for (UIView *subview in [self subviews]) {
        if (![subview isKindOfClass:[UILabel class]])
            continue;
        UILabel *label = (UILabel *)subview;
        [label setTextColor:darkos6_color_text_primary()];
        [label setShadowColor:darkos6_color_shadow()];
        [label setShadowOffset:CGSizeMake(0, -1)];
    }
}

#pragma mark - toolbar

static IMP br_toolbar_set_background_image;
static IMP br_toolbar_layout_subviews;

static void dk6_toolbar_set_background_image(UIToolbar *self, SEL _cmd, UIImage *image,
                                             UIToolbarPosition position, UIBarMetrics metrics)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *, UIToolbarPosition, UIBarMetrics))br_toolbar_set_background_image)(
        self, _cmd, image, position, metrics);
}

static void dk6_toolbar_layout_subviews(UIToolbar *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_toolbar_layout_subviews)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    [self setBackgroundImage:nil forToolbarPosition:UIToolbarPositionAny
                 barMetrics:UIBarMetricsDefault];
    [self setBackgroundImage:nil forToolbarPosition:UIToolbarPositionAny
                 barMetrics:UIBarMetricsLandscapePhone];
    if ([self respondsToSelector:@selector(setShadowImage:forToolbarPosition:)])
        [self setShadowImage:nil forToolbarPosition:UIToolbarPositionAny];
    [self setTintColor:darkos6_color_panel_alt()];
}

#pragma mark - tab bar

static IMP br_tab_set_tint_color;
static IMP br_tab_set_background_image;
static IMP br_tab_set_selection_indicator;
static IMP br_tab_set_selection_indicator_private;
static IMP br_tab_set_shadow_image;
static IMP br_tab_set_divider_image;
static IMP br_tab_add_subview;
static IMP br_tab_layout_subviews;
static IMP br_tab_did_move_to_window;

static void dk6_tab_set_tint_color(UITabBar *self, SEL _cmd, UIColor *color)
{
    // tint colours the bar background and the unselected item artwork
    if (darkos6_theme_enabled())
        color = darkos6_color_panel_alt();
    ((void (*)(id, SEL, UIColor *))br_tab_set_tint_color)(self, _cmd, color);
}

static void dk6_tab_set_background_image(UITabBar *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_tab_set_background_image)(self, _cmd, image);
}

static void dk6_tab_set_selection_indicator(UITabBar *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_tab_set_selection_indicator)(self, _cmd, image);
}

static void dk6_tab_set_selection_indicator_private(UITabBar *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_tab_set_selection_indicator_private)(self, _cmd, image);
}

static void dk6_tab_set_shadow_image(UITabBar *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_tab_set_shadow_image)(self, _cmd, image);
}

static void dk6_tab_set_divider_image(UITabBar *self, SEL _cmd, UIImage *image,
                                      UIControlState left_state, UIControlState right_state)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *, UIControlState, UIControlState))br_tab_set_divider_image)(
        self, _cmd, image, left_state, right_state);
}

// shared by the layout and window entry points so both produce the same chrome
static void dk6_apply_tab_bar_palette(UITabBar *bar)
{
    [bar setTintColor:darkos6_color_panel_alt()];
    [bar setBackgroundImage:nil];
    [bar setSelectionIndicatorImage:nil];
    [bar setShadowImage:nil];
    if (dk6_color_is_light([bar backgroundColor]))
        [bar setBackgroundColor:darkos6_color_panel()];
    [bar setNeedsDisplay];
}

static void dk6_tab_add_subview(UITabBar *self, SEL _cmd, UIView *subview)
{
    ((void (*)(id, SEL, UIView *))br_tab_add_subview)(self, _cmd, subview);
    if (!darkos6_theme_enabled() || !darkos6_icon_tint_enabled())
        return;
    // the swappable item view draws its own artwork and takes the bar tint
    if (dk6_is_kind_of(subview, "UITabBarSwappableImageView"))
        return;
    dk6_theme_icon_view(subview);
}

static void dk6_tab_layout_subviews(UITabBar *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_tab_layout_subviews)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_apply_tab_bar_palette(self);
}

static void dk6_tab_did_move_to_window(UITabBar *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_tab_did_move_to_window)(self, _cmd);
    if (darkos6_theme_enabled() && [self window] != nil)
        dk6_apply_tab_bar_palette(self);
}

#pragma mark - tab bar item artwork

static IMP br_tab_swappable_init;
static IMP br_tab_swappable_set_image;
static IMP br_tab_swappable_set_alternate_image;

// the bar keeps its own tint palette, so the item artwork is forwarded unchanged
// and only the chrome around it is repainted
static void dk6_clear_light_background(UIView *view)
{
    // a light plate behind the artwork reads as a white tile on the dark bar
    if (dk6_color_is_light([view backgroundColor]))
        [view setBackgroundColor:[UIColor clearColor]];
}

static id dk6_tab_swappable_init(id self, SEL _cmd, UIImage *image, UIImage *alternate_image)
{
    id view = ((id (*)(id, SEL, UIImage *, UIImage *))br_tab_swappable_init)(self, _cmd, image,
                                                                             alternate_image);
    if (darkos6_theme_enabled())
        dk6_clear_light_background((UIView *)view);
    return view;
}

static void dk6_tab_swappable_set_image(id self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))br_tab_swappable_set_image)(self, _cmd, image);
    if (darkos6_theme_enabled())
        dk6_clear_light_background((UIView *)self);
}

static void dk6_tab_swappable_set_alternate_image(id self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))br_tab_swappable_set_alternate_image)(self, _cmd, image);
    if (darkos6_theme_enabled())
        dk6_clear_light_background((UIView *)self);
}

#pragma mark - search bar

static IMP br_search_set_background_image;
static IMP br_search_layout_subviews;

static void dk6_search_set_background_image(UISearchBar *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_search_set_background_image)(self, _cmd, image);
}

// text entry keeps the palette text colour and drops the light field plate
static void dk6_theme_text_field(UITextField *field)
{
    [field setTextColor:darkos6_color_text_primary()];
    // the stock plate is a white image, so it has to be removed rather than tinted
    if ([field background] != nil) {
        [field setBackground:nil];
        [field setDisabledBackground:nil];
    }
    if (dk6_color_is_light([field backgroundColor]))
        [field setBackgroundColor:[UIColor clearColor]];
}

static void dk6_search_layout_subviews(UISearchBar *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_search_layout_subviews)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    [self setBackgroundImage:nil];
    [self setTintColor:darkos6_color_panel_alt()];

    // the field and the icon wells sit one or two levels below the bar
    for (UIView *subview in [self subviews]) {
        if ([subview isKindOfClass:[UITextField class]])
            dk6_theme_text_field((UITextField *)subview);
        else if ([subview isKindOfClass:[UIImageView class]])
            [subview setBackgroundColor:[UIColor clearColor]];

        for (UIView *inner in [subview subviews]) {
            if ([inner isKindOfClass:[UITextField class]])
                dk6_theme_text_field((UITextField *)inner);
            else if ([inner isKindOfClass:[UIImageView class]])
                [inner setBackgroundColor:[UIColor clearColor]];
        }
    }
    [self setNeedsDisplay];
}

#pragma mark - text field

static IMP br_text_field_set_text_color;
static IMP br_text_field_layout_subviews;

static void dk6_text_field_set_text_color(UITextField *self, SEL _cmd, UIColor *color)
{
    if (darkos6_theme_enabled())
        color = darkos6_color_text_primary();
    ((void (*)(id, SEL, UIColor *))br_text_field_set_text_color)(self, _cmd, color);
}

static void dk6_text_field_layout_subviews(UITextField *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_text_field_layout_subviews)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_theme_text_field(self);
}

#pragma mark - segmented control

static IMP br_segmented_set_tint_color;
static IMP br_segmented_set_background_image;
static IMP br_segmented_set_divider_image;
static IMP br_segmented_set_selected_index;
static IMP br_segmented_touches_began;
static IMP br_segmented_touches_moved;
static IMP br_segmented_touches_ended;
static IMP br_segmented_touches_cancelled;
static IMP br_segmented_did_move_to_window;
static IMP br_segmented_layout_subviews;

static IMP br_segment_set_draw_mode;
static IMP br_segment_set_highlighted;
static IMP br_segment_set_selected;
static IMP br_segment_update_for_appearance;
static IMP br_segment_update_text_colors;
static IMP br_segment_divider_image;
static IMP br_segment_divider_is_custom;
static IMP br_segment_insert_divider_view;
static IMP br_segment_update_divider_view;
static IMP br_segment_update_background_image;
static IMP br_segment_update_textured_background_image;
static IMP br_segment_layout_subviews;
static IMP br_segment_did_move_to_superview;

// selected and pressed rows sit one step above the bar surface
static BOOL g_segment_painting;

static void dk6_segment_paint(id segment)
{
    // setBackgroundColor can re-enter the segment update hooks, so a palette pass
    // must not stack on itself
    if (g_segment_painting)
        return;
    if (!darkos6_theme_enabled() || ![segment isKindOfClass:[UIView class]])
        return;

    g_segment_painting = YES;

    BOOL active = NO;
    if ([segment respondsToSelector:@selector(isSelected)] && [segment isSelected])
        active = YES;
    if ([segment respondsToSelector:@selector(isHighlighted)] && [segment isHighlighted])
        active = YES;

    [(UIView *)segment setBackgroundColor:(active ? darkos6_color_panel_deep()
                                                  : darkos6_color_panel_alt())];

    for (UIView *subview in [(UIView *)segment subviews]) {
        if ([subview isKindOfClass:[UILabel class]])
            [(UILabel *)subview setTextColor:darkos6_color_text_primary()];
        else if ([subview isKindOfClass:[UIImageView class]])
            [subview setBackgroundColor:[UIColor clearColor]];
    }

    g_segment_painting = NO;
}

static void dk6_refresh_segmented_control(UISegmentedControl *control)
{
    if (!darkos6_theme_enabled())
        return;
    if ([control tintColor] != darkos6_color_panel_alt())
        [control setTintColor:darkos6_color_panel_alt()];
    for (UIView *subview in [control subviews])
        dk6_segment_paint(subview);
}

static void dk6_refresh_segment_parent(id segment)
{
    UIView *parent = [(UIView *)segment superview];
    if ([parent isKindOfClass:[UISegmentedControl class]])
        dk6_refresh_segmented_control((UISegmentedControl *)parent);
}

static void dk6_segmented_set_tint_color(UISegmentedControl *self, SEL _cmd, UIColor *color)
{
    if (darkos6_theme_enabled())
        color = darkos6_color_panel_alt();
    ((void (*)(id, SEL, UIColor *))br_segmented_set_tint_color)(self, _cmd, color);
}

static void dk6_segmented_set_background_image(UISegmentedControl *self, SEL _cmd, UIImage *image,
                                               UIControlState state, UIBarMetrics metrics)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *, UIControlState, UIBarMetrics))br_segmented_set_background_image)(
        self, _cmd, image, state, metrics);
}

static void dk6_segmented_set_divider_image(UISegmentedControl *self, SEL _cmd, UIImage *image,
                                            UIControlState left_state, UIControlState right_state,
                                            UIBarMetrics metrics)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *, UIControlState, UIControlState, UIBarMetrics))
         br_segmented_set_divider_image)(self, _cmd, image, left_state, right_state, metrics);
}

static void dk6_segmented_set_selected_index(UISegmentedControl *self, SEL _cmd, NSInteger index)
{
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
    ((void (*)(id, SEL, NSInteger))br_segmented_set_selected_index)(self, _cmd, index);
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
}

static void dk6_segmented_touches_began(UISegmentedControl *self, SEL _cmd, NSSet *touches,
                                        UIEvent *event)
{
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
    ((void (*)(id, SEL, NSSet *, UIEvent *))br_segmented_touches_began)(self, _cmd, touches, event);
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
}

static void dk6_segmented_touches_moved(UISegmentedControl *self, SEL _cmd, NSSet *touches,
                                        UIEvent *event)
{
    ((void (*)(id, SEL, NSSet *, UIEvent *))br_segmented_touches_moved)(self, _cmd, touches, event);
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
}

static void dk6_segmented_touches_ended(UISegmentedControl *self, SEL _cmd, NSSet *touches,
                                        UIEvent *event)
{
    ((void (*)(id, SEL, NSSet *, UIEvent *))br_segmented_touches_ended)(self, _cmd, touches, event);
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
}

static void dk6_segmented_touches_cancelled(UISegmentedControl *self, SEL _cmd, NSSet *touches,
                                            UIEvent *event)
{
    ((void (*)(id, SEL, NSSet *, UIEvent *))br_segmented_touches_cancelled)(self, _cmd, touches,
                                                                             event);
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
}

static void dk6_segmented_did_move_to_window(UISegmentedControl *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segmented_did_move_to_window)(self, _cmd);
    if (darkos6_theme_enabled() && [self window] != nil)
        dk6_refresh_segmented_control(self);
}

static void dk6_segmented_layout_subviews(UISegmentedControl *self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
    ((void (*)(id, SEL))br_segmented_layout_subviews)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_refresh_segmented_control(self);
}

#pragma mark - segment

static void dk6_segment_set_draw_mode(id self, SEL _cmd, NSInteger mode)
{
    // mode 0 keeps the row on the flat palette background instead of a texture
    if (darkos6_theme_enabled())
        mode = 0;
    ((void (*)(id, SEL, NSInteger))br_segment_set_draw_mode)(self, _cmd, mode);
}

static void dk6_segment_set_highlighted(id self, SEL _cmd, BOOL highlighted)
{
    if (darkos6_theme_enabled())
        dk6_refresh_segment_parent(self);
    ((void (*)(id, SEL, BOOL))br_segment_set_highlighted)(self, _cmd, highlighted);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_set_selected(id self, SEL _cmd, BOOL selected)
{
    if (darkos6_theme_enabled())
        dk6_refresh_segment_parent(self);
    ((void (*)(id, SEL, BOOL))br_segment_set_selected)(self, _cmd, selected);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_update_for_appearance(id self, SEL _cmd, id appearance, NSInteger style)
{
    ((void (*)(id, SEL, id, NSInteger))br_segment_update_for_appearance)(self, _cmd, appearance,
                                                                          style);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_update_text_colors(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segment_update_text_colors)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static UIImage *dk6_segment_divider_image(id self, SEL _cmd)
{
    UIImage *image = ((UIImage *(*)(id, SEL))br_segment_divider_image)(self, _cmd);
    if (!darkos6_theme_enabled())
        return image;
    return nil;
}

static UIImage *dk6_segment_divider_is_custom(id self, SEL _cmd, BOOL is_custom)
{
    UIImage *image = ((UIImage *(*)(id, SEL, BOOL))br_segment_divider_is_custom)(self, _cmd,
                                                                                 is_custom);
    if (!darkos6_theme_enabled())
        return image;
    return nil;
}

static void dk6_segment_insert_divider_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segment_insert_divider_view)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_update_divider_view(id self, SEL _cmd, NSInteger segment)
{
    ((void (*)(id, SEL, NSInteger))br_segment_update_divider_view)(self, _cmd, segment);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_update_background_image(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segment_update_background_image)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_update_textured_background_image(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segment_update_textured_background_image)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segment_layout_subviews)(self, _cmd);
    if (darkos6_theme_enabled())
        dk6_segment_paint(self);
}

static void dk6_segment_did_move_to_superview(id self, SEL _cmd)
{
    ((void (*)(id, SEL))br_segment_did_move_to_superview)(self, _cmd);
    if (darkos6_theme_enabled() && [(UIView *)self superview] != nil)
        dk6_segment_paint(self);
}

#pragma mark - slider

static IMP br_slider_set_minimum_image;
static IMP br_slider_set_maximum_image;
static IMP br_slider_layout_subviews;

static void dk6_slider_set_minimum_image(UISlider *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_slider_set_minimum_image)(self, _cmd, image);
}

static void dk6_slider_set_maximum_image(UISlider *self, SEL _cmd, UIImage *image)
{
    if (darkos6_theme_enabled())
        image = nil;
    ((void (*)(id, SEL, UIImage *))br_slider_set_maximum_image)(self, _cmd, image);
}

// the original registered a thunk that only forwards to the layout implementation
static void dk6_slider_layout_subviews(UISlider *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_slider_layout_subviews)(self, _cmd);
}

#pragma mark - activity indicator

static IMP br_indicator_init;
static IMP br_indicator_set_style;
static IMP br_indicator_did_move_to_window;

static UIActivityIndicatorViewStyle dk6_indicator_style(UIActivityIndicatorViewStyle style)
{
    // the grey spinner disappears on the dark panel, the white one does not
    if (style == UIActivityIndicatorViewStyleGray)
        return UIActivityIndicatorViewStyleWhite;
    return style;
}

static id dk6_indicator_init(UIActivityIndicatorView *self, SEL _cmd,
                             UIActivityIndicatorViewStyle style)
{
    if (darkos6_theme_enabled())
        style = dk6_indicator_style(style);
    return ((id (*)(id, SEL, UIActivityIndicatorViewStyle))br_indicator_init)(self, _cmd, style);
}

static void dk6_indicator_set_style(UIActivityIndicatorView *self, SEL _cmd,
                                    UIActivityIndicatorViewStyle style)
{
    if (darkos6_theme_enabled())
        style = dk6_indicator_style(style);
    ((void (*)(id, SEL, UIActivityIndicatorViewStyle))br_indicator_set_style)(self, _cmd, style);
}

static void dk6_indicator_did_move_to_window(UIActivityIndicatorView *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_indicator_did_move_to_window)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    if ([self activityIndicatorViewStyle] == UIActivityIndicatorViewStyleGray)
        [self setActivityIndicatorViewStyle:UIActivityIndicatorViewStyleWhite];
}

static const dk6_hook_t g_bars_hooks[] = {
    { "UINavigationBar", "setTranslucent:", (IMP)dk6_nav_set_translucent, &br_nav_set_translucent },
    { "UINavigationBar", "setBackgroundImage:forBarMetrics:", (IMP)dk6_nav_set_background_image,
      &br_nav_set_background_image },
    { "UINavigationBar", "setShadowImage:", (IMP)dk6_nav_set_shadow_image,
      &br_nav_set_shadow_image },
    { "UINavigationBar", "layoutSubviews", (IMP)dk6_nav_layout_subviews, &br_nav_layout_subviews },
    { "UINavigationItemView", "_titleColor", (IMP)dk6_nav_item_title_color,
      &br_nav_item_title_color },
    { "UINavigationItemView", "_defaultFontColor", (IMP)dk6_nav_item_default_font_color,
      &br_nav_item_default_font_color },
    { "UINavigationItemView", "_useSilverLookForBarStyle:", (IMP)dk6_nav_item_use_silver_look,
      &br_nav_item_use_silver_look },
    { "UINavigationItemView", "_currentTextColorForBarStyle:", (IMP)dk6_nav_item_text_color,
      &br_nav_item_text_color },
    { "UINavigationItemView", "_currentTextShadowColorForBarStyle:",
      (IMP)dk6_nav_item_text_shadow_color, &br_nav_item_text_shadow_color },
    { "UINavigationItemView", "_currentTextShadowOffsetForBarStyle:",
      (IMP)dk6_nav_item_text_shadow_offset, &br_nav_item_text_shadow_offset },
    { "UINavigationItemView", "layoutSubviews", (IMP)dk6_nav_item_layout_subviews,
      &br_nav_item_layout_subviews },
    { "UIToolbar", "setBackgroundImage:forToolbarPosition:barMetrics:",
      (IMP)dk6_toolbar_set_background_image, &br_toolbar_set_background_image },
    { "UIToolbar", "layoutSubviews", (IMP)dk6_toolbar_layout_subviews, &br_toolbar_layout_subviews },
    { "UITabBar", "setTintColor:", (IMP)dk6_tab_set_tint_color, &br_tab_set_tint_color },
    { "UITabBar", "setBackgroundImage:", (IMP)dk6_tab_set_background_image,
      &br_tab_set_background_image },
    { "UITabBar", "setSelectionIndicatorImage:", (IMP)dk6_tab_set_selection_indicator,
      &br_tab_set_selection_indicator },
    { "UITabBar", "_setSelectionIndicatorImage:", (IMP)dk6_tab_set_selection_indicator_private,
      &br_tab_set_selection_indicator_private },
    { "UITabBar", "setShadowImage:", (IMP)dk6_tab_set_shadow_image, &br_tab_set_shadow_image },
    { "UITabBar", "_setDividerImage:forLeftButtonState:rightButtonState:",
      (IMP)dk6_tab_set_divider_image, &br_tab_set_divider_image },
    { "UITabBar", "addSubview:", (IMP)dk6_tab_add_subview, &br_tab_add_subview },
    { "UITabBar", "layoutSubviews", (IMP)dk6_tab_layout_subviews, &br_tab_layout_subviews },
    { "UITabBar", "didMoveToWindow", (IMP)dk6_tab_did_move_to_window, &br_tab_did_move_to_window },
    { "UITabBarSwappableImageView", "initWithImage:alternateImage:", (IMP)dk6_tab_swappable_init,
      &br_tab_swappable_init },
    { "UITabBarSwappableImageView", "setImage:", (IMP)dk6_tab_swappable_set_image,
      &br_tab_swappable_set_image },
    { "UITabBarSwappableImageView", "setAlternateImage:",
      (IMP)dk6_tab_swappable_set_alternate_image, &br_tab_swappable_set_alternate_image },
    { "UISearchBar", "setBackgroundImage:", (IMP)dk6_search_set_background_image,
      &br_search_set_background_image },
    { "UISearchBar", "layoutSubviews", (IMP)dk6_search_layout_subviews, &br_search_layout_subviews },
    { "UITextField", "setTextColor:", (IMP)dk6_text_field_set_text_color,
      &br_text_field_set_text_color },
    { "UITextField", "layoutSubviews", (IMP)dk6_text_field_layout_subviews,
      &br_text_field_layout_subviews },
    { "UISegmentedControl", "setTintColor:", (IMP)dk6_segmented_set_tint_color,
      &br_segmented_set_tint_color },
    { "UISegmentedControl", "setBackgroundImage:forState:barMetrics:",
      (IMP)dk6_segmented_set_background_image, &br_segmented_set_background_image },
    { "UISegmentedControl", "setDividerImage:forLeftSegmentState:rightSegmentState:barMetrics:",
      (IMP)dk6_segmented_set_divider_image, &br_segmented_set_divider_image },
    { "UISegmentedControl", "setSelectedSegmentIndex:", (IMP)dk6_segmented_set_selected_index,
      &br_segmented_set_selected_index },
    { "UISegmentedControl", "touchesBegan:withEvent:", (IMP)dk6_segmented_touches_began,
      &br_segmented_touches_began },
    { "UISegmentedControl", "touchesMoved:withEvent:", (IMP)dk6_segmented_touches_moved,
      &br_segmented_touches_moved },
    { "UISegmentedControl", "touchesEnded:withEvent:", (IMP)dk6_segmented_touches_ended,
      &br_segmented_touches_ended },
    { "UISegmentedControl", "touchesCancelled:withEvent:", (IMP)dk6_segmented_touches_cancelled,
      &br_segmented_touches_cancelled },
    { "UISegmentedControl", "didMoveToWindow", (IMP)dk6_segmented_did_move_to_window,
      &br_segmented_did_move_to_window },
    { "UISegmentedControl", "layoutSubviews", (IMP)dk6_segmented_layout_subviews,
      &br_segmented_layout_subviews },
    { "UISegment", "setDrawMode:", (IMP)dk6_segment_set_draw_mode, &br_segment_set_draw_mode },
    { "UISegment", "setHighlighted:", (IMP)dk6_segment_set_highlighted,
      &br_segment_set_highlighted },
    { "UISegment", "setSelected:", (IMP)dk6_segment_set_selected, &br_segment_set_selected },
    { "UISegment", "updateForAppearance:style:", (IMP)dk6_segment_update_for_appearance,
      &br_segment_update_for_appearance },
    { "UISegment", "_updateTextColors", (IMP)dk6_segment_update_text_colors,
      &br_segment_update_text_colors },
    { "UISegment", "_dividerImage", (IMP)dk6_segment_divider_image, &br_segment_divider_image },
    { "UISegment", "_dividerImageIsCustom:", (IMP)dk6_segment_divider_is_custom,
      &br_segment_divider_is_custom },
    { "UISegment", "insertDividerView", (IMP)dk6_segment_insert_divider_view,
      &br_segment_insert_divider_view },
    { "UISegment", "updateDividerViewForChangedSegment:", (IMP)dk6_segment_update_divider_view,
      &br_segment_update_divider_view },
    { "UISegment", "_updateBackgroundImage", (IMP)dk6_segment_update_background_image,
      &br_segment_update_background_image },
    { "UISegment", "_updateTexturedBackgroundImage",
      (IMP)dk6_segment_update_textured_background_image,
      &br_segment_update_textured_background_image },
    { "UISegment", "layoutSubviews", (IMP)dk6_segment_layout_subviews,
      &br_segment_layout_subviews },
    { "UISegment", "didMoveToSuperview", (IMP)dk6_segment_did_move_to_superview,
      &br_segment_did_move_to_superview },
    { "UISlider", "setMinimumValueImage:", (IMP)dk6_slider_set_minimum_image,
      &br_slider_set_minimum_image },
    { "UISlider", "setMaximumValueImage:", (IMP)dk6_slider_set_maximum_image,
      &br_slider_set_maximum_image },
    { "UISlider", "layoutSubviews", (IMP)dk6_slider_layout_subviews, &br_slider_layout_subviews },
    { "UIActivityIndicatorView", "initWithActivityIndicatorStyle:", (IMP)dk6_indicator_init,
      &br_indicator_init },
    { "UIActivityIndicatorView", "setActivityIndicatorViewStyle:",
      (IMP)dk6_indicator_set_style, &br_indicator_set_style },
    { "UIActivityIndicatorView", "didMoveToWindow", (IMP)dk6_indicator_did_move_to_window,
      &br_indicator_did_move_to_window },
};

const dk6_hook_t *dk6_bars_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(g_bars_hooks) / sizeof(g_bars_hooks[0]);
    return g_bars_hooks;
}
