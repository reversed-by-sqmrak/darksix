// table, collection and label hooks
// the original themed cell chrome in one cluster because every surface shares
// the same palette and the same decoration rules

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"
#import "darkos6_rules.h"
// the vendored substrate.h points at a CydiaSubstrate tree this checkout does not ship
#import "darkos6_substrate.h"
#import <objc/message.h>

// originals installed by the registry, one per table row
static IMP cl_10ff0;
static IMP cl_115b0;
static IMP cl_11738;
static IMP cl_11894;
static IMP cl_11a38;
static IMP cl_11d20;
static IMP cl_11fd0;
static IMP cl_120b4;
static IMP cl_121c0;
static IMP cl_12420;
static IMP cl_12504;
static IMP cl_1273c;
static IMP cl_12b20;
static IMP cl_12d00;
static IMP cl_12ee0;
static IMP cl_14898;
static IMP cl_14990;
static IMP cl_14a88;
static IMP cl_14abc;
static IMP cl_14bf4;
static IMP cl_14c2c;
static IMP cl_14d68;
static IMP cl_14e44;
static IMP cl_14fa4;
static IMP cl_152bc;
static IMP cl_152e6;
static IMP cl_15330;
static IMP cl_15444;
static IMP cl_156ec;
static IMP cl_1595c;
static IMP cl_15984;
static IMP cl_159ac;
static IMP cl_15d48;
static IMP cl_1684c;

typedef NSInteger (*dk6_int_method)(id, SEL);

// color equality also has to treat the nil background as a distinct surface
static BOOL dk6_color_matches(UIColor *color, UIColor *target)
{
    if (color == target)
        return YES;
    if (color == nil || target == nil)
        return NO;
    return [color isEqual:target];
}

// saturated colors carry an app tint and must survive the dark palette
static BOOL dk6_color_is_tinted(UIColor *color)
{
    if (color == nil)
        return NO;

    CGColorRef cg = [color CGColor];
    if (cg == NULL)
        return NO;

    size_t count = CGColorGetNumberOfComponents(cg);
    if (count < 3)
        return NO;

    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL)
        return NO;

    CGFloat high = components[0];
    CGFloat low = components[0];
    for (size_t i = 1; i < 3; i++) {
        if (components[i] > high)
            high = components[i];
        if (components[i] < low)
            low = components[i];
    }
    return (high - low) > 0.18f;
}

// default text is either nil, black or one of the neutral system grays
static BOOL dk6_color_is_default_text(UIColor *color)
{
    if (color == nil)
        return YES;
    if (dk6_color_is_light(color))
        return NO;
    return !dk6_color_is_tinted(color);
}

// controls and navigation containers own their chrome, nested surfaces do not
static BOOL dk6_surface_is_replaceable(UIView *view)
{
    if (view == nil)
        return NO;
    if (dk6_view_is_control(view))
        return NO;
    if (dk6_view_is_navigation_container(view))
        return NO;
    return YES;
}

static void dk6_clear_surface(UIView *view)
{
    if (view == nil)
        return;

    UIColor *clear = [UIColor clearColor];
    if (!dk6_color_matches([view backgroundColor], clear))
        [view setBackgroundColor:clear];

    CALayer *layer = [view layer];
    if (layer != nil && [layer backgroundColor] != NULL)
        [layer setBackgroundColor:NULL];
}

