// photo library hooks, one entry per row of the photos cluster
// the library loads after the caller dlopen'ed PhotoLibrary, every hook still
// checks the theme gate so it stays inert when the setting is off

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_rules.h"
#import <QuartzCore/QuartzCore.h>

// the album controllers keep these only at runtime, no public header declares them
@protocol DK6PhotosController <NSObject>
- (UIView *)view;
- (UINavigationController *)navigationController;
- (UIView *)albumView;
@end

static IMP ph_200b8;
static IMP ph_200e0;
static IMP ph_2011c;
static IMP ph_20144;
static IMP ph_2016c;
static IMP ph_20194;
static IMP ph_203cc;
static IMP ph_20560;
static IMP ph_2076c;
static IMP ph_209a4;
static IMP ph_20b38;
static IMP ph_20d14;
static IMP ph_20f20;
static IMP ph_21364;
static IMP ph_214f8;
static IMP ph_21bb8;
static IMP ph_220e8;
static IMP ph_224ec;
static IMP ph_22be0;
static IMP ph_22fc0;
static IMP ph_22fdc;
static IMP ph_231f8;
static IMP ph_23414;
static IMP ph_23eb4;
static IMP ph_245b0;
static IMP ph_248c8;
static IMP ph_24d80;
static IMP ph_24f14;
static IMP ph_25360;
static IMP ph_2622e;
static IMP ph_26258;
static IMP ph_268c8;
static IMP ph_26cb0;
static IMP ph_26ef0;
static IMP ph_270e0;
static IMP ph_271dc;
static IMP ph_2749c;
static IMP ph_276dc;
static IMP ph_278d4;
static IMP ph_27af8;
static IMP ph_27ce8;
static IMP ph_27e2c;
static IMP ph_280b8;
static IMP ph_2824c;
static IMP ph_2849c;
static IMP ph_2867c;
static IMP ph_28e50;
static IMP ph_28e7c;
static IMP ph_28fa8;
static IMP ph_28fc8;
static IMP ph_28fe8;
static IMP ph_29008;
static IMP ph_29028;
static IMP ph_2911c;
static IMP ph_29210;
static IMP ph_29300;
static IMP ph_293d0;
static IMP ph_293fc;

// the table canvas is drawn by the layer, the view background has to agree with it
static void ph_set_background(UIView *view, UIColor *color)
{
    if (view == nil || color == nil || !dk6_is_kind_of(view, "UIView"))
        return;
    [view setBackgroundColor:color];
    CALayer *layer = [view layer];
    if (layer != nil)
        [layer setBackgroundColor:[color CGColor]];
}

static void ph_style_view(UIView *view)
{
    if (view == nil)
        return;
    ph_set_background(view, darkos6_color_panel());
    [view setOpaque:NO];
}

static void ph_style_table(UITableView *table)
{
    if (table == nil || !dk6_is_kind_of(table, "UITableView"))
        return;
    ph_set_background(table, darkos6_color_panel());
    [table setOpaque:NO];
    [table setBackgroundView:nil];
    [table setSeparatorColor:darkos6_color_panel_alt()];
}

