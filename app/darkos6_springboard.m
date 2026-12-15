// springboard icon, folder and notification surfaces
// each hook restores the original first and then reapplies the icon state, the
// same order the original callbacks used

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"
#import "darkos6_rules.h"
#import "darkos6_substrate.h"
#import <QuartzCore/QuartzCore.h>

// original implementations, one slot per decompiled callback
static IMP sb_9e2c;
static IMP sb_9e6a;
static IMP sb_9ea0;
static IMP sb_9ec6;
static IMP sb_9ee6;
static IMP sb_9f08;
static IMP sb_9fe4;
static IMP sb_a004;
static IMP sb_a02a;
static IMP sb_a056;
static IMP sb_a09e;
static IMP sb_a0c4;
static IMP sb_a1a0;
static IMP sb_a27c;
static IMP sb_a29c;
static IMP sb_a2bc;
static IMP sb_a2e2;
static IMP sb_a308;
static IMP sb_a328;
static IMP sb_a348;
static IMP sb_a36e;
static IMP sb_a3b6;
static IMP sb_a3dc;
static IMP sb_a3fc;
static IMP sb_a41c;
static IMP sb_a43c;
static IMP sb_a462;
static IMP sb_a4ac;
static IMP sb_a62c;
static IMP sb_a7ac;
static IMP sb_a7cc;
static IMP sb_a7ec;
static IMP sb_a8bc;
static IMP sb_a98c;
static IMP sb_aa60;
static IMP sb_ab30;
static IMP sb_ab56;
static IMP sb_ab76;
static IMP sb_aba6;
static IMP sb_abe8;
static IMP sb_ac2a;
static IMP sb_ac4a;
static IMP sb_ac80;
static IMP sb_ad60;
static IMP sb_ad90;
static IMP sb_adc0;
static IMP sb_adf0;
static IMP sb_ae20;
static IMP sb_ae78;
static IMP sb_af60;
static IMP sb_b048;
static IMP sb_b130;
static IMP sb_b218;
static IMP sb_b340;
static IMP sb_b514;

// private springboard accessors used by the folder tile
@protocol DK6IconSurface <NSObject>
- (UIView *)iconBackgroundView;
- (CGRect)iconImageFrame;
- (CGFloat)iconImageAlpha;
@end

@protocol DK6ApplicationSurface <NSObject>
- (NSString *)path;
- (NSString *)bundleIdentifier;
- (NSString *)displayIdentifier;
@end

static const NSInteger kFolderTileTag = 9902;
static const NSInteger kImageOverlayTag = 9901;

static void dk6_remove_tagged_view(UIView *view, NSInteger tag)
{
    UIView *tagged = [view viewWithTag:tag];
    if (tagged == nil)
        return;
    [tagged setHidden:YES];
    [tagged removeFromSuperview];
}

// the folder tile is drawn at the icon image size for the current idiom
static CGFloat dk6_icon_side(void)
{
    return [[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad ? 72.f : 60.f;
}

static CGRect dk6_folder_icon_rect(UIView *container)
{
    CGRect rect = CGRectZero;
    id<DK6IconSurface> icon = (id<DK6IconSurface>)container;

    if ([container respondsToSelector:@selector(iconBackgroundView)]) {
        UIView *background = [icon iconBackgroundView];
        if (background != nil) {
            CGRect frame = [background frame];
            if (frame.size.width > 20 && [background bounds].size.height > 20)
                rect = frame;
        }
    }
    if (rect.size.width <= 4 && [container respondsToSelector:@selector(iconImageFrame)]) {
        CGRect frame = [icon iconImageFrame];
        if (frame.size.width > 20 && frame.size.height > 20)
            rect = frame;
    }
    if (rect.size.width <= 4) {
        CGFloat side = dk6_icon_side();
        CGFloat x = ([container bounds].size.width - side) * 0.5f;
        if (x < 0)
            x = 0;
        rect = CGRectMake(x, 0, side, side);
    }
    if (rect.origin.x < 0)
        rect.origin.x = 0;
    if (rect.origin.y < 0)
        rect.origin.y = 0;
    return rect;
}

// the shadow colour matches the tile the original drew under folder icons
static UIImage *g_folder_tile;
static CGSize g_folder_tile_size;
static unsigned g_folder_tile_generation;

static UIImage *dk6_folder_tile(CGSize size)
{
    if (size.width <= 4)
        size = CGSizeMake(dk6_icon_side(), dk6_icon_side());

    // icons relayout while scrolling, so keep one tile per size and palette
    unsigned generation = darkos6_settings_generation();
    if (g_folder_tile != nil && CGSizeEqualToSize(g_folder_tile_size, size)
        && g_folder_tile_generation == generation)
        return g_folder_tile;

    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height)
                                                       cornerRadius:size.width * 0.18f];
    [darkos6_color_shadow() setFill];
    [path fill];
    UIImage *tile = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    [g_folder_tile release];
    g_folder_tile = [tile retain];
    g_folder_tile_size = size;
    g_folder_tile_generation = generation;
    return g_folder_tile;
}

