// calendar and eventkit painter hooks
// the eventkit views keep their system backgrounds, so each hook clears the
// background and paints the palette before the original draws its own chrome

#import "darkos6.h"
#import "darkos6_hooks.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>

// private EventKitUI selector, the class is only reached after dlopen
@interface NSObject (DK6DayPainterPrivate)
- (BOOL)isInMonth;
@end

static IMP cal_29738;
static IMP cal_29a34;
static IMP cal_29bcc;
static IMP cal_29c04;
static IMP cal_2a09c;
static IMP cal_2a1d0;
static IMP cal_2a330;
static IMP cal_2a448;
static IMP cal_2a520;
static IMP cal_2a56c;
static IMP cal_2a5ac;
static IMP cal_2a5ec;
static IMP cal_2a650;
static IMP cal_2a6ac;
static IMP cal_2a708;
static IMP cal_2a754;
static IMP cal_2a794;
static IMP cal_2a7d4;
static IMP cal_2a808;
static IMP cal_2a968;
static IMP cal_2aa80;
static IMP cal_2ace4;
static IMP cal_2ae40;
static IMP cal_2af58;
static IMP cal_2aff8;
static IMP cal_2b154;
static IMP cal_2b474;
static IMP cal_2b514;
static IMP cal_2b670;
static IMP cal_2b794;
static IMP cal_2b834;
static IMP cal_2b990;
static IMP cal_2bab4;
static IMP cal_2bb54;
static IMP cal_2bcb0;
static IMP cal_2bdd4;
static IMP cal_2be74;
static IMP cal_2bfd0;

static void calendar_clear_view(id view)
{
    if (view == nil)
        return;
    [(UIView *)view setBackgroundColor:[UIColor clearColor]];
    [(UIView *)view setOpaque:NO];
}

static void calendar_apply_view_theme(id view)
{
    if (view == nil || !darkos6_theme_enabled())
        return;
    calendar_clear_view(view);
}

// the calendar draws on the window, so drawRect has to supply the layer the
// framework expects the window to provide
static void calendar_fill_panel(CGRect rect)
{
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (context == NULL)
        return;
    CGContextSetFillColorWithColor(context, [darkos6_color_panel() CGColor]);
    CGContextFillRect(context, rect);
}

static BOOL calendar_colour_components(UIColor *color, CGFloat *red, CGFloat *green, CGFloat *blue,
                                       CGFloat *alpha)
{
    if ([color getRed:red green:green blue:blue alpha:alpha])
        return YES;

    CGFloat white = 0;
    if ([color getWhite:&white alpha:alpha]) {
        *red = white;
        *green = white;
        *blue = white;
        return YES;
    }
    return NO;
}

// the banner tint and the grid labels arrive in different system colours, so a
// label keeps its role instead of every label becoming the same tone
static void calendar_paint_label(id label)
{
    if (label == nil)
        return;

    [(UILabel *)label setBackgroundColor:[UIColor clearColor]];
    [(UILabel *)label setOpaque:NO];
    if ([[(UILabel *)label layer] backgroundColor] != NULL)
        [[(UILabel *)label layer] setBackgroundColor:NULL];
    if ([(UILabel *)label shadowColor] != nil)
        [(UILabel *)label setShadowColor:nil];

    UIColor *current = [(UILabel *)label textColor];
    if (current == nil)
        return;
    if (current == darkos6_color_text_primary() || current == darkos6_color_text_secondary())
        return;

    CGFloat red = 0, green = 0, blue = 0, alpha = 1;
    if (!calendar_colour_components(current, &red, &green, &blue, &alpha))
        return;
    if (alpha < 0.15f)
        return;

    CGFloat luma = 0.299f * red + 0.587f * green + 0.114f * blue;
    BOOL tinted = red < 0.55f && blue > 0.28f;
    BOOL midtone = luma >= 0.18f && luma <= 0.65f;
    if (tinted || midtone)
        [(UILabel *)label setTextColor:darkos6_color_text_secondary()];
    else if (luma < 0.66f)
        [(UILabel *)label setTextColor:darkos6_color_text_primary()];
}