// the stock blue highlight is too bright next to the panel
static void ph_repaint_selection(UITableViewCell *cell)
{
    if (cell == nil || !dk6_is_kind_of(cell, "UITableViewCell"))
        return;
    if ([cell selectionStyle] == UITableViewCellSelectionStyleBlue)
        [cell setSelectionStyle:UITableViewCellSelectionStyleGray];
    if ([cell selectionStyle] == UITableViewCellSelectionStyleNone)
        return;

    UIView *selected = [cell selectedBackgroundView];
    // photo cells carry their own selection artwork, recolouring it would hide the image
    if ([selected isKindOfClass:[UIImageView class]])
        return;
    if (selected == nil) {
        selected = [[UIView alloc] initWithFrame:[cell bounds]];
        [selected setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
        ph_set_background(selected, darkos6_color_panel_alt());
        [cell setSelectedBackgroundView:selected];
        [selected release];
        return;
    }
    ph_set_background(selected, darkos6_color_panel_alt());
}

// grid cells keep their thumbnails, only the cell chrome around them changes
static void ph_style_cell(UITableViewCell *cell)
{
    if (cell == nil || !dk6_is_kind_of(cell, "UITableViewCell"))
        return;
    ph_set_background(cell, darkos6_color_panel());
    [cell setOpaque:NO];
    UIView *content = [cell contentView];
    if (content != nil) {
        ph_set_background(content, darkos6_color_panel());
        [content setOpaque:NO];
    }
    UIView *background = [cell backgroundView];
    if (background != nil)
        [background setHidden:YES];
    ph_repaint_selection(cell);
}

// tables embedded in an album view are reached only through the view tree
static void ph_style_tables_in(UIView *view)
{
    if (view == nil)
        return;
    NSArray *subviews = [[view subviews] copy];
    for (UIView *subview in subviews) {
        if (dk6_is_kind_of(subview, "UITableView"))
            ph_style_table((UITableView *)subview);
    }
    [subviews release];
}

static void ph_style_controller(id controller)
{
    if (controller == nil)
        return;
    id<DK6PhotosController> screen = (id<DK6PhotosController>)controller;
    if (![screen respondsToSelector:@selector(view)])
        return;
    UIView *view = [screen view];
    ph_style_view(view);
    UIView *superview = [view superview];
    if (superview != nil)
        ph_style_view(superview);
    if ([screen respondsToSelector:@selector(navigationController)]) {
        UINavigationController *navigation = [screen navigationController];
        if (navigation != nil)
            ph_style_view([navigation view]);
    }
}

static void ph_style_album_view(id controller)
{
    if (controller == nil)
        return;
    id<DK6PhotosController> screen = (id<DK6PhotosController>)controller;
    if (![screen respondsToSelector:@selector(albumView)])
        return;
    UIView *album = [screen albumView];
    if (album == nil)
        return;
    ph_style_view(album);
    ph_style_tables_in(album);
}

// the camera feed is drawn inside views whose class name ends in Preview
static BOOL ph_is_preview_view(id view)
{
    NSString *name = dk6_class_name(view);
    return [name rangeOfString:@"Preview"].location != NSNotFound
        || [name rangeOfString:@"VideoPreview"].location != NSNotFound;
}

// repaint the switch chrome only, the live preview must keep its pixels untouched
static void ph_style_camera_chrome(UIView *view)
{
    if (view == nil || ph_is_preview_view(view))
        return;
    NSArray *subviews = [[view subviews] copy];
    for (UIView *subview in subviews) {
        if (ph_is_preview_view(subview))
            continue;
        if (dk6_view_is_control(subview) || [subview isKindOfClass:[UIImageView class]])
            ph_set_background(subview, darkos6_color_panel());
        ph_style_camera_chrome(subview);
    }
    [subviews release];
}

// the image row cell draws its artwork into the layer contents
static void ph_clear_contents(UIView *view)
{
    if (view == nil)
        return;
    CALayer *layer = [view layer];
    if (layer != nil)
        [layer setContents:nil];
}

// thumbnail cells are transparent, the photo itself is the only visible content
static void ph_make_transparent(UIView *view)
{
    if (view == nil || !dk6_is_kind_of(view, "UIView"))
        return;
    [view setBackgroundColor:[UIColor clearColor]];
    [view setOpaque:NO];
    CALayer *layer = [view layer];
    if (layer != nil)
        [layer setBackgroundColor:[[UIColor clearColor] CGColor]];
}

static void dk6_photos_library_update_selection(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_200b8)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_library_set_selection_style(id self, SEL _cmd, UITableViewCellSelectionStyle style)
{
    if (darkos6_theme_enabled() && style == UITableViewCellSelectionStyleBlue)
        style = UITableViewCellSelectionStyleGray;
    ((void (*)(id, SEL, UITableViewCellSelectionStyle))ph_200e0)(self, _cmd, style);
    if (darkos6_theme_enabled() && style != UITableViewCellSelectionStyleNone)
        ph_repaint_selection((UITableViewCell *)self);
}

static void dk6_photos_library_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_2011c)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_library_set_selected(id self, SEL _cmd, BOOL selected, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))ph_20144)(self, _cmd, selected, animated);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_library_set_highlighted(id self, SEL _cmd, BOOL highlighted, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))ph_2016c)(self, _cmd, highlighted, animated);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static id dk6_photos_table_init(id self, SEL _cmd, CGRect frame, UITableViewStyle style)
{
    id table = ((id (*)(id, SEL, CGRect, UITableViewStyle))ph_20194)(self, _cmd, frame, style);
    if (table != nil && darkos6_theme_enabled())
        ph_style_table((UITableView *)table);
    return table;
}