// grouped lists and the calendar-style apps draw their own backgrounds
static BOOL dk6_view_is_drawn_surface(id view)
{
    if (view == nil)
        return NO;

    // the address book paints every grouped list, the calendar only its canvases
    if (darkos6_is_addressbook)
        return YES;
    if (!darkos6_is_calendar)
        return NO;

    id current = view;
    for (unsigned depth = 0; current != nil && depth < 8; depth++) {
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

// the photo library paints album thumbnails, its cells stay on the panel colour
static BOOL dk6_cell_is_photo_art(id cell)
{
    return dk6_is_kind_of(cell, "PLAlbumViewCell")
        || dk6_is_kind_of(cell, "PLImageRowCell");
}

static NSInteger dk6_cell_section_location(id cell)
{
    SEL selector = NSSelectorFromString(@"sectionLocation");
    if (cell == nil || ![cell respondsToSelector:selector])
        return 0;
    return ((dk6_int_method)objc_msgSend)(cell, selector);
}

// grouped cells that carry a section image keep their own surface
static BOOL dk6_cell_wants_clear_surface(id cell)
{
    if (cell == nil || !dk6_view_is_drawn_surface(cell))
        return NO;

    UIView *background = [cell backgroundView];
    if (background != nil && [background tag] == 0x232A)
        return YES;
    return dk6_cell_section_location(cell) != 0;
}

static UIColor *dk6_table_surface_color(id table)
{
    if (dk6_view_is_drawn_surface(table))
        return [UIColor clearColor];
    return darkos6_color_panel();
}

static UIColor *dk6_cell_base_color(id cell)
{
    if (dk6_cell_is_photo_art(cell))
        return darkos6_color_panel();
    if (darkos6_is_photos)
        return darkos6_color_panel();
    if (dk6_cell_wants_clear_surface(cell))
        return [UIColor clearColor];
    return darkos6_color_panel_alt();
}

static void dk6_theme_label(UILabel *label, UIColor *color)
{
    if (label == nil)
        return;

    if (!dk6_color_matches([label backgroundColor], [UIColor clearColor]))
        [label setBackgroundColor:[UIColor clearColor]];
    if ([label isOpaque])
        [label setOpaque:NO];

    CALayer *layer = [label layer];
    if (layer != nil && [layer backgroundColor] != NULL)
        [layer setBackgroundColor:NULL];

    if ([label shadowColor] != nil)
        [label setShadowColor:nil];

    if (color != nil && !dk6_color_matches([label textColor], color))
        [label setTextColor:color];
}

// labels nested in cells follow the same two text colours as the originals
static void dk6_theme_label_tree(UIView *view, UILabel *detail, unsigned depth)
{
    if (view == nil || depth > 6)
        return;

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews) {
        if ([sub isKindOfClass:[UILabel class]]) {
            UIColor *color = (sub == detail) ? darkos6_color_text_secondary()
                                            : darkos6_color_text_primary();
            dk6_theme_label((UILabel *)sub, color);
        } else if ([sub isKindOfClass:[UITextField class]]) {
            UITextField *field = (UITextField *)sub;
            dk6_clear_surface(field);
            if (dk6_color_is_default_text([field textColor]))
                [field setTextColor:darkos6_color_text_primary()];
        } else if ([sub isKindOfClass:[UIImageView class]] || [sub isKindOfClass:[UIControl class]]) {
            continue;
        } else if (dk6_surface_is_replaceable(sub)) {
            dk6_clear_surface(sub);
            dk6_theme_label_tree(sub, detail, depth + 1);
        }
    }
}

static void dk6_theme_cell_labels(UITableViewCell *cell)
{
    if (cell == nil)
        return;

    UILabel *detail = nil;
    if ([cell respondsToSelector:@selector(detailTextLabel)])
        detail = [cell detailTextLabel];

    dk6_theme_label([cell textLabel], darkos6_color_text_primary());
    if (detail != nil)
        dk6_theme_label(detail, darkos6_color_text_secondary());
    dk6_theme_label_tree([cell contentView], detail, 0);
}

// recursive clear pass used by header and footer views
static void dk6_clear_tree(UIView *view, unsigned depth)
{
    if (view == nil || depth > 6)
        return;

    if (dk6_surface_is_replaceable(view))
        dk6_clear_surface(view);

    if ([view isKindOfClass:[UILabel class]])
        dk6_theme_label((UILabel *)view, darkos6_color_text_primary());

    NSArray *subviews = [view subviews];
    for (UIView *sub in subviews) {
        if ([sub isKindOfClass:[UIControl class]])
            continue;
        dk6_clear_tree(sub, depth + 1);
    }
}

// buttons keep their tint colours, only default titles are lifted to the palette
static void dk6_theme_button(UIButton *button)
{
    if (button == nil)
        return;

    if (dk6_color_is_default_text([button titleColorForState:UIControlStateNormal]))
        [button setTitleColor:darkos6_color_text_primary() forState:UIControlStateNormal];

    UIColor *highlighted = [button titleColorForState:UIControlStateHighlighted];
    if (highlighted == nil || dk6_color_is_default_text(highlighted))
        [button setTitleColor:darkos6_color_text_on_panel() forState:UIControlStateHighlighted];

    UILabel *title = [button titleLabel];
    if (title != nil)
        dk6_theme_label(title, darkos6_color_text_primary());
}

#pragma mark - table header and footer

static void dk6_header_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_10ff0)(self, _cmd);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;
    if (dk6_view_is_in_titles_view(self) || dk6_view_is_music_drawn_header(self))
        return;

    if (!dk6_color_matches([self backgroundColor], [UIColor clearColor]))
        [self setBackgroundColor:[UIColor clearColor]];

    UIView *content = [self contentView];
    if (content != nil && !dk6_color_matches([content backgroundColor], [UIColor clearColor]))
        [content setBackgroundColor:[UIColor clearColor]];

    UIView *background = [self backgroundView];
    if (background != nil) {
        [background setBackgroundColor:[UIColor clearColor]];
        [background setHidden:YES];
    }

    NSArray *subviews = [self subviews];
    for (UIView *sub in subviews) {
        if (![sub isKindOfClass:[UIImageView class]])
            continue;
        if (dk6_view_is_music_artwork(sub))
            continue;
        if (![sub isHidden])
            [sub setHidden:YES];
    }

    dk6_clear_tree(self, 0);
}