// controls own their own labels, so the walk stops before their subviews
static void calendar_paint_subview_labels(id view)
{
    if (view == nil)
        return;

    for (id subview in [(UIView *)view subviews]) {
        if ([subview isKindOfClass:[UILabel class]])
            calendar_paint_label(subview);
        else if ([[(UIView *)subview subviews] count] > 0 && ![subview isKindOfClass:[UIControl class]])
            calendar_paint_subview_labels(subview);
    }
}

// 259 EKDayTimeContentView drawRect:
static void dk6_day_time_content_draw_rect(id self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled()) {
        UIView *view = (UIView *)self;
        calendar_clear_view(view);
        UIView *parent = [view superview];
        if (parent != nil)
            [parent setBackgroundColor:[UIColor clearColor]];
        calendar_fill_panel(rect);
    }
    ((void (*)(id, SEL, CGRect))cal_29738)(self, _cmd, rect);
}

// 260 EKDayTimeView initWithFrame:
static id dk6_day_time_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_29a34)(self, _cmd, frame);
    if (view == nil || !darkos6_theme_enabled())
        return view;

    calendar_clear_view(view);
    if ([view respondsToSelector:@selector(setUsesLightText:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(view, @selector(setUsesLightText:), YES);
    return view;
}

// 261 EKDayTimeView setUsesLightText:
static void dk6_day_time_set_uses_light_text(id self, SEL _cmd, BOOL flag)
{
    ((void (*)(id, SEL, BOOL))cal_29bcc)(self, _cmd, darkos6_theme_enabled() ? YES : flag);
}

// 262 EKDayTimeView layoutSubviews
static void dk6_day_time_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_29c04)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    UIView *view = (UIView *)self;
    calendar_clear_view(view);
    if ([view respondsToSelector:@selector(setUsesLightText:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(view, @selector(setUsesLightText:), YES);

    UIView *parent = [view superview];
    if (parent != nil)
        [parent setBackgroundColor:[UIColor clearColor]];

    // the hour grid is made of plain views, they all need a clear layer
    for (id subview in [view subviews])
        calendar_clear_view(subview);
}

// 263 EKDayTimeView drawRect:forContentView:withHourRange:
static void dk6_day_time_draw_rect_for_content(id self, SEL _cmd, CGRect rect, id content,
                                               NSRange hour_range)
{
    // the content view paints the palette, this method only draws the hour lines
    ((void (*)(id, SEL, CGRect, id, NSRange))cal_2a09c)(self, _cmd, rect, content, hour_range);
}

// 264 EKDayGridView initWithFrame:
static id dk6_day_grid_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2a1d0)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 265 EKDayGridView layoutSubviews
static void dk6_day_grid_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2a330)(self, _cmd);
    calendar_apply_view_theme(self);
}

// 266 EKDayPainter drawBackground:
static void dk6_day_painter_draw_background(id self, SEL _cmd, id view)
{
    // in-month days sit on the palette fill, only out-of-month days keep their
    // own shading so the month boundary stays visible
    if (darkos6_theme_enabled() && [self isInMonth])
        return;
    ((void (*)(id, SEL, id))cal_2a448)(self, _cmd, view);
}

// 267 EKDayPainter outOfMonthBackgroundColor
static UIColor *dk6_day_painter_out_of_month_background(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return [UIColor clearColor];
    return ((UIColor *(*)(id, SEL))cal_2a520)(self, _cmd);
}

// 268 EKDayPainter outOfMonthTextColor
static UIColor *dk6_day_painter_out_of_month_text(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_secondary();
    return ((UIColor *(*)(id, SEL))cal_2a56c)(self, _cmd);
}

// 269 EKDayPainter inMonthTextColor
static UIColor *dk6_day_painter_in_month_text(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_primary();
    return ((UIColor *(*)(id, SEL))cal_2a5ac)(self, _cmd);
}