// replaces the old image overlay with the rounded folder tile
static void dk6_style_folder_background(id view)
{
    UIView *container = (UIView *)view;
    if (container == nil)
        return;

    UIView *tile = [container viewWithTag:kFolderTileTag];
    dk6_remove_tagged_view(container, kImageOverlayTag);
    for (UIView *sub in [container subviews])
        dk6_remove_tagged_view(sub, kImageOverlayTag);

    if (!darkos6_theme_enabled() || !darkos6_icon_tint_enabled()) {
        [tile setHidden:YES];
        return;
    }

    CGRect rect = dk6_folder_icon_rect(container);
    UIImage *image = dk6_folder_tile(rect.size);
    if (image == nil)
        return;

    if (![tile isKindOfClass:[UIImageView class]]) {
        [tile removeFromSuperview];
        tile = [[UIImageView alloc] initWithFrame:rect];
        [tile setTag:kFolderTileTag];
        [tile setUserInteractionEnabled:NO];
        [tile setBackgroundColor:[UIColor clearColor]];
        [container addSubview:tile];
        [tile release];
    }
    UIImageView *tile_view = (UIImageView *)tile;
    if (!CGRectEqualToRect([tile frame], rect))
        [tile setFrame:rect];
    if ([tile_view image] != image)
        [tile_view setImage:image];

    CGFloat alpha = 0.15f + 0.72f * darkos6_icon_tint_intensity();
    if ([container respondsToSelector:@selector(iconImageAlpha)])
        alpha *= [(id<DK6IconSurface>)container iconImageAlpha];
    [tile setAlpha:alpha];
    [tile setHidden:NO];
    [container bringSubviewToFront:tile];
    [[tile layer] setZPosition:100.f];

    // labels, badges and close boxes have to stay readable above the tile
    BOOL hide = darkos6_hide_labels();
    for (UIView *sub in [container subviews]) {
        if (sub == tile)
            continue;
        NSString *name = dk6_class_name(sub);
        BOOL is_label = [name rangeOfString:@"Label"].location != NSNotFound;
        BOOL is_decor = is_label
            || [name rangeOfString:@"Badge"].location != NSNotFound
            || [name rangeOfString:@"Close"].location != NSNotFound;
        if (!is_decor)
            continue;
        if (is_label && hide) {
            [sub setHidden:YES];
            [sub setAlpha:0];
            continue;
        }
        [[sub layer] setZPosition:1000.f];
        [container bringSubviewToFront:sub];
    }
}

// an icon list re-applies the overlay to every icon it still owns
static void dk6_restyle_icon_tree(UIView *view, unsigned depth)
{
    if (view == nil || depth > 12)
        return;

    if (dk6_is_kind_of(view, "SBIconView")) {
        dk6_theme_icon_view(view);
    } else if (dk6_is_kind_of(view, "SBIconImageView")) {
        dk6_theme_icon_image_view(view);
    } else if (dk6_is_kind_of(view, "SBNotificationCell")) {
        [view setNeedsLayout];
        [view layoutIfNeeded];
    }

    for (UIView *sub in [view subviews])
        dk6_restyle_icon_tree(sub, depth + 1);
}