#pragma mark - table view

static void dk6_table_set_background_color(UITableView *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_115b0)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *target = dk6_table_surface_color(self);
    if (dk6_color_matches(color, target))
        return;
    [self setBackgroundColor:target];
}

static void dk6_table_set_separator_color(UITableView *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_11738)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;

    // the photo library already draws its own separators
    UIColor *target = darkos6_is_photos ? [UIColor clearColor] : darkos6_color_panel_alt();
    if (dk6_color_matches(color, target))
        return;
    [self setSeparatorColor:target];
}

static void dk6_table_set_background_view(UITableView *self, SEL _cmd, UIView *view)
{
    ((void (*)(id, SEL, UIView *))cl_11894)(self, _cmd, view);

    if (!darkos6_theme_enabled() || view == nil)
        return;
    if (dk6_view_is_control(view))
        return;

    UIColor *target = dk6_table_surface_color(self);
    if (!dk6_color_matches([view backgroundColor], target))
        [view setBackgroundColor:target];
    if (![view isHidden])
        [view setHidden:YES];
}

static void dk6_table_did_move_to_window(UITableView *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_11a38)(self, _cmd);

    if (!darkos6_theme_enabled() || [self window] == nil)
        return;

    UIColor *target = dk6_table_surface_color(self);
    if (!dk6_color_matches([self backgroundColor], target))
        [self setBackgroundColor:target];

    UIView *background = [self backgroundView];
    if (background != nil && ![background isHidden]) {
        if (!dk6_color_matches([background backgroundColor], target))
            [background setBackgroundColor:target];
        [background setHidden:YES];
    }
}

static void dk6_table_reload_data(UITableView *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_11d20)(self, _cmd);

    if (!darkos6_theme_enabled())
        return;

    UIColor *target = dk6_table_surface_color(self);
    if (!dk6_color_matches([self backgroundColor], target))
        [self setBackgroundColor:target];

    UIView *background = [self backgroundView];
    if (background != nil && ![background isHidden]) {
        if (!dk6_color_matches([background backgroundColor], target))
            [background setBackgroundColor:target];
        [background setHidden:YES];
    }
}