// 270 EKDayPainter todayTextColor
static UIColor *dk6_day_painter_today_text(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_accent();
    return ((UIColor *(*)(id, SEL))cal_2a5ec)(self, _cmd);
}

// 271 EKMonthPainter gridlineColor
static UIColor *dk6_month_painter_gridline(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_panel_alt();
    return ((UIColor *(*)(id, SEL))cal_2a650)(self, _cmd);
}

// 272 EKMonthPainter headerLineColor
static UIColor *dk6_month_painter_header_line(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_panel_deep();
    return ((UIColor *(*)(id, SEL))cal_2a6ac)(self, _cmd);
}

// 273 EKMonthPainter headerFillColor
static UIColor *dk6_month_painter_header_fill(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return [UIColor clearColor];
    return ((UIColor *(*)(id, SEL))cal_2a708)(self, _cmd);
}

// 274 EKMonthPainter monthTitleColor
static UIColor *dk6_month_painter_month_title(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_primary();
    return ((UIColor *(*)(id, SEL))cal_2a754)(self, _cmd);
}

// 275 EKMonthPainter weekdayTextColor
static UIColor *dk6_month_painter_weekday_text(id self, SEL _cmd)
{
    if (darkos6_theme_enabled())
        return darkos6_color_text_secondary();
    return ((UIColor *(*)(id, SEL))cal_2a794)(self, _cmd);
}

// 276 EKMonthPainter thisMonthBackgroundGradientImage
static UIImage *dk6_month_painter_this_month_gradient(id self, SEL _cmd)
{
    // a nil gradient is the only way to stop the painter from filling this month
    if (darkos6_theme_enabled())
        return nil;
    return ((UIImage *(*)(id, SEL))cal_2a7d4)(self, _cmd);
}

// 277 EKPadAllDayView initWithFrame:
static id dk6_pad_all_day_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2a808)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 278 EKPadAllDayView layoutSubviews
static void dk6_pad_all_day_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2a968)(self, _cmd);
    calendar_apply_view_theme(self);
}

// 279 EKDayBannerNameView layoutSubviews
static void dk6_day_banner_name_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2aa80)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    UIView *view = (UIView *)self;
    calendar_clear_view(view);
    for (id subview in [view subviews]) {
        if ([subview isKindOfClass:[UILabel class]])
            calendar_paint_label(subview);
    }
}

// 280 CalendarYearViewCalendar initWithFrame:
static id dk6_calendar_year_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2ace4)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 281 CalendarYearViewCalendar layoutSubviews
static void dk6_calendar_year_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2ae40)(self, _cmd);
    calendar_apply_view_theme(self);
}

// 282 CalendarYearViewCalendar drawRect:
static void dk6_calendar_year_draw_rect(id self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled())
        calendar_fill_panel(rect);
    ((void (*)(id, SEL, CGRect))cal_2af58)(self, _cmd, rect);
}

// 283 CalendarMonthViewCalendar initWithFrame:
static id dk6_calendar_month_view_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2aff8)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 284 CalendarMonthViewCalendar layoutSubviews
static void dk6_calendar_month_view_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2b154)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    UIView *view = (UIView *)self;
    calendar_clear_view(view);
    for (id subview in [view subviews]) {
        // buttons draw their own chrome, a clear background would erase it
        if (![subview isKindOfClass:[UIButton class]])
            calendar_clear_view(subview);
        if ([subview isKindOfClass:[UILabel class]]) {
            calendar_paint_label(subview);
            [(UILabel *)subview setTextColor:darkos6_color_text_primary()];
        }
    }
}

// 285 CalendarMonthViewCalendar drawRect:
static void dk6_calendar_month_view_draw_rect(id self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled())
        calendar_fill_panel(rect);
    ((void (*)(id, SEL, CGRect))cal_2b474)(self, _cmd, rect);
}

// 286 CalendarMonthNameView initWithFrame:
static id dk6_calendar_month_name_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2b514)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 287 CalendarMonthNameView layoutSubviews
static void dk6_calendar_month_name_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2b670)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    calendar_clear_view(self);
    calendar_paint_subview_labels(self);
}