static void dk6_photos_table_set_background(id self, SEL _cmd, UIColor *color)
{
    if (!darkos6_theme_enabled()) {
        ((void (*)(id, SEL, UIColor *))ph_203cc)(self, _cmd, color);
        return;
    }
    ((void (*)(id, SEL, UIColor *))ph_203cc)(self, _cmd, darkos6_color_panel());
    ph_set_background((UIView *)self, darkos6_color_panel());
}

static void dk6_photos_table_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_20560)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    if ([(UIView *)self window] != nil)
        ph_style_table((UITableView *)self);
}

static id dk6_photos_highlight_init(id self, SEL _cmd, CGRect frame, UITableViewStyle style)
{
    id table = ((id (*)(id, SEL, CGRect, UITableViewStyle))ph_2076c)(self, _cmd, frame, style);
    if (table != nil && darkos6_theme_enabled())
        ph_style_table((UITableView *)table);
    return table;
}

static void dk6_photos_highlight_set_background(id self, SEL _cmd, UIColor *color)
{
    if (!darkos6_theme_enabled()) {
        ((void (*)(id, SEL, UIColor *))ph_209a4)(self, _cmd, color);
        return;
    }
    ((void (*)(id, SEL, UIColor *))ph_209a4)(self, _cmd, darkos6_color_panel());
    ph_set_background((UIView *)self, darkos6_color_panel());
}

static void dk6_photos_highlight_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_20b38)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_table((UITableView *)self);
}

static void dk6_photos_highlight_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_20d14)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    if ([(UIView *)self window] != nil)
        ph_style_table((UITableView *)self);
}

static id dk6_photos_album_init(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))ph_20f20)(self, _cmd, frame);
    if (view != nil && darkos6_theme_enabled()) {
        ph_style_view((UIView *)view);
        ph_style_tables_in((UIView *)view);
    }
    return view;
}

static void dk6_photos_album_set_background(id self, SEL _cmd, UIColor *color)
{
    if (!darkos6_theme_enabled()) {
        ((void (*)(id, SEL, UIColor *))ph_21364)(self, _cmd, color);
        return;
    }
    ((void (*)(id, SEL, UIColor *))ph_21364)(self, _cmd, darkos6_color_panel());
    ph_set_background((UIView *)self, darkos6_color_panel());
}

static void dk6_photos_album_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_214f8)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    ph_style_view((UIView *)self);
    ph_style_tables_in((UIView *)self);
}

static void dk6_photos_album_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_21bb8)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    if ([(UIView *)self window] == nil)
        return;
    ph_style_view((UIView *)self);
    ph_style_tables_in((UIView *)self);
}

static id dk6_photos_album_cell_for_row(id self, SEL _cmd, UITableView *table, NSIndexPath *index_path)
{
    id cell = ((id (*)(id, SEL, UITableView *, NSIndexPath *))ph_220e8)(self, _cmd, table, index_path);
    if (cell != nil && darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)cell);
    return cell;
}

static void dk6_photos_album_update_cell(id self, SEL _cmd, id cell, id start_index)
{
    UITableViewCell *row = (UITableViewCell *)cell;
    if (row != nil && darkos6_theme_enabled())
        ph_style_cell(row);
    ((void (*)(id, SEL, id, id))ph_224ec)(self, _cmd, cell, start_index);
    if (row != nil && darkos6_theme_enabled())
        ph_style_cell(row);
}

static void dk6_photos_album_scrolled(id self, SEL _cmd, UIScrollView *scroll)
{
    ((void (*)(id, SEL, UIScrollView *))ph_22be0)(self, _cmd, scroll);
    if (darkos6_theme_enabled() && scroll != nil)
        ph_set_background((UIView *)scroll, darkos6_color_panel());
}

static void dk6_photos_album_memory_warning(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_22fc0)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_controller(self);
}

static void dk6_photos_album_load_view(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_22fdc)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_controller(self);
}

static void dk6_photos_album_view_did_load(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_231f8)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_controller(self);
}