#pragma mark - collection view

static void dk6_collection_set_background_color(UICollectionView *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_11fd0)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *target = darkos6_color_panel();
    if (dk6_color_matches(color, target))
        return;
    [self setBackgroundColor:target];
}

static void dk6_collection_set_background_view(UICollectionView *self, SEL _cmd, UIView *view)
{
    ((void (*)(id, SEL, UIView *))cl_120b4)(self, _cmd, view);

    if (!darkos6_theme_enabled() || view == nil)
        return;
    if (dk6_view_is_control(view))
        return;

    UIColor *target = darkos6_color_panel();
    if (!dk6_color_matches([view backgroundColor], target))
        [view setBackgroundColor:target];
    if (![view isHidden])
        [view setHidden:YES];
}

static void dk6_collection_did_move_to_window(UICollectionView *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_121c0)(self, _cmd);

    if (!darkos6_theme_enabled() || [self window] == nil)
        return;

    UIColor *target = darkos6_color_panel();
    if (!dk6_color_matches([self backgroundColor], target))
        [self setBackgroundColor:target];

    UIView *background = [self backgroundView];
    if (background != nil && ![background isHidden]) {
        [background setHidden:YES];
        if (!dk6_color_matches([background backgroundColor], target))
            [background setBackgroundColor:target];
    }
}

static void dk6_collection_cell_set_background_color(UICollectionViewCell *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_12420)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *target = darkos6_color_panel_alt();
    if (dk6_color_matches(color, target))
        return;
    [self setBackgroundColor:target];
}

static void dk6_collection_cell_layout_subviews(UICollectionViewCell *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_12504)(self, _cmd);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *target = darkos6_color_panel_alt();
    if (!dk6_color_matches([self backgroundColor], target))
        [self setBackgroundColor:target];

    UIView *content = [self contentView];
    if (content != nil) {
        if (!dk6_color_matches([content backgroundColor], target))
            [content setBackgroundColor:target];
        dk6_theme_label_tree(content, nil, 0);
    }
}

#pragma mark - table cell

static void dk6_cell_set_background_color(UITableViewCell *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_1273c)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *target = dk6_cell_base_color(self);
    if (dk6_color_matches(color, target))
        return;
    [self setBackgroundColor:target];
}

static void dk6_cell_clear_subview_highlights(UITableViewCell *self)
{
    UIView *accessory = [self accessoryView];
    NSArray *subviews = [self subviews];
    for (UIView *sub in subviews) {
        if (sub == accessory)
            continue;
        if ([sub respondsToSelector:@selector(setHighlighted:)])
            ((void (*)(id, SEL, BOOL))objc_msgSend)(sub, @selector(setHighlighted:), NO);
    }
}

static void dk6_cell_set_selected(UITableViewCell *self, SEL _cmd, BOOL selected, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))cl_12b20)(self, _cmd, selected, animated);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIView *content = [self contentView];
    if (content != nil) {
        UIColor *base = dk6_cell_base_color(self);
        BOOL painted = !dk6_color_matches(base, [UIColor clearColor]);
        UIColor *target = (selected && painted) ? darkos6_color_panel_highlight() : base;
        if (!dk6_color_matches([content backgroundColor], target))
            [content setBackgroundColor:target];
    }

    if (selected)
        dk6_cell_clear_subview_highlights(self);
}

static void dk6_cell_set_highlighted(UITableViewCell *self, SEL _cmd, BOOL highlighted, BOOL animated)
{
    ((void (*)(id, SEL, BOOL, BOOL))cl_12d00)(self, _cmd, highlighted, animated);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIView *content = [self contentView];
    if (content != nil) {
        UIColor *base = dk6_cell_base_color(self);
        BOOL painted = !dk6_color_matches(base, [UIColor clearColor]);
        UIColor *target = (highlighted && painted) ? darkos6_color_panel_highlight() : base;
        if (!dk6_color_matches([content backgroundColor], target))
            [content setBackgroundColor:target];
    }

    if (highlighted)
        dk6_cell_clear_subview_highlights(self);
}