// 288 CalendarMonthNameView drawRect:
static void dk6_calendar_month_name_draw_rect(id self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled())
        calendar_fill_panel(rect);
    ((void (*)(id, SEL, CGRect))cal_2b794)(self, _cmd, rect);
}

// 289 CalendarMonthDayHeadingsView initWithFrame:
static id dk6_calendar_headings_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2b834)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 290 CalendarMonthDayHeadingsView layoutSubviews
static void dk6_calendar_headings_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2b990)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    calendar_clear_view(self);
    calendar_paint_subview_labels(self);
}

// 291 CalendarMonthDayHeadingsView drawRect:
static void dk6_calendar_headings_draw_rect(id self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled())
        calendar_fill_panel(rect);
    ((void (*)(id, SEL, CGRect))cal_2bab4)(self, _cmd, rect);
}

// 292 CalendarMiniMonth initWithFrame:
static id dk6_calendar_mini_month_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2bb54)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 293 CalendarMiniMonth layoutSubviews
static void dk6_calendar_mini_month_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2bcb0)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    calendar_clear_view(self);
    calendar_paint_subview_labels(self);
}

// 294 CalendarMiniMonth drawRect:
static void dk6_calendar_mini_month_draw_rect(id self, SEL _cmd, CGRect rect)
{
    if (darkos6_theme_enabled())
        calendar_fill_panel(rect);
    ((void (*)(id, SEL, CGRect))cal_2bdd4)(self, _cmd, rect);
}

// 295 CalendarMonthControl initWithFrame:
static id dk6_calendar_month_control_init_with_frame(id self, SEL _cmd, CGRect frame)
{
    id view = ((id (*)(id, SEL, CGRect))cal_2be74)(self, _cmd, frame);
    calendar_apply_view_theme(view);
    return view;
}

// 296 CalendarMonthControl layoutSubviews
static void dk6_calendar_month_control_layout_subviews(id self, SEL _cmd)
{
    ((void (*)(id, SEL))cal_2bfd0)(self, _cmd);
    if (!darkos6_theme_enabled())
        return;

    calendar_clear_view(self);
    calendar_paint_subview_labels(self);
}