// the badge and detail label are painted in the secondary text colour
static void dk6_theme_label_tree(UIView *view, UILabel *detail, unsigned depth)
{
    if (view == nil || depth > 8)
        return;

    for (UIView *sub in [view subviews]) {
        if ([sub isKindOfClass:[UILabel class]]) {
            UILabel *label = (UILabel *)sub;
            UIColor *color = (label == detail) ? darkos6_color_text_secondary()
                                               : darkos6_color_text_primary();
            [label setTextColor:color];
        } else if (![sub isKindOfClass:[UIControl class]]) {
            dk6_theme_label_tree(sub, detail, depth + 1);
        }
    }
}

static void dk6_icon_view_set_label_hidden(id self, SEL _cmd, BOOL hidden)
{
    if (darkos6_theme_enabled() && darkos6_hide_labels())
        hidden = YES;
    ((void (*)(id, SEL, BOOL))sb_9e2c)(self, _cmd, hidden);
}

static BOOL dk6_icon_view_is_label_hidden(id self, SEL _cmd)
{
    if (darkos6_theme_enabled() && darkos6_hide_labels())
        return YES;
    return ((BOOL (*)(id, SEL))sb_9e6a)(self, _cmd);
}

static void dk6_icon_view_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_9ea0)(self, _cmd);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
}

static void dk6_icon_view_position_label(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_9ec6)(self, _cmd);
    dk6_hide_icon_labels(self);
}

static void dk6_icon_view_update_label(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_9ee6)(self, _cmd);
    dk6_hide_icon_labels(self);
}

static void dk6_icon_view_set_icon(id self, SEL _cmd, id icon)
{
    id retained = [icon retain];
    ((void (*)(id, SEL, id))sb_9f08)(self, _cmd, retained);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
    [retained release];
}

static void dk6_icon_view_set_icon_image_alpha(id self, SEL _cmd, CGFloat alpha)
{
    ((void (*)(id, SEL, CGFloat))sb_9fe4)(self, _cmd, alpha);
    dk6_theme_icon_view(self);
}

static void dk6_icon_view_set_alpha(id self, SEL _cmd, CGFloat alpha)
{
    ((void (*)(id, SEL, CGFloat))sb_a004)(self, _cmd, alpha);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
}

static void dk6_icon_view_set_hidden(id self, SEL _cmd, BOOL hidden)
{
    ((void (*)(id, SEL, BOOL))sb_a02a)(self, _cmd, hidden);
    if (!hidden) {
        dk6_theme_icon_view(self);
        dk6_hide_icon_labels(self);
    }
}

static void dk6_icon_view_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a056)(self, _cmd);
    if ([self window] == nil)
        return;
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
}

static void dk6_icon_view_position_icon_image_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a09e)(self, _cmd);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
}

static void dk6_icon_view_set_displayed_icon_image(id self, SEL _cmd, id image)
{
    id retained = [image retain];
    ((void (*)(id, SEL, id))sb_a0c4)(self, _cmd, retained);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
    [retained release];
}

static void dk6_icon_view_icon_image_did_update(id self, SEL _cmd, id image)
{
    id retained = [image retain];
    ((void (*)(id, SEL, id))sb_a1a0)(self, _cmd, retained);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
    [retained release];
}

static void dk6_icon_view_update_icon_overlay_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a27c)(self, _cmd);
    dk6_theme_icon_view(self);
}

static void dk6_icon_view_place_icon_overlay_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a29c)(self, _cmd);
    dk6_theme_icon_view(self);
}

static void dk6_icon_view_prepare_for_recycling(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a2bc)(self, _cmd);
    dk6_theme_icon_view(self);
    dk6_hide_icon_labels(self);
}

static void dk6_folder_icon_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a2e2)(self, _cmd);
    dk6_style_folder_background(self);
    dk6_hide_icon_labels(self);
}

static void dk6_folder_icon_position_label(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a308)(self, _cmd);
    dk6_hide_icon_labels(self);
}

static void dk6_folder_icon_update_label(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a328)(self, _cmd);
    dk6_hide_icon_labels(self);
}

