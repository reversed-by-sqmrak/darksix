/* shared image darkening, ported from the shipped binary */

#ifndef DARKOS6_IMAGE_H
#define DARKOS6_IMAGE_H

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

/* returns the input image when it is already dark, cannot be converted or
   exceeds max_pixels; max_pixels 0 means no cap */
UIImage *dk6_darken_image(UIImage *image, BOOL resizable, size_t max_pixels);

void dk6_image_generation_bump(void);
size_t dk6_image_max_analysis_pixels(void);

#endif