static const dk6_hook_t g_calendar_hooks[] = {
    { "EKDayTimeContentView", "drawRect:", (IMP)dk6_day_time_content_draw_rect, &cal_29738 },
    { "EKDayTimeView", "initWithFrame:", (IMP)dk6_day_time_init_with_frame, &cal_29a34 },
    { "EKDayTimeView", "setUsesLightText:", (IMP)dk6_day_time_set_uses_light_text, &cal_29bcc },
    { "EKDayTimeView", "layoutSubviews", (IMP)dk6_day_time_layout_subviews, &cal_29c04 },
    { "EKDayTimeView", "drawRect:forContentView:withHourRange:",
      (IMP)dk6_day_time_draw_rect_for_content, &cal_2a09c },
    { "EKDayGridView", "initWithFrame:", (IMP)dk6_day_grid_init_with_frame, &cal_2a1d0 },
    { "EKDayGridView", "layoutSubviews", (IMP)dk6_day_grid_layout_subviews, &cal_2a330 },
    { "EKDayPainter", "drawBackground:", (IMP)dk6_day_painter_draw_background, &cal_2a448 },
    { "EKDayPainter", "outOfMonthBackgroundColor", (IMP)dk6_day_painter_out_of_month_background,
      &cal_2a520 },
    { "EKDayPainter", "outOfMonthTextColor", (IMP)dk6_day_painter_out_of_month_text, &cal_2a56c },
    { "EKDayPainter", "inMonthTextColor", (IMP)dk6_day_painter_in_month_text, &cal_2a5ac },
    { "EKDayPainter", "todayTextColor", (IMP)dk6_day_painter_today_text, &cal_2a5ec },
    { "EKMonthPainter", "gridlineColor", (IMP)dk6_month_painter_gridline, &cal_2a650 },
    { "EKMonthPainter", "headerLineColor", (IMP)dk6_month_painter_header_line, &cal_2a6ac },
    { "EKMonthPainter", "headerFillColor", (IMP)dk6_month_painter_header_fill, &cal_2a708 },
    { "EKMonthPainter", "monthTitleColor", (IMP)dk6_month_painter_month_title, &cal_2a754 },
    { "EKMonthPainter", "weekdayTextColor", (IMP)dk6_month_painter_weekday_text, &cal_2a794 },
    { "EKMonthPainter", "thisMonthBackgroundGradientImage",
      (IMP)dk6_month_painter_this_month_gradient, &cal_2a7d4 },
    { "EKPadAllDayView", "initWithFrame:", (IMP)dk6_pad_all_day_init_with_frame, &cal_2a808 },
    { "EKPadAllDayView", "layoutSubviews", (IMP)dk6_pad_all_day_layout_subviews, &cal_2a968 },
    { "EKDayBannerNameView", "layoutSubviews", (IMP)dk6_day_banner_name_layout_subviews, &cal_2aa80 },
    { "CalendarYearViewCalendar", "initWithFrame:", (IMP)dk6_calendar_year_init_with_frame,
      &cal_2ace4 },
    { "CalendarYearViewCalendar", "layoutSubviews", (IMP)dk6_calendar_year_layout_subviews,
      &cal_2ae40 },
    { "CalendarYearViewCalendar", "drawRect:", (IMP)dk6_calendar_year_draw_rect, &cal_2af58 },
    { "CalendarMonthViewCalendar", "initWithFrame:", (IMP)dk6_calendar_month_view_init_with_frame,
      &cal_2aff8 },
    { "CalendarMonthViewCalendar", "layoutSubviews", (IMP)dk6_calendar_month_view_layout_subviews,
      &cal_2b154 },
    { "CalendarMonthViewCalendar", "drawRect:", (IMP)dk6_calendar_month_view_draw_rect, &cal_2b474 },
    { "CalendarMonthNameView", "initWithFrame:", (IMP)dk6_calendar_month_name_init_with_frame,
      &cal_2b514 },
    { "CalendarMonthNameView", "layoutSubviews", (IMP)dk6_calendar_month_name_layout_subviews,
      &cal_2b670 },
    { "CalendarMonthNameView", "drawRect:", (IMP)dk6_calendar_month_name_draw_rect, &cal_2b794 },
    { "CalendarMonthDayHeadingsView", "initWithFrame:",
      (IMP)dk6_calendar_headings_init_with_frame, &cal_2b834 },
    { "CalendarMonthDayHeadingsView", "layoutSubviews",
      (IMP)dk6_calendar_headings_layout_subviews, &cal_2b990 },
    { "CalendarMonthDayHeadingsView", "drawRect:", (IMP)dk6_calendar_headings_draw_rect,
      &cal_2bab4 },
    { "CalendarMiniMonth", "initWithFrame:", (IMP)dk6_calendar_mini_month_init_with_frame,
      &cal_2bb54 },
    { "CalendarMiniMonth", "layoutSubviews", (IMP)dk6_calendar_mini_month_layout_subviews,
      &cal_2bcb0 },
    { "CalendarMiniMonth", "drawRect:", (IMP)dk6_calendar_mini_month_draw_rect, &cal_2bdd4 },
    { "CalendarMonthControl", "initWithFrame:", (IMP)dk6_calendar_month_control_init_with_frame,
      &cal_2be74 },
    { "CalendarMonthControl", "layoutSubviews", (IMP)dk6_calendar_month_control_layout_subviews,
      &cal_2bfd0 },
};

const dk6_hook_t *dk6_calendar_hooks(size_t *count)
{
    if (count != NULL)
        *count = sizeof(g_calendar_hooks) / sizeof(g_calendar_hooks[0]);
    return g_calendar_hooks;
}