static void dk6_folder_icon_position_icon_image_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a348)(self, _cmd);
    dk6_style_folder_background(self);
    dk6_hide_icon_labels(self);
}

static void dk6_folder_icon_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a36e)(self, _cmd);
    if ([self window] == nil)
        return;
    dk6_style_folder_background(self);
    dk6_hide_icon_labels(self);
}

static void dk6_newsstand_icon_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a3b6)(self, _cmd);
    dk6_style_folder_background(self);
    dk6_hide_icon_labels(self);
}

static void dk6_newsstand_icon_position_label(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a3dc)(self, _cmd);
    dk6_hide_icon_labels(self);
}

static void dk6_newsstand_icon_update_label(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a3fc)(self, _cmd);
    dk6_hide_icon_labels(self);
}

static void dk6_newsstand_icon_place_icon_overlay_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a41c)(self, _cmd);
    dk6_style_folder_background(self);
}

static void dk6_newsstand_icon_position_icon_image_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a43c)(self, _cmd);
    dk6_style_folder_background(self);
    dk6_hide_icon_labels(self);
}

static void dk6_newsstand_icon_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a462)(self, _cmd);
    if ([self window] == nil)
        return;
    dk6_style_folder_background(self);
    dk6_hide_icon_labels(self);
}

static void dk6_folder_background_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a4ac)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    UIColor *color = [(UIView *)self backgroundColor];
    if (color == nil || [color isEqual:[UIColor clearColor]])
        return;
    [(UIView *)self setBackgroundColor:darkos6_color_panel()];
}

static void dk6_newsstand_background_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a62c)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    UIColor *color = [(UIView *)self backgroundColor];
    if (color == nil || [color isEqual:[UIColor clearColor]])
        return;
    [(UIView *)self setBackgroundColor:darkos6_color_panel()];
}

static void dk6_icon_image_view_update_image(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_a7ac)(self, _cmd);
    dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_update_image_animated(id self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))sb_a7cc)(self, _cmd, animated);
    dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_icon_image_did_update(id self, SEL _cmd, id image)
{
    id retained = [image retain];
    ((void (*)(id, SEL, id))sb_a7ec)(self, _cmd, retained);
    dk6_theme_icon_image_view(self);
    [retained release];
}

static void dk6_icon_image_view_set_icon(id self, SEL _cmd, id icon)
{
    id retained = [icon retain];
    ((void (*)(id, SEL, id))sb_a8bc)(self, _cmd, retained);
    dk6_theme_icon_image_view(self);
    [retained release];
}

static void dk6_icon_image_view_set_icon_animated(id self, SEL _cmd, id icon, BOOL animated)
{
    id retained = [icon retain];
    ((void (*)(id, SEL, id, BOOL))sb_a98c)(self, _cmd, retained, animated);
    dk6_theme_icon_image_view(self);
    [retained release];
}

static void dk6_icon_image_view_set_image(id self, SEL _cmd, id image)
{
    id retained = [image retain];
    ((void (*)(id, SEL, id))sb_aa60)(self, _cmd, retained);
    dk6_theme_icon_image_view(self);
    [retained release];
}

static void dk6_icon_image_view_set_hidden(id self, SEL _cmd, BOOL hidden)
{
    ((void (*)(id, SEL, BOOL))sb_ab30)(self, _cmd, hidden);
    if (!hidden)
        dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_set_alpha(id self, SEL _cmd, CGFloat alpha)
{
    ((void (*)(id, SEL, CGFloat))sb_ab56)(self, _cmd, alpha);
    dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_set_frame(id self, SEL _cmd, CGRect frame)
{
    ((void (*)(id, SEL, CGRect))sb_ab76)(self, _cmd, frame);
    dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_did_move_to_superview(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_aba6)(self, _cmd);
    if ([self superview] != nil)
        dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_abe8)(self, _cmd);
    if ([self window] != nil)
        dk6_theme_icon_image_view(self);
}

static void dk6_icon_image_view_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_ac2a)(self, _cmd);
    dk6_theme_icon_image_view(self);
}

