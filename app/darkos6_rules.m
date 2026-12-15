// shared view and string rules used by more than one cluster
// the original repeated these predicates inline in many hooks; keeping one copy
// makes the per-app tables readable and keeps the decisions consistent

#import "darkos6.h"
#import "darkos6_rules.h"
#import <objc/runtime.h>

BOOL dk6_str_contains(const char *haystack, const char *needle)
{
    if (haystack == NULL || needle == NULL)
        return NO;
    if (*needle == '\0')
        return YES;
    return strstr(haystack, needle) != NULL;
}

NSString *dk6_class_name(id object)
{
    if (object == nil)
        return @"";
    const char *name = class_getName([object class]);
    if (name == NULL)
        return @"";
    return [NSString stringWithUTF8String:name];
}

BOOL dk6_is_kind_of(id object, const char *class_name)
{
    if (object == nil || class_name == NULL)
        return NO;
    Class cls = objc_getClass(class_name);
    if (cls == Nil)
        return NO;
    return [object isKindOfClass:cls] ? YES : NO;
}

// walks the superview chain, the original bounded these at a few levels
static BOOL walk_superviews(id object, NSUInteger limit, BOOL (^match)(id))
{
    id current = object;
    NSUInteger depth = 0;

    while (current != nil && depth <= limit) {
        if (match(current))
            return YES;
        current = [current superview];
        depth++;
    }
    return NO;
}

BOOL dk6_view_is_web_browser(id view)
{
    if (view == nil)
        return NO;
    return walk_superviews(view, 6, ^BOOL(id v) {
        NSString *name = dk6_class_name(v);
        return [name rangeOfString:@"UIWebBrowserView"].location != NSNotFound
            || [name rangeOfString:@"UIWebDocumentView"].location != NSNotFound
            || [name rangeOfString:@"AnalogClock"].location != NSNotFound;
    });
}

// navigation containers do not take the cell background
BOOL dk6_view_is_navigation_container(id view)
{
    if (view == nil)
        return NO;
    return walk_superviews(view, 4, ^BOOL(id v) {
        NSString *name = dk6_class_name(v);
        return [name rangeOfString:@"UINavigationTransitionView"].location != NSNotFound
            || [name rangeOfString:@"UILayoutContainerView"].location != NSNotFound;
    });
}

// controls keep their own tint, the original skipped them for table backgrounds
BOOL dk6_view_is_control(id view)
{
    if (view == nil)
        return NO;
    return dk6_is_kind_of(view, "UISwitch")
        || dk6_is_kind_of(view, "UISlider")
        || dk6_is_kind_of(view, "UIPickerView")
        || dk6_is_kind_of(view, "UIDatePicker")
        || dk6_is_kind_of(view, "UISegmentedControl")
        || dk6_is_kind_of(view, "UIActivityIndicatorView");
}

// table headers painted by MediaPlayer live inside TitlesView containers
BOOL dk6_view_is_in_titles_view(id view)
{
    if (view == nil || !darkos6_is_music)
        return NO;
    return walk_superviews(view, 3, ^BOOL(id v) {
        return [dk6_class_name(v) rangeOfString:@"TitlesView"].location != NSNotFound;
    });
}

// music section headers and scaling flips are drawn, not styled
BOOL dk6_view_is_music_drawn_header(id view)
{
    if (view == nil || !darkos6_is_music)
        return NO;
    return walk_superviews(view, 3, ^BOOL(id v) {
        NSString *name = dk6_class_name(v);
        return [name rangeOfString:@"MusicAlbumSectionView"].location != NSNotFound
            || [name rangeOfString:@"MusicScalingFlipView"].location != NSNotFound;
    });
}

// image views inside the music cover flow keep their artwork
BOOL dk6_view_is_music_artwork(id view)
{
    if (view == nil || !darkos6_is_music)
        return NO;
    return walk_superviews(view, 2, ^BOOL(id v) {
        NSString *name = dk6_class_name(v);
        return [name rangeOfString:@"AlbumCover"].location != NSNotFound
            || [name rangeOfString:@"Artwork"].location != NSNotFound
            || [name rangeOfString:@"CoverFlow"].location != NSNotFound
            || [name rangeOfString:@"ReflectionImage"].location != NSNotFound
            || [name rangeOfString:@"PosterImage"].location != NSNotFound;
    });
}

// the settings list paints its own grouped background
BOOL dk6_view_is_prefs_cell(id view)
{
    if (view == nil || !darkos6_is_preferences)
        return NO;
    NSString *name = dk6_class_name(view);
    return [name rangeOfString:@"PSTableCell"].location != NSNotFound
        || [name rangeOfString:@"PSGroupCell"].location != NSNotFound;
}