static void dk6_cell_layout_subviews(UITableViewCell *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_12ee0)(self, _cmd);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *base = dk6_cell_base_color(self);
    if (!dk6_color_matches([self backgroundColor], base))
        [self setBackgroundColor:base];

    UIView *content = [self contentView];
    if (content != nil) {
        if (!dk6_color_matches([content backgroundColor], base))
            [content setBackgroundColor:base];
        dk6_theme_cell_labels(self);
    }

    UIView *background = [self backgroundView];
    if (background != nil) {
        if (dk6_color_matches(base, [UIColor clearColor])) {
            [background setHidden:YES];
        } else if (![background isKindOfClass:[UIImageView class]]) {
            if (!dk6_color_matches([background backgroundColor], base))
                [background setBackgroundColor:base];
            if (darkos6_is_music) {
                CALayer *layer = [background layer];
                if (layer != nil && [layer backgroundColor] != NULL)
                    [layer setBackgroundColor:NULL];
            }
        }
    }
}

static UIImage *dk6_cell_disclosure_image(id self, SEL _cmd, BOOL pressed, IMP original, CGFloat amount)
{
    UIImage *image = ((id (*)(id, SEL, BOOL))original)(self, _cmd, pressed);
    if (!darkos6_theme_enabled() || image == nil)
        return image;

    UIImage *darkened = dk6_darkened_image(image, amount);
    return darkened != nil ? darkened : image;
}

static UIImage *dk6_cell_disclosure(id self, SEL _cmd, BOOL pressed)
{
    return dk6_cell_disclosure_image(self, _cmd, pressed, cl_14898, 0.45f);
}

static UIImage *dk6_cell_disclosure_pressed(id self, SEL _cmd, BOOL pressed)
{
    return dk6_cell_disclosure_image(self, _cmd, pressed, cl_14990, 0.25f);
}

static void dk6_cell_set_section_location(UITableViewCell *self, SEL _cmd, NSInteger location, BOOL animated)
{
    ((void (*)(id, SEL, NSInteger, BOOL))cl_14a88)(self, _cmd, location, animated);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_view_is_control(self))
        return;

    UIColor *base = dk6_cell_base_color(self);
    UIView *content = [self contentView];
    if (content != nil && !dk6_color_matches([content backgroundColor], base))
        [content setBackgroundColor:base];

    UIView *background = [self backgroundView];
    if (background != nil && ![background isKindOfClass:[UIImageView class]]
        && !dk6_color_matches([background backgroundColor], base))
        [background setBackgroundColor:base];

    UIView *selected = [self selectedBackgroundView];
    if (selected != nil && ![selected isKindOfClass:[UIImageView class]]
        && !dk6_color_matches([selected backgroundColor], darkos6_color_panel_highlight()))
        [selected setBackgroundColor:darkos6_color_panel_highlight()];
}

#pragma mark - label

static void dk6_label_set_background_color(UILabel *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_14abc)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;
    if (dk6_color_matches(color, [UIColor clearColor]))
        return;
    [self setBackgroundColor:[UIColor clearColor]];
}

static void dk6_label_set_opaque(UILabel *self, SEL _cmd, BOOL opaque)
{
    ((void (*)(id, SEL, BOOL))cl_14bf4)(self, _cmd, opaque);

    if (!darkos6_theme_enabled() || !opaque)
        return;
    [self setOpaque:NO];
}

static void dk6_label_set_text_color(UILabel *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_14c2c)(self, _cmd, color);

    if (!darkos6_theme_enabled())
        return;
    if (!dk6_color_is_default_text(color))
        return;

    UIColor *target = darkos6_color_text_primary();
    if (dk6_color_matches(color, target))
        return;
    [self setTextColor:target];
}