static void dk6_photos_album_view_will_appear(id self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))ph_23414)(self, _cmd, animated);
    if (!darkos6_theme_enabled())
        return;
    ph_style_controller(self);
    ph_style_album_view(self);
}

static void dk6_photos_album_view_did_appear(id self, SEL _cmd, BOOL animated)
{
    ((void (*)(id, SEL, BOOL))ph_23eb4)(self, _cmd, animated);
    if (darkos6_theme_enabled())
        ph_style_controller(self);
}

static void dk6_photos_album_cell_update_photos(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_245b0)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static id dk6_photos_album_cell_init(id self, SEL _cmd, UITableViewCellStyle style, NSString *reuse_identifier)
{
    id cell = ((id (*)(id, SEL, UITableViewCellStyle, NSString *))ph_248c8)(self, _cmd, style, reuse_identifier);
    if (cell != nil && darkos6_theme_enabled()) {
        ph_style_cell((UITableViewCell *)cell);
        ph_clear_contents(cell);
        ph_clear_contents([(UITableViewCell *)cell contentView]);
    }
    return cell;
}

static void dk6_photos_album_cell_set_background(id self, SEL _cmd, UIColor *color)
{
    if (!darkos6_theme_enabled()) {
        ((void (*)(id, SEL, UIColor *))ph_24d80)(self, _cmd, color);
        return;
    }
    ((void (*)(id, SEL, UIColor *))ph_24d80)(self, _cmd, darkos6_color_panel());
    ph_set_background((UIView *)self, darkos6_color_panel());
}

static void dk6_photos_album_cell_reuse(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_24f14)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    ph_style_cell((UITableViewCell *)self);
    ph_clear_contents(self);
    ph_clear_contents([(UITableViewCell *)self contentView]);
}

static void dk6_photos_album_cell_set_image(id self, SEL _cmd, CGImageRef image)
{
    // the thumbnail is content, pass it through instead of rebuilding the pixels
    ((void (*)(id, SEL, CGImageRef))ph_25360)(self, _cmd, image);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_album_cell_uses_view_cells(id self, SEL _cmd, BOOL uses_view_cells)
{
    ((void (*)(id, SEL, BOOL))ph_2622e)(self, _cmd, uses_view_cells);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_album_cell_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_26258)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_album_cell_move_superview(id self, SEL _cmd, UIView *superview)
{
    ((void (*)(id, SEL, UIView *))ph_268c8)(self, _cmd, superview);
    if (!darkos6_theme_enabled() || superview == nil)
        return;
    ph_style_cell((UITableViewCell *)self);
}

static id dk6_photos_photo_cell_init(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))ph_26cb0)(self, _cmd, frame);
    if (view != nil && darkos6_theme_enabled())
        ph_make_transparent((UIView *)view);
    return view;
}

static void dk6_photos_photo_cell_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_26ef0)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_make_transparent((UIView *)self);
}

static id dk6_photos_footer_init(id self, SEL _cmd, CGRect frame, UITableViewStyle style)
{
    id footer = ((id (*)(id, SEL, CGRect, UITableViewStyle))ph_270e0)(self, _cmd, frame, style);
    if (footer != nil && darkos6_theme_enabled())
        ph_set_background((UIView *)footer, darkos6_color_panel());
    return footer;
}

static void dk6_photos_footer_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_271dc)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    ph_set_background((UIView *)self, darkos6_color_panel());
    NSArray *subviews = [[(UIView *)self subviews] copy];
    for (UIView *subview in subviews) {
        if (![subview isKindOfClass:[UILabel class]])
            continue;
        [subview setBackgroundColor:[UIColor clearColor]];
        [(UILabel *)subview setTextColor:darkos6_color_text_secondary()];
    }
    [subviews release];
}

static id dk6_photos_stack_init(id self, SEL _cmd, CGRect frame)
{
    id stack = ((id (*)(id, SEL, CGRect))ph_2749c)(self, _cmd, frame);
    if (stack != nil && darkos6_theme_enabled()) {
        ph_style_view((UIView *)stack);
        ph_style_tables_in((UIView *)stack);
    }
    return stack;
}

static void dk6_photos_stack_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_276dc)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    ph_style_view((UIView *)self);
    ph_style_tables_in((UIView *)self);
}

