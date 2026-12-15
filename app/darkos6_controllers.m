// image view and controller hooks, the last cluster the original registered
// each hook keeps the original behaviour and only repaints the themed surface

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"
#import "darkos6_rules.h"

// springboard icon surfaces carry the tint overlay; artwork drawn by media apps
// keeps its pixels
static void dk6_refresh_icon_surface(id view)
{
    if (!darkos6_theme_enabled() || !darkos6_icon_tint_enabled())
        return;
    if (dk6_view_is_music_artwork(view))
        return;
    dk6_theme_icon_view(view);
}

#pragma mark - image view

static IMP br_image_view_init_with_coder;
static IMP br_image_view_init_with_image;
static IMP br_image_view_init_with_images;
static IMP br_image_view_set_image;
static IMP br_image_view_did_move_to_superview;
static IMP br_image_view_did_move_to_window;
static IMP br_image_view_layout_subviews;

static id dk6_image_view_init_with_coder(UIImageView *self, SEL _cmd, NSCoder *coder)
{
    id view = ((id (*)(id, SEL, NSCoder *))br_image_view_init_with_coder)(self, _cmd, coder);
    if (view != nil)
        dk6_refresh_icon_surface(view);
    return view;
}

static id dk6_image_view_init_with_image(UIImageView *self, SEL _cmd, UIImage *image)
{
    id view = ((id (*)(id, SEL, UIImage *))br_image_view_init_with_image)(self, _cmd, image);
    if (view != nil)
        dk6_refresh_icon_surface(view);
    return view;
}

static id dk6_image_view_init_with_images(UIImageView *self, SEL _cmd, UIImage *image,
                                          UIImage *highlighted_image)
{
    id view = ((id (*)(id, SEL, UIImage *, UIImage *))br_image_view_init_with_images)(
        self, _cmd, image, highlighted_image);
    if (view != nil)
        dk6_refresh_icon_surface(view);
    return view;
}

static void dk6_image_view_set_image(UIImageView *self, SEL _cmd, UIImage *image)
{
    ((void (*)(id, SEL, UIImage *))br_image_view_set_image)(self, _cmd, image);
    dk6_refresh_icon_surface(self);
}

static void dk6_image_view_did_move_to_superview(UIImageView *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_image_view_did_move_to_superview)(self, _cmd);
    dk6_refresh_icon_surface(self);
}

static void dk6_image_view_did_move_to_window(UIImageView *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_image_view_did_move_to_window)(self, _cmd);
    dk6_refresh_icon_surface(self);
}

static void dk6_image_view_layout_subviews(UIImageView *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_image_view_layout_subviews)(self, _cmd);
    dk6_refresh_icon_surface(self);
}

#pragma mark - view controller

static IMP br_view_controller_view_did_load;
static IMP br_view_controller_view_will_appear;
static IMP br_view_controller_view_did_appear;

static void dk6_apply_controller_palette(UIViewController *controller)
{
    if (!darkos6_theme_enabled())
        return;
    UIView *view = [controller view];
    if (view == nil)
        return;
    [view setBackgroundColor:darkos6_color_panel()];
    [view setNeedsDisplay];
}

static void dk6_view_controller_view_did_load(UIViewController *self, SEL _cmd)
{
    ((void (*)(id, SEL))br_view_controller_view_did_load)(self, _cmd);
    dk6_apply_controller_palette(self);
}

static void dk6_view_controller_view_will_appear(UIViewController *self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))br_view_controller_view_will_appear)(self, _cmd, animated);
    dk6_apply_controller_palette(self);
}

static void dk6_view_controller_view_did_appear(UIViewController *self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))br_view_controller_view_did_appear)(self, _cmd, animated);
    dk6_apply_controller_palette(self);
}

static const dk6_hook_t g_controllers_hooks[] = {
    { "UIImageView", "initWithCoder:", (IMP)dk6_image_view_init_with_coder,
      &br_image_view_init_with_coder },
    { "UIImageView", "initWithImage:", (IMP)dk6_image_view_init_with_image,
      &br_image_view_init_with_image },
    { "UIImageView", "initWithImage:highlightedImage:", (IMP)dk6_image_view_init_with_images,
      &br_image_view_init_with_images },
    { "UIImageView", "setImage:", (IMP)dk6_image_view_set_image, &br_image_view_set_image },
    { "UIImageView", "didMoveToSuperview", (IMP)dk6_image_view_did_move_to_superview,
      &br_image_view_did_move_to_superview },
    { "UIImageView", "didMoveToWindow", (IMP)dk6_image_view_did_move_to_window,
      &br_image_view_did_move_to_window },
    { "UIImageView", "layoutSubviews", (IMP)dk6_image_view_layout_subviews,
      &br_image_view_layout_subviews },
    { "UIViewController", "viewDidLoad", (IMP)dk6_view_controller_view_did_load,
      &br_view_controller_view_did_load },
    { "UIViewController", "viewWillAppear:", (IMP)dk6_view_controller_view_will_appear,
      &br_view_controller_view_will_appear },
    { "UIViewController", "viewDidAppear:", (IMP)dk6_view_controller_view_did_appear,
      &br_view_controller_view_did_appear },
};

const dk6_hook_t *dk6_controllers_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(g_controllers_hooks) / sizeof(g_controllers_hooks[0]);
    return g_controllers_hooks;
}
