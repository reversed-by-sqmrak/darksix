/* the vendored substrate.h points at a CydiaSubstrate directory the theos
   snapshot does not ship, these are the two entry points this tweak uses */

#ifndef DK6_SUBSTRATE_H
#define DK6_SUBSTRATE_H

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

#ifdef __cplusplus
extern "C" {
#endif

/* replaces a method implementation and hands back the previous one */
void MSHookMessageEx(Class cls, SEL name, IMP imp, IMP *result);

/* replaces a C function pointer, used for the CoreGraphics setters */
void MSHookFunction(void *symbol, void *hook, void **result);

#ifdef __cplusplus
}
#endif

#endif
