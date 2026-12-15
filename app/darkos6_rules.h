/* shared view and string rules, used by several hook clusters */

#ifndef DARKOS6_RULES_H
#define DARKOS6_RULES_H

#include <stdbool.h>

#ifdef __OBJC__
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

BOOL dk6_str_contains(const char *haystack, const char *needle);
NSString *dk6_class_name(id object);
BOOL dk6_is_kind_of(id object, const char *class_name);
BOOL dk6_view_is_web_browser(id view);
BOOL dk6_view_is_navigation_container(id view);
BOOL dk6_view_is_control(id view);
BOOL dk6_view_is_in_titles_view(id view);
BOOL dk6_view_is_music_drawn_header(id view);
BOOL dk6_view_is_music_artwork(id view);
BOOL dk6_view_is_prefs_cell(id view);
#endif

#endif
