// hook registry shared by every cluster file
// one table per subsystem keeps registration in address order and auditable

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

typedef struct {
    const char *cls;
    const char *sel;
    IMP imp;
    IMP *orig;
} dk6_hook_t;

const dk6_hook_t *dk6_springboard_hooks(size_t *count);
const dk6_hook_t *dk6_text_hooks(size_t *count);
const dk6_hook_t *dk6_window_hooks(size_t *count);
const dk6_hook_t *dk6_web_hooks(size_t *count);
const dk6_hook_t *dk6_cells_hooks(size_t *count);
const dk6_hook_t *dk6_bars_hooks(size_t *count);
const dk6_hook_t *dk6_controllers_hooks(size_t *count);
const dk6_hook_t *dk6_prefs_hooks(size_t *count);
const dk6_hook_t *dk6_photos_hooks(size_t *count);
const dk6_hook_t *dk6_calendar_hooks(size_t *count);
const dk6_hook_t *dk6_music_hooks(size_t *count);
const dk6_hook_t *dk6_calayer_hooks(size_t *count);

// installs every cluster table, skipping tables whose process gate is closed
void dk6_hooks_install(void);

// core graphics function hooks, only reachable where the original installed them
void dk6_graphics_install(void);