static void dk6_photos_stack_window(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_278d4)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    if ([(UIView *)self window] == nil)
        return;
    ph_style_view((UIView *)self);
    ph_style_tables_in((UIView *)self);
}

static void dk6_photos_stack_reload(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_27af8)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_tables_in((UIView *)self);
}

static id dk6_photos_stack_cell_for_row(id self, SEL _cmd, UITableView *table, NSIndexPath *index_path)
{
    if (table != nil && darkos6_theme_enabled())
        ph_style_table(table);
    id cell = ((id (*)(id, SEL, UITableView *, NSIndexPath *))ph_27ce8)(self, _cmd, table, index_path);
    if (cell != nil && darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)cell);
    return cell;
}

static id dk6_photos_image_row_init(id self, SEL _cmd, NSString *reuse_identifier)
{
    id cell = ((id (*)(id, SEL, NSString *))ph_27e2c)(self, _cmd, reuse_identifier);
    if (cell != nil && darkos6_theme_enabled()) {
        ph_style_cell((UITableViewCell *)cell);
        ph_clear_contents(cell);
        ph_clear_contents([(UITableViewCell *)cell contentView]);
    }
    return cell;
}

static void dk6_photos_image_row_set_background(id self, SEL _cmd, UIColor *color)
{
    if (!darkos6_theme_enabled()) {
        ((void (*)(id, SEL, UIColor *))ph_280b8)(self, _cmd, color);
        return;
    }
    ((void (*)(id, SEL, UIColor *))ph_280b8)(self, _cmd, darkos6_color_panel());
    ph_set_background((UIView *)self, darkos6_color_panel());
}

static void dk6_photos_image_row_reuse(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_2824c)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    ph_style_cell((UITableViewCell *)self);
    ph_clear_contents(self);
    ph_clear_contents([(UITableViewCell *)self contentView]);
}

static void dk6_photos_image_row_clear(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_2849c)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;
    ph_style_cell((UITableViewCell *)self);
    ph_clear_contents([(UITableViewCell *)self contentView]);
}

static void dk6_photos_image_row_set_image(id self, SEL _cmd, CGImageRef image)
{
    // the row image is content, the hook must not rewrite its pixels
    ((void (*)(id, SEL, CGImageRef))ph_2867c)(self, _cmd, image);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static void dk6_photos_image_row_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_28e50)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_cell((UITableViewCell *)self);
}

static id dk6_photos_camera_init(id self, SEL _cmd, CGRect frame, NSInteger button_bar_style)
{
    id control = ((id (*)(id, SEL, CGRect, NSInteger))ph_28e7c)(self, _cmd, frame, button_bar_style);
    if (control != nil && darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)control);
    return control;
}