static void dk6_label_set_shadow_color(UILabel *self, SEL _cmd, UIColor *color)
{
    ((void (*)(id, SEL, UIColor *))cl_14d68)(self, _cmd, color);

    if (!darkos6_theme_enabled() || color == nil)
        return;
    [self setShadowColor:nil];
}

static void dk6_label_set_attributed_text(UILabel *self, SEL _cmd, NSAttributedString *text)
{
    ((void (*)(id, SEL, NSAttributedString *))cl_14e44)(self, _cmd, text);

    if (!darkos6_theme_enabled() || !darkos6_is_music)
        return;
    if (text == nil || [text length] == 0)
        return;

    NSMutableAttributedString *copy = [[NSMutableAttributedString alloc] initWithAttributedString:text];
    __block BOOL changed = NO;
    [text enumerateAttribute:NSForegroundColorAttributeName
                     inRange:NSMakeRange(0, [text length])
                     options:0
                  usingBlock:^(id value, NSRange range, BOOL *stop) {
        if (!dk6_color_is_default_text((UIColor *)value))
            return;
        [copy addAttribute:NSForegroundColorAttributeName
                     value:darkos6_color_text_primary()
                     range:range];
        changed = YES;
    }];

    if (changed)
        [self setAttributedText:copy];
    [copy release];
}

static void dk6_label_draw_text_in_rect(UILabel *self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled()) {
        if (!dk6_color_matches([self backgroundColor], [UIColor clearColor]))
            [self setBackgroundColor:[UIColor clearColor]];

        // the shadow setter hook strips app shadows, so the draw pass owns them
        if (cl_14d68 != NULL)
            ((void (*)(id, SEL, UIColor *))cl_14d68)(self, @selector(setShadowColor:), darkos6_color_shadow());
        [self setShadowOffset:CGSizeMake(0, 1)];

        if (dk6_color_is_default_text([self textColor]))
            [self setTextColor:darkos6_color_text_primary()];
    }

    ((void (*)(id, SEL, CGRect))cl_14fa4)(self, _cmd, rect);
}

static void dk6_label_did_move_to_superview(UILabel *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_152bc)(self, _cmd);

    if (!darkos6_theme_enabled())
        return;
    dk6_theme_label(self, darkos6_color_text_primary());
}

static void dk6_label_did_move_to_window(UILabel *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_152e6)(self, _cmd);

    if (!darkos6_theme_enabled() || [self window] == nil)
        return;
    dk6_theme_label(self, darkos6_color_text_primary());
}

#pragma mark - button

static void dk6_button_set_title_color(UIButton *self, SEL _cmd, UIColor *color, UIControlState state)
{
    ((void (*)(id, SEL, UIColor *, UIControlState))cl_15330)(self, _cmd, color, state);

    if (!darkos6_theme_enabled())
        return;

    // disabled titles sit on the alternate panel, tinted states stay untouched
    if (state == UIControlStateDisabled) {
        UIColor *target = darkos6_color_panel_alt();
        if (!dk6_color_matches(color, target))
            [self setTitleColor:target forState:state];
        return;
    }

    if (!dk6_color_is_default_text(color))
        return;

    UIColor *target = darkos6_color_text_primary();
    if (dk6_color_matches(color, target))
        return;
    [self setTitleColor:target forState:state];
}

static UIImage *dk6_button_image_for_state(UIImage *image, UIControlState state)
{
    if (state != UIControlStateDisabled)
        return image;

    UIImage *darkened = dk6_darkened_image(image, 0.45f);
    return darkened != nil ? darkened : image;
}

static void dk6_button_set_background_image(UIButton *self, SEL _cmd, UIImage *image, UIControlState state)
{
    if (!darkos6_theme_enabled() || image == nil || dk6_view_is_web_browser(self)
        || darkos6_is_reminders) {
        ((void (*)(id, SEL, UIImage *, UIControlState))cl_15444)(self, _cmd, image, state);
        return;
    }

    UIImage *adjusted = dk6_button_image_for_state(image, state);
    ((void (*)(id, SEL, UIImage *, UIControlState))cl_15444)(self, _cmd, adjusted, state);
}

