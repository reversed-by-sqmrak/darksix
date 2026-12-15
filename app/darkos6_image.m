// shared image darkening for icons and photos
// the original applied one analysis routine to every image it replaced, this is
// that routine ported from the shipped binary

#import "darkos6.h"
#import "darkos6_image.h"
#import <objc/runtime.h>
#import <CoreGraphics/CoreGraphics.h>

#define DK6_MAX_ANALYZED_PIXELS 6553600

static char k_dk6_image_processed_key;
static char k_dk6_image_skipped_key;
static char k_dk6_image_generation_key;
static char k_dk6_image_result_key;

static unsigned g_dk6_image_generation;

// the brightness used as the scaling target, clamped the same way the palette
// brightness is clamped when the palette is built
static int palette_level(void)
{
    CGFloat base = 0.23f - 0.17f * darkos6_intensity();
    int level = (int)((base + 0.055f) * 255.0f + 0.5f);
    if (level <= 18)
        level = 18;
    if (level >= 85)
        level = 85;
    return level;
}

// unpremultiplied rgb of one pixel; returns NO for nearly transparent pixels
static BOOL read_pixel(const unsigned char *pixel, int *red, int *green, int *blue, int *alpha)
{
    int a = pixel[3];
    if (a < 0x1A)
        return NO;

    int r = pixel[0];
    int g = pixel[1];
    int b = pixel[2];
    if (a != 255) {
        r = 255 * r / a;
        g = 255 * g / a;
        b = 255 * b / a;
    }
    if (r >= 255)
        r = 255;
    if (g >= 255)
        g = 255;
    if (b >= 255)
        b = 255;
    *red = r;
    *green = g;
    *blue = b;
    *alpha = a;
    return YES;
}

// the modification passes touch every pixel with any visible alpha
static BOOL read_pixel_loose(const unsigned char *pixel, int *red, int *green, int *blue, int *alpha)
{
    int a = pixel[3];
    if (a < 0x0B)
        return NO;

    int r = pixel[0];
    int g = pixel[1];
    int b = pixel[2];
    if (a != 255) {
        r = 255 * r / a;
        g = 255 * g / a;
        b = 255 * b / a;
    }
    if (r >= 255)
        r = 255;
    if (g >= 255)
        g = 255;
    if (b >= 255)
        b = 255;
    *red = r;
    *green = g;
    *blue = b;
    *alpha = a;
    return YES;
}

static int luma_of(int red, int green, int blue)
{
    return (150 * green + 77 * red + 29 * blue) >> 8;
}