static void dk6_icon_list_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_ac4a)(self, _cmd);
    if (!darkos6_theme_enabled() || !darkos6_icon_tint_enabled())
        return;
    dk6_restyle_icon_tree(self, 0);
}

static void dk6_icon_controller_finished_unscattering(id self, SEL _cmd, id list)
{
    id retained = [list retain];
    ((void (*)(id, SEL, id))sb_ac80)(self, _cmd, retained);
    if (darkos6_theme_enabled() && darkos6_icon_tint_enabled())
        dk6_restyle_icon_tree(retained, 0);
    [retained release];
}

static void dk6_icon_controller_finished_unscattering_with_scroll(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_ad60)(self, _cmd);
    if (darkos6_theme_enabled() && darkos6_icon_tint_enabled())
        darkos6_refresh_windows();
}

static void dk6_icon_controller_reset_visible_list_state(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_ad90)(self, _cmd);
    if (darkos6_theme_enabled() && darkos6_icon_tint_enabled())
        darkos6_refresh_windows();
}

static void dk6_icon_controller_update_list_visibility(id self, SEL _cmd, id animated)
{
    // the argument type is private, forwarding it as an object keeps the register value
    ((void (*)(id, SEL, id))sb_adc0)(self, _cmd, animated);
    if (darkos6_theme_enabled() && darkos6_icon_tint_enabled())
        darkos6_refresh_windows();
}

static void dk6_ui_controller_finished_unscattering(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_adf0)(self, _cmd);
    if (darkos6_theme_enabled() && darkos6_icon_tint_enabled())
        darkos6_refresh_windows();
}

static void dk6_ui_controller_dismiss_switcher_animated(id self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))sb_ae20)(self, _cmd, animated);
    if (!darkos6_theme_enabled() || !darkos6_icon_tint_enabled())
        return;
    // the switcher animation must finish before the windows are restyled
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{
        darkos6_refresh_windows();
    });
}

static void dk6_folder_icon_image_view_update_image(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_ae78)(self, _cmd);
    dk6_remove_tagged_view(self, kImageOverlayTag);
}

static void dk6_folder_icon_image_view_did_move_to_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_af60)(self, _cmd);
    dk6_remove_tagged_view(self, kImageOverlayTag);
}

static void dk6_folder_icon_image_view_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_b048)(self, _cmd);
    dk6_remove_tagged_view(self, kImageOverlayTag);
}

static void dk6_close_box_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_b130)(self, _cmd);
    [[self layer] setZPosition:1000.f];
}

static void dk6_notification_center_view_did_load(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_b218)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    UIView *view = [(UIViewController *)self view];
    if (view != nil)
        [view setBackgroundColor:darkos6_color_panel()];
}

static void dk6_notification_cell_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))sb_b340)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    UITableViewCell *cell = (UITableViewCell *)self;
    [cell setBackgroundColor:darkos6_color_panel_alt()];
    UIView *content = [cell contentView];
    [content setBackgroundColor:darkos6_color_panel_alt()];
    UILabel *detail = [cell detailTextLabel];
    dk6_theme_label_tree(self, detail, 0);
    dk6_theme_label_tree(content, detail, 0);
}

static UIImage *dk6_application_default_image(id self, SEL _cmd, BOOL *cached, CGFloat scale,
                                              int original_orientation, int current_orientation,
                                              BOOL can_use_iosurface)
{
    BOOL result = NO;
    UIImage *image = ((UIImage *(*)(id, SEL, BOOL *, CGFloat, int, int, BOOL))sb_b514)(
        self, _cmd, &result, scale, original_orientation, current_orientation, can_use_iosurface);
    if (cached != NULL)
        *cached = result;
    if (result || !darkos6_theme_enabled() || ![image isKindOfClass:[UIImage class]])
        return image;

    id<DK6ApplicationSurface> application = (id<DK6ApplicationSurface>)self;
    NSString *path = nil;
    if ([self respondsToSelector:@selector(path)])
        path = [application path];
    NSString *name = [[path lastPathComponent] stringByDeletingPathExtension];

    NSString *identifier = nil;
    if ([self respondsToSelector:@selector(bundleIdentifier)])
        identifier = [application bundleIdentifier];
    else if ([self respondsToSelector:@selector(displayIdentifier)])
        identifier = [application displayIdentifier];

    if (darkos6_is_terminal_name(name) || darkos6_is_terminal_name(identifier))
        return image;
    if (!darkos6_app_enabled(identifier))
        return image;
    return dk6_darkened_image(image, darkos6_intensity());
}