static void dk6_button_set_image(UIButton *self, SEL _cmd, UIImage *image, UIControlState state)
{
    if (!darkos6_theme_enabled() || image == nil || dk6_view_is_web_browser(self)) {
        ((void (*)(id, SEL, UIImage *, UIControlState))cl_156ec)(self, _cmd, image, state);
        return;
    }

    // the normal artwork is already tinted, only the disabled drawing is dimmed
    if (state != UIControlStateDisabled) {
        ((void (*)(id, SEL, UIImage *, UIControlState))cl_156ec)(self, _cmd, image, state);
        return;
    }

    UIImage *darkened = dk6_darkened_image(image, 0.4f);
    UIImage *adjusted = darkened != nil ? darkened : image;
    ((void (*)(id, SEL, UIImage *, UIControlState))cl_156ec)(self, _cmd, adjusted, state);
}

static void dk6_button_set_selected(UIButton *self, SEL _cmd, BOOL selected)
{
    ((void (*)(id, SEL, BOOL))cl_1595c)(self, _cmd, selected);

    if (!darkos6_theme_enabled() || dk6_view_is_web_browser(self))
        return;
    dk6_theme_button(self);
}

static void dk6_button_set_highlighted(UIButton *self, SEL _cmd, BOOL highlighted)
{
    ((void (*)(id, SEL, BOOL))cl_15984)(self, _cmd, highlighted);

    if (!darkos6_theme_enabled() || dk6_view_is_web_browser(self))
        return;
    dk6_theme_button(self);
}

static void dk6_button_layout_subviews(UIButton *self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_159ac)(self, _cmd);

    if (!darkos6_theme_enabled() || dk6_view_is_web_browser(self))
        return;
    dk6_theme_button(self);
}

#pragma mark - navigation button

static void dk6_nav_button_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cl_15d48)(self, _cmd);

    if (!darkos6_theme_enabled() || dk6_view_is_web_browser(self))
        return;

    // reminders uses a translucent bar, its buttons keep clear chrome
    if (darkos6_is_reminders) {
        [self setBackgroundColor:[UIColor clearColor]];

        UILabel *title = [self titleLabel];
        if (title != nil) {
            [title setBackgroundColor:[UIColor clearColor]];
            [title setTextColor:[UIColor whiteColor]];
        }

        UIImageView *image = [self imageView];
        if (image != nil)
            [image setBackgroundColor:[UIColor clearColor]];
        return;
    }

    UILabel *title = [self titleLabel];
    if (title != nil) {
        [title setBackgroundColor:[UIColor clearColor]];
        if (dk6_color_is_default_text([title textColor]))
            [title setTextColor:darkos6_color_text_primary()];
    }

    UIImageView *image = [self imageView];
    if (image != nil && !dk6_view_is_music_artwork(image))
        [image setBackgroundColor:[UIColor clearColor]];
}

static void dk6_nav_button_set_image(id self, SEL _cmd, UIImage *image, UIControlState state)
{
    if (!darkos6_theme_enabled() || image == nil || dk6_view_is_web_browser(self)) {
        ((void (*)(id, SEL, UIImage *, UIControlState))cl_1684c)(self, _cmd, image, state);
        return;
    }

    CGFloat amount = (state == UIControlStateDisabled) ? 0.45f : 0.3f;
    UIImage *darkened = dk6_darkened_image(image, amount);
    UIImage *adjusted = darkened != nil ? darkened : image;
    ((void (*)(id, SEL, UIImage *, UIControlState))cl_1684c)(self, _cmd, adjusted, state);
}

#pragma mark - registry