// one analysis pass decides how an image is darkened: a warm icon is only
// tinted, a photo-like image is scaled toward the palette brightness
static void darken_icon_data(unsigned char *data, size_t count, BOOL *changed)
{
    int palette = palette_level();
    int step = count > 0x4000 ? 4 : 1;

    unsigned long long valid = 0;
    unsigned long long luma_sum = 0;
    unsigned long long bright = 0;
    unsigned long long bright_sum = 0;
    unsigned long long red_count = 0;
    unsigned long long mixed = 0;

    for (size_t i = 0; i < count; i += step) {
        const unsigned char *pixel = &data[4 * i];
        int red, green, blue, alpha;
        if (!read_pixel(pixel, &red, &green, &blue, &alpha))
            continue;

        int high = red > green ? (red > blue ? red : blue) : (green > blue ? green : blue);
        int low = red < green ? (red < blue ? red : blue) : (green < blue ? green : blue);
        int spread = high - low;
        int luma = luma_of(red, green, blue);
        BOOL web = darkos6_is_web_apps || darkos6_is_safari;

        valid++;
        luma_sum += luma;
        if (luma > 0x82 && (web || spread < 60)) {
            bright++;
            bright_sum += luma;
        }
        if (red - blue > 27 && red > 75 && red > green + 14 && green >= blue + 6)
            red_count++;
        if (spread < 48 && darkos6_is_music && (luma >> 11) > 0x10)
            mixed++;
    }

    if (valid == 0) {
        *changed = NO;
        return;
    }

    int avg = (int)(luma_sum / valid);
    int avg_bright = bright != 0 ? (int)(bright_sum / bright) : avg;

    if (valid > 4 * bright && 8 * red_count >= valid && darkos6_is_music) {
        int shift = (int)((1.0f - darkos6_intensity()) * 30.0f);
        for (size_t i = 0; i < count; i++) {
            unsigned char *pixel = &data[4 * i];
            if (pixel[3] < 0x10)
                continue;
            pixel[0] = (unsigned char)(((shift + 72) * pixel[0] + 127) / 255);
            pixel[1] = (unsigned char)(((shift + 62) * pixel[1] + 127) / 255);
            pixel[2] = (unsigned char)(((shift + 56) * pixel[2] + 127) / 255);
        }
        *changed = YES;
        return;
    }

    if (10 * bright >= valid || avg >= 89) {
        if (avg_bright > avg)
            avg = avg_bright;
        if (avg <= 135)
            avg = 135;
        int target = 255 * palette / avg;
        if (target >= 205)
            target = 205;
        if (target <= 26)
            target = 26;

        for (size_t i = 0; i < count; i++) {
            unsigned char *pixel = &data[4 * i];
            int red, green, blue, alpha;
            if (!read_pixel_loose(pixel, &red, &green, &blue, &alpha))
                continue;
            if ((darkos6_is_web_apps || darkos6_is_safari) && blue + 12 < red) {
                int gray = 3 * ((29 * blue + 77 * red + 150 * green) >> 8);
                blue = (gray + blue) >> 2;
                green = (gray + green) >> 2;
                red = (gray + red) >> 2;
            }
            int new_red = (red * target + 127) / 255;
            int new_green = (green * target + 127) / 255;
            int new_blue = (blue * target + 127) / 255;
            pixel[0] = (unsigned char)(new_red > alpha ? alpha : new_red);
            pixel[1] = (unsigned char)(new_green > alpha ? alpha : new_green);
            pixel[2] = (unsigned char)(new_blue > alpha ? alpha : new_blue);
        }
        *changed = YES;
        return;
    }

    if (avg_bright >= 136 && mixed != 0 && darkos6_is_music && valid != 0) {
        int level = palette;
        if (level >= 64)
            level = 64;
        int numerator = 255 * level + 5100;

        for (size_t i = 0; i < count; i++) {
            unsigned char *pixel = &data[4 * i];
            int red, green, blue, alpha;
            if (!read_pixel_loose(pixel, &red, &green, &blue, &alpha))
                continue;

            int high = red > green ? (red > blue ? red : blue) : (green > blue ? green : blue);
            int low = red < green ? (red < blue ? red : blue) : (green < blue ? green : blue);
            int luma = luma_of(red, green, blue);
            if (luma < 0x6F || high - low > 54)
                continue;

            int factor = numerator / luma;
            if (factor >= 180)
                factor = 180;
            int new_red = (red * factor + 127) / 255;
            int new_green = (green * factor + 127) / 255;
            int new_blue = (blue * factor + 127) / 255;
            pixel[0] = (unsigned char)(new_red > alpha ? alpha : new_red);
            pixel[1] = (unsigned char)(new_green > alpha ? alpha : new_green);
            pixel[2] = (unsigned char)(new_blue > alpha ? alpha : new_blue);
        }
        *changed = YES;
        return;
    }

    if (darkos6_is_web_apps) {
        BOOL enough = (40 * red_count >= valid) || (40 * bright >= valid);
        if (!enough && avg < 56) {
            *changed = NO;
            return;
        }
        int level = palette;
        if (level >= 72)
            level = 72;
        int gain = level + 8;
        for (size_t i = 0; i < count; i++) {
            unsigned char *pixel = &data[4 * i];
            int red, green, blue, alpha;
            if (!read_pixel_loose(pixel, &red, &green, &blue, &alpha))
                continue;

            int luma = luma_of(red, green, blue);
            if (blue + 12 < red) {
                green = (green + 4 * luma) / 5;
                blue = (blue + 4 * luma) / 5;
                red = (red + 4 * luma) / 5;
            }
            int new_red = luma > 0x2A ? (red * gain + 127) / 255 : (32 * (5 * red)) / 255;
            int new_green = luma > 0x2A ? (green * gain + 127) / 255 : (160 * green) / 255;
            int new_blue = luma > 0x2A ? (blue * gain + 127) / 255 : (32 * (5 * blue)) / 255;
            pixel[0] = (unsigned char)(new_red > alpha ? alpha : new_red);
            pixel[1] = (unsigned char)(new_green > alpha ? alpha : new_green);
            pixel[2] = (unsigned char)(new_blue > alpha ? alpha : new_blue);
        }
        *changed = YES;
        return;
    }

    *changed = NO;
}

