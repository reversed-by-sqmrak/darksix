/* shared theming engine, called from several hook clusters */

#ifndef DARKOS6_ENGINE_H
#define DARKOS6_ENGINE_H

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

/* nil when the surface already reads as dark */
UIColor *dk6_adapted_color(UIColor *color);
BOOL dk6_color_is_light(UIColor *color);
UIImage *dk6_darkened_image(UIImage *image, CGFloat amount);

BOOL dk6_is_folder_or_newsstand(id view);
void dk6_theme_icon_image_view(id image_view);
void dk6_theme_icon_view(id view);
void dk6_hide_icon_labels(id view);

void dk6_apply_theme_to_window(UIWindow *window);
void darkos6_refresh_windows(void);

#endif