static const dk6_hook_t g_cells_hooks[] = {
    { "UITableViewHeaderFooterView", "layoutSubviews", (IMP)dk6_header_layout_subviews, &cl_10ff0 },
    { "UITableView", "setBackgroundColor:", (IMP)dk6_table_set_background_color, &cl_115b0 },
    { "UITableView", "setSeparatorColor:", (IMP)dk6_table_set_separator_color, &cl_11738 },
    { "UITableView", "setBackgroundView:", (IMP)dk6_table_set_background_view, &cl_11894 },
    { "UITableView", "didMoveToWindow", (IMP)dk6_table_did_move_to_window, &cl_11a38 },
    { "UITableView", "reloadData", (IMP)dk6_table_reload_data, &cl_11d20 },
    { "UICollectionView", "setBackgroundColor:", (IMP)dk6_collection_set_background_color, &cl_11fd0 },
    { "UICollectionView", "setBackgroundView:", (IMP)dk6_collection_set_background_view, &cl_120b4 },
    { "UICollectionView", "didMoveToWindow", (IMP)dk6_collection_did_move_to_window, &cl_121c0 },
    { "UICollectionViewCell", "setBackgroundColor:", (IMP)dk6_collection_cell_set_background_color, &cl_12420 },
    { "UICollectionViewCell", "layoutSubviews", (IMP)dk6_collection_cell_layout_subviews, &cl_12504 },
    { "UITableViewCell", "setBackgroundColor:", (IMP)dk6_cell_set_background_color, &cl_1273c },
    { "UITableViewCell", "setSelected:animated:", (IMP)dk6_cell_set_selected, &cl_12b20 },
    { "UITableViewCell", "setHighlighted:animated:", (IMP)dk6_cell_set_highlighted, &cl_12d00 },
    { "UITableViewCell", "layoutSubviews", (IMP)dk6_cell_layout_subviews, &cl_12ee0 },
    { "UITableViewCell", "_disclosureImage:", (IMP)dk6_cell_disclosure, &cl_14898 },
    { "UITableViewCell", "_disclosurePressedImage:", (IMP)dk6_cell_disclosure_pressed, &cl_14990 },
    { "UITableViewCell", "setSectionLocation:animated:", (IMP)dk6_cell_set_section_location, &cl_14a88 },
    { "UILabel", "setBackgroundColor:", (IMP)dk6_label_set_background_color, &cl_14abc },
    { "UILabel", "setOpaque:", (IMP)dk6_label_set_opaque, &cl_14bf4 },
    { "UILabel", "setTextColor:", (IMP)dk6_label_set_text_color, &cl_14c2c },
    { "UILabel", "setShadowColor:", (IMP)dk6_label_set_shadow_color, &cl_14d68 },
    { "UILabel", "setAttributedText:", (IMP)dk6_label_set_attributed_text, &cl_14e44 },
    { "UILabel", "drawTextInRect:", (IMP)dk6_label_draw_text_in_rect, &cl_14fa4 },
    { "UILabel", "didMoveToSuperview", (IMP)dk6_label_did_move_to_superview, &cl_152bc },
    { "UILabel", "didMoveToWindow", (IMP)dk6_label_did_move_to_window, &cl_152e6 },
    { "UIButton", "setTitleColor:forState:", (IMP)dk6_button_set_title_color, &cl_15330 },
    { "UIButton", "setBackgroundImage:forState:", (IMP)dk6_button_set_background_image, &cl_15444 },
    { "UIButton", "setImage:forState:", (IMP)dk6_button_set_image, &cl_156ec },
    { "UIButton", "setSelected:", (IMP)dk6_button_set_selected, &cl_1595c },
    { "UIButton", "setHighlighted:", (IMP)dk6_button_set_highlighted, &cl_15984 },
    { "UIButton", "layoutSubviews", (IMP)dk6_button_layout_subviews, &cl_159ac },
    { "UINavigationButton", "layoutSubviews", (IMP)dk6_nav_button_layout_subviews, &cl_15d48 },
    { "UINavigationButton", "setImage:forState:", (IMP)dk6_nav_button_set_image, &cl_1684c },
};

const dk6_hook_t *dk6_cells_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(g_cells_hooks) / sizeof(g_cells_hooks[0]);
    return g_cells_hooks;
}