UIImage *dk6_darken_image(UIImage *image, BOOL resizable, size_t max_pixels)
{
    if (image == nil)
        return nil;

    if (objc_getAssociatedObject(image, &k_dk6_image_processed_key) != nil
        || objc_getAssociatedObject(image, &k_dk6_image_skipped_key) != nil)
        return image;

    NSNumber *generation = objc_getAssociatedObject(image, &k_dk6_image_generation_key);
    id cached = objc_getAssociatedObject(image, &k_dk6_image_result_key);
    if (generation != nil && cached != nil
        && [generation unsignedIntegerValue] == g_dk6_image_generation) {
        if ([cached isKindOfClass:[UIImage class]])
            return (UIImage *)cached;
        return image;
    }

    CGImageRef source = [image CGImage];
    size_t width = source != NULL ? CGImageGetWidth(source) : 0;
    size_t height = source != NULL ? CGImageGetHeight(source) : 0;
    size_t count = width * height;

    if (count == 0 || (max_pixels != 0 && count > max_pixels)) {
        objc_setAssociatedObject(image, &k_dk6_image_result_key, [NSNull null],
                                 OBJC_ASSOCIATION_RETAIN);
        objc_setAssociatedObject(image, &k_dk6_image_generation_key,
                                 [NSNumber numberWithUnsignedInteger:g_dk6_image_generation],
                                 OBJC_ASSOCIATION_RETAIN);
        return image;
    }

    unsigned char *data = calloc(count, 4);
    if (data == NULL)
        return image;

    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(data, width, height, 8, width * 4, space, 1);
    CGColorSpaceRelease(space);
    if (context == NULL) {
        free(data);
        return image;
    }

    CGContextDrawImage(context, CGRectMake(0, 0, width, height), source);

    BOOL changed = NO;
    darken_icon_data(data, count, &changed);

    CGImageRef result_image = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    free(data);

    UIImage *result = nil;
    if (changed && result_image != NULL) {
        result = [UIImage imageWithCGImage:result_image
                                    scale:[image scale]
                              orientation:[image imageOrientation]];
        CGImageRelease(result_image);
    }

    if (result != nil && resizable) {
        UIEdgeInsets insets = [image capInsets];
        if (insets.top != 0 || insets.left != 0 || insets.bottom != 0 || insets.right != 0) {
            if ([result respondsToSelector:@selector(resizableImageWithCapInsets:resizingMode:)])
                result = [result resizableImageWithCapInsets:insets resizingMode:[image resizingMode]];
            else
                result = [result resizableImageWithCapInsets:insets];
        } else {
            NSInteger left = [image leftCapWidth];
            NSInteger top = [image topCapHeight];
            if (left > 0 || top >= 1)
                result = [result stretchableImageWithLeftCapWidth:left topCapHeight:top];
        }
    }

    if (result != nil) {
        objc_setAssociatedObject(image, &k_dk6_image_processed_key, [NSNumber numberWithBool:YES],
                                 OBJC_ASSOCIATION_RETAIN);
        objc_setAssociatedObject(image, &k_dk6_image_result_key, result, OBJC_ASSOCIATION_RETAIN);
    } else {
        objc_setAssociatedObject(image, &k_dk6_image_result_key, [NSNull null],
                                 OBJC_ASSOCIATION_RETAIN);
    }
    objc_setAssociatedObject(image, &k_dk6_image_generation_key,
                             [NSNumber numberWithUnsignedInteger:g_dk6_image_generation],
                             OBJC_ASSOCIATION_RETAIN);

    return result != nil ? result : image;
}

// the settings generation changes the palette, cached images must be rebuilt
void dk6_image_generation_bump(void)
{
    g_dk6_image_generation++;
}

size_t dk6_image_max_analysis_pixels(void)
{
    return DK6_MAX_ANALYZED_PIXELS;
}