static void dk6_photos_camera_load_initial(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_28fa8)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static void dk6_photos_camera_load_landscape(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_28fc8)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static void dk6_photos_camera_load_tracking(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_28fe8)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static void dk6_photos_camera_layout(id self, SEL _cmd)
{
    ((void (*)(id, SEL))ph_29008)(self, _cmd);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static BOOL dk6_photos_camera_begin_tracking(id self, SEL _cmd, UITouch *touch, UIEvent *event)
{
    BOOL handled = ((BOOL (*)(id, SEL, UITouch *, UIEvent *))ph_29028)(self, _cmd, touch, event);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
    return handled;
}

static BOOL dk6_photos_camera_continue_tracking(id self, SEL _cmd, UITouch *touch, UIEvent *event)
{
    BOOL handled = ((BOOL (*)(id, SEL, UITouch *, UIEvent *))ph_2911c)(self, _cmd, touch, event);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
    return handled;
}

static void dk6_photos_camera_end_tracking(id self, SEL _cmd, UITouch *touch, UIEvent *event)
{
    ((void (*)(id, SEL, UITouch *, UIEvent *))ph_29210)(self, _cmd, touch, event);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static void dk6_photos_camera_cancel_tracking(id self, SEL _cmd, UIEvent *event)
{
    ((void (*)(id, SEL, UIEvent *))ph_29300)(self, _cmd, event);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static void dk6_photos_camera_set_on(id self, SEL _cmd, BOOL on, double duration)
{
    ((void (*)(id, SEL, BOOL, double))ph_293d0)(self, _cmd, on, duration);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static void dk6_photos_camera_animate_image(id self, SEL _cmd, UIImageView *image_view,
                                            CGAffineTransform transform, UIImage *image, BOOL animated)
{
    ((void (*)(id, SEL, UIImageView *, CGAffineTransform, UIImage *, BOOL))ph_293fc)(
        self, _cmd, image_view, transform, image, animated);
    if (darkos6_theme_enabled())
        ph_style_camera_chrome((UIView *)self);
}

static const dk6_hook_t kPhotosHooks[] = {
    { "PLLibraryTableViewCell", "_updateSelectionStyle", (IMP)dk6_photos_library_update_selection, &ph_200b8 },
    { "PLLibraryTableViewCell", "setSelectionStyle:", (IMP)dk6_photos_library_set_selection_style, &ph_200e0 },
    { "PLLibraryTableViewCell", "layoutSubviews", (IMP)dk6_photos_library_layout, &ph_2011c },
    { "PLLibraryTableViewCell", "setSelected:animated:", (IMP)dk6_photos_library_set_selected, &ph_20144 },
    { "PLLibraryTableViewCell", "setHighlighted:animated:", (IMP)dk6_photos_library_set_highlighted, &ph_2016c },
    { "PLTableView", "initWithFrame:style:", (IMP)dk6_photos_table_init, &ph_20194 },
    { "PLTableView", "setBackgroundColor:", (IMP)dk6_photos_table_set_background, &ph_203cc },
    { "PLTableView", "didMoveToWindow", (IMP)dk6_photos_table_window, &ph_20560 },
    { "PLHighlightingTableView", "initWithFrame:style:", (IMP)dk6_photos_highlight_init, &ph_2076c },
    { "PLHighlightingTableView", "setBackgroundColor:", (IMP)dk6_photos_highlight_set_background, &ph_209a4 },
    { "PLHighlightingTableView", "layoutSubviews", (IMP)dk6_photos_highlight_layout, &ph_20b38 },
    { "PLHighlightingTableView", "didMoveToWindow", (IMP)dk6_photos_highlight_window, &ph_20d14 },
    { "PLAlbumView", "initWithFrame:", (IMP)dk6_photos_album_init, &ph_20f20 },
    { "PLAlbumView", "setBackgroundColor:", (IMP)dk6_photos_album_set_background, &ph_21364 },
    { "PLAlbumView", "layoutSubviews", (IMP)dk6_photos_album_layout, &ph_214f8 },
    { "PLAlbumView", "didMoveToWindow", (IMP)dk6_photos_album_window, &ph_21bb8 },
    { "PLAlbumView", "tableView:cellForRowAtIndexPath:", (IMP)dk6_photos_album_cell_for_row, &ph_220e8 },
    { "PLAlbumView", "_updateTableCell:photoStartIndexPath:", (IMP)dk6_photos_album_update_cell, &ph_224ec },
    { "PLAlbumView", "scrollViewDidScroll:", (IMP)dk6_photos_album_scrolled, &ph_22be0 },
    { "PLAlbumViewController", "didReceiveMemoryWarning", (IMP)dk6_photos_album_memory_warning, &ph_22fc0 },
    { "PLAlbumViewController", "loadView", (IMP)dk6_photos_album_load_view, &ph_22fdc },
    { "PLAlbumViewController", "viewDidLoad", (IMP)dk6_photos_album_view_did_load, &ph_231f8 },
    { "PLAlbumViewController", "viewWillAppear:", (IMP)dk6_photos_album_view_will_appear, &ph_23414 },
    { "PLAlbumViewController", "viewDidAppear:", (IMP)dk6_photos_album_view_did_appear, &ph_23eb4 },
    { "PLAlbumViewCell", "_updatePhotoCells", (IMP)dk6_photos_album_cell_update_photos, &ph_245b0 },
    { "PLAlbumViewCell", "initWithStyle:reuseIdentifier:", (IMP)dk6_photos_album_cell_init, &ph_248c8 },
    { "PLAlbumViewCell", "setBackgroundColor:", (IMP)dk6_photos_album_cell_set_background, &ph_24d80 },
    { "PLAlbumViewCell", "prepareForReuse", (IMP)dk6_photos_album_cell_reuse, &ph_24f14 },
    { "PLAlbumViewCell", "setCGImageRef:", (IMP)dk6_photos_album_cell_set_image, &ph_25360 },
    { "PLAlbumViewCell", "setUsesViewBasedPhotoCells:", (IMP)dk6_photos_album_cell_uses_view_cells, &ph_2622e },
    { "PLAlbumViewCell", "layoutSubviews", (IMP)dk6_photos_album_cell_layout, &ph_26258 },
    { "PLAlbumViewCell", "willMoveToSuperview:", (IMP)dk6_photos_album_cell_move_superview, &ph_268c8 },
    { "PLAlbumPhotoCellView", "initWithFrame:", (IMP)dk6_photos_photo_cell_init, &ph_26cb0 },
    { "PLAlbumPhotoCellView", "layoutSubviews", (IMP)dk6_photos_photo_cell_layout, &ph_26ef0 },
    { "PLAlbumFooterView", "initWithFrame:style:", (IMP)dk6_photos_footer_init, &ph_270e0 },
    { "PLAlbumFooterView", "layoutSubviews", (IMP)dk6_photos_footer_layout, &ph_271dc },
    { "PLStackView", "initWithFrame:", (IMP)dk6_photos_stack_init, &ph_2749c },
    { "PLStackView", "layoutSubviews", (IMP)dk6_photos_stack_layout, &ph_276dc },
    { "PLStackView", "didMoveToWindow", (IMP)dk6_photos_stack_window, &ph_278d4 },
    { "PLStackView", "reloadData", (IMP)dk6_photos_stack_reload, &ph_27af8 },
    { "PLStackView", "tableView:cellForRowAtIndexPath:", (IMP)dk6_photos_stack_cell_for_row, &ph_27ce8 },
    { "PLImageRowCell", "initWithReuseIdentifier:", (IMP)dk6_photos_image_row_init, &ph_27e2c },
    { "PLImageRowCell", "setBackgroundColor:", (IMP)dk6_photos_image_row_set_background, &ph_280b8 },
    { "PLImageRowCell", "prepareForReuse", (IMP)dk6_photos_image_row_reuse, &ph_2824c },
    { "PLImageRowCell", "clearContents", (IMP)dk6_photos_image_row_clear, &ph_2849c },
    { "PLImageRowCell", "setRowImage:", (IMP)dk6_photos_image_row_set_image, &ph_2867c },
    { "PLImageRowCell", "layoutSubviews", (IMP)dk6_photos_image_row_layout, &ph_28e50 },
    { "PLCameraVideoSwitch", "initWithFrame:buttonBarStyle:", (IMP)dk6_photos_camera_init, &ph_28e7c },
    { "PLCameraVideoSwitch", "_loadInitialResources", (IMP)dk6_photos_camera_load_initial, &ph_28fa8 },
    { "PLCameraVideoSwitch", "_loadLandscapeResources", (IMP)dk6_photos_camera_load_landscape, &ph_28fc8 },
    { "PLCameraVideoSwitch", "_loadTrackingResources", (IMP)dk6_photos_camera_load_tracking, &ph_28fe8 },
    { "PLCameraVideoSwitch", "layoutSubviews", (IMP)dk6_photos_camera_layout, &ph_29008 },
    { "PLCameraVideoSwitch", "beginTrackingWithTouch:withEvent:", (IMP)dk6_photos_camera_begin_tracking, &ph_29028 },
    { "PLCameraVideoSwitch", "continueTrackingWithTouch:withEvent:", (IMP)dk6_photos_camera_continue_tracking, &ph_2911c },
    { "PLCameraVideoSwitch", "endTrackingWithTouch:withEvent:", (IMP)dk6_photos_camera_end_tracking, &ph_29210 },
    { "PLCameraVideoSwitch", "cancelTrackingWithEvent:", (IMP)dk6_photos_camera_cancel_tracking, &ph_29300 },
    { "PLCameraVideoSwitch", "_setOn:animationDuration:", (IMP)dk6_photos_camera_set_on, &ph_293d0 },
    // the checklist row drops the trailing :animated:, the installed selector needs it
    { "PLCameraVideoSwitch", "_animateImageView:toTransform:withImage:animated:", (IMP)dk6_photos_camera_animate_image, &ph_293fc },
};

const dk6_hook_t *dk6_photos_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(kPhotosHooks) / sizeof(kPhotosHooks[0]);
    return kPhotosHooks;
}