static const dk6_hook_t dk6_springboard_table[] = {
    { "SBIconView", "setLabelHidden:", (IMP)dk6_icon_view_set_label_hidden, &sb_9e2c },
    { "SBIconView", "isLabelHidden", (IMP)dk6_icon_view_is_label_hidden, &sb_9e6a },
    { "SBIconView", "layoutSubviews", (IMP)dk6_icon_view_layout_subviews, &sb_9ea0 },
    { "SBIconView", "positionLabel", (IMP)dk6_icon_view_position_label, &sb_9ec6 },
    { "SBIconView", "updateLabel", (IMP)dk6_icon_view_update_label, &sb_9ee6 },
    { "SBIconView", "setIcon:", (IMP)dk6_icon_view_set_icon, &sb_9f08 },
    { "SBIconView", "setIconImageAlpha:", (IMP)dk6_icon_view_set_icon_image_alpha, &sb_9fe4 },
    { "SBIconView", "setAlpha:", (IMP)dk6_icon_view_set_alpha, &sb_a004 },
    { "SBIconView", "setHidden:", (IMP)dk6_icon_view_set_hidden, &sb_a02a },
    { "SBIconView", "didMoveToWindow", (IMP)dk6_icon_view_did_move_to_window, &sb_a056 },
    { "SBIconView", "positionIconImageView", (IMP)dk6_icon_view_position_icon_image_view, &sb_a09e },
    { "SBIconView", "setDisplayedIconImage:", (IMP)dk6_icon_view_set_displayed_icon_image, &sb_a0c4 },
    { "SBIconView", "iconImageDidUpdate:", (IMP)dk6_icon_view_icon_image_did_update, &sb_a1a0 },
    { "SBIconView", "updateIconOverlayView", (IMP)dk6_icon_view_update_icon_overlay_view, &sb_a27c },
    { "SBIconView", "placeIconOverlayView", (IMP)dk6_icon_view_place_icon_overlay_view, &sb_a29c },
    { "SBIconView", "prepareForRecycling", (IMP)dk6_icon_view_prepare_for_recycling, &sb_a2bc },
    { "SBFolderIconView", "layoutSubviews", (IMP)dk6_folder_icon_layout_subviews, &sb_a2e2 },
    { "SBFolderIconView", "positionLabel", (IMP)dk6_folder_icon_position_label, &sb_a308 },
    { "SBFolderIconView", "updateLabel", (IMP)dk6_folder_icon_update_label, &sb_a328 },
    { "SBFolderIconView", "positionIconImageView", (IMP)dk6_folder_icon_position_icon_image_view, &sb_a348 },
    { "SBFolderIconView", "didMoveToWindow", (IMP)dk6_folder_icon_did_move_to_window, &sb_a36e },
    { "SBNewsstandIconView", "layoutSubviews", (IMP)dk6_newsstand_icon_layout_subviews, &sb_a3b6 },
    { "SBNewsstandIconView", "positionLabel", (IMP)dk6_newsstand_icon_position_label, &sb_a3dc },
    { "SBNewsstandIconView", "updateLabel", (IMP)dk6_newsstand_icon_update_label, &sb_a3fc },
    { "SBNewsstandIconView", "placeIconOverlayView", (IMP)dk6_newsstand_icon_place_icon_overlay_view, &sb_a41c },
    { "SBNewsstandIconView", "positionIconImageView", (IMP)dk6_newsstand_icon_position_icon_image_view, &sb_a43c },
    { "SBNewsstandIconView", "didMoveToWindow", (IMP)dk6_newsstand_icon_did_move_to_window, &sb_a462 },
    { "SBFolderBackgroundView", "didMoveToWindow", (IMP)dk6_folder_background_did_move_to_window, &sb_a4ac },
    { "SBNewsstandFolderBackgroundView", "didMoveToWindow", (IMP)dk6_newsstand_background_did_move_to_window, &sb_a62c },
    { "SBIconImageView", "updateImage", (IMP)dk6_icon_image_view_update_image, &sb_a7ac },
    { "SBIconImageView", "updateImageAnimated:", (IMP)dk6_icon_image_view_update_image_animated, &sb_a7cc },
    { "SBIconImageView", "iconImageDidUpdate:", (IMP)dk6_icon_image_view_icon_image_did_update, &sb_a7ec },
    { "SBIconImageView", "setIcon:", (IMP)dk6_icon_image_view_set_icon, &sb_a8bc },
    { "SBIconImageView", "setIcon:animated:", (IMP)dk6_icon_image_view_set_icon_animated, &sb_a98c },
    { "SBIconImageView", "setImage:", (IMP)dk6_icon_image_view_set_image, &sb_aa60 },
    { "SBIconImageView", "setHidden:", (IMP)dk6_icon_image_view_set_hidden, &sb_ab30 },
    { "SBIconImageView", "setAlpha:", (IMP)dk6_icon_image_view_set_alpha, &sb_ab56 },
    { "SBIconImageView", "setFrame:", (IMP)dk6_icon_image_view_set_frame, &sb_ab76 },
    { "SBIconImageView", "didMoveToSuperview", (IMP)dk6_icon_image_view_did_move_to_superview, &sb_aba6 },
    { "SBIconImageView", "didMoveToWindow", (IMP)dk6_icon_image_view_did_move_to_window, &sb_abe8 },
    { "SBIconImageView", "layoutSubviews", (IMP)dk6_icon_image_view_layout_subviews, &sb_ac2a },
    { "SBIconListView", "layoutSubviews", (IMP)dk6_icon_list_layout_subviews, &sb_ac4a },
    { "SBIconController", "finishedUnscatteringIconList:", (IMP)dk6_icon_controller_finished_unscattering, &sb_ac80 },
    { "SBIconController", "_finishedUnscatteringWithIconScroll:", (IMP)dk6_icon_controller_finished_unscattering_with_scroll, &sb_ad60 },
    { "SBIconController", "resetCurrentVisibleIconListImageVisibilityAndJitterState", (IMP)dk6_icon_controller_reset_visible_list_state, &sb_ad90 },
    { "SBIconController", "updateCurrentIconListIndexAndVisibility:", (IMP)dk6_icon_controller_update_list_visibility, &sb_adc0 },
    { "SBUIController", "finishedUnscattering", (IMP)dk6_ui_controller_finished_unscattering, &sb_adf0 },
    { "SBUIController", "dismissSwitcherAnimated:", (IMP)dk6_ui_controller_dismiss_switcher_animated, &sb_ae20 },
    { "SBFolderIconImageView", "updateImage", (IMP)dk6_folder_icon_image_view_update_image, &sb_ae78 },
    { "SBFolderIconImageView", "didMoveToWindow", (IMP)dk6_folder_icon_image_view_did_move_to_window, &sb_af60 },
    { "SBFolderIconImageView", "layoutSubviews", (IMP)dk6_folder_icon_image_view_layout_subviews, &sb_b048 },
    { "SBCloseBoxView", "layoutSubviews", (IMP)dk6_close_box_layout_subviews, &sb_b130 },
    { "SBNotificationCenterViewController", "viewDidLoad", (IMP)dk6_notification_center_view_did_load, &sb_b218 },
    { "SBNotificationCell", "layoutSubviews", (IMP)dk6_notification_cell_layout_subviews, &sb_b340 },
    { "SBApplication", "defaultImage:preferredScale:originalOrientation:currentOrientation:canUseIOSurface:", (IMP)dk6_application_default_image, &sb_b514 },
};

const dk6_hook_t *dk6_springboard_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(dk6_springboard_table) / sizeof(dk6_springboard_table[0]);
    return dk6_springboard_table;
}
