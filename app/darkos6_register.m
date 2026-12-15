// hook installation, matching where the original installed each cluster
// springboard gets the icon tables only; every other process gets the generic
// UIKit tables and then its own subsystem tables. the graphics hooks are
// installed separately by dk6_graphics_install

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_substrate.h"

typedef const dk6_hook_t *(*dk6_table_fn)(size_t *count);

static void install_table(dk6_table_fn table)
{
    size_t count = 0;
    const dk6_hook_t *hooks = table(&count);

    for (size_t i = 0; i < count; i++) {
        const dk6_hook_t *hook = &hooks[i];
        Class cls = objc_getClass(hook->cls);
        if (cls == Nil)
            continue;
        MSHookMessageEx(cls, sel_registerName(hook->sel), hook->imp, hook->orig);
    }
}

static BOOL photos_available(void)
{
    if (darkos6_is_photos || darkos6_is_camera)
        return YES;
    return NSClassFromString(@"PLAlbumView") != nil;
}

void dk6_hooks_install(void)
{
    if (darkos6_is_springboard) {
        install_table(dk6_springboard_hooks);
        return;
    }

    install_table(dk6_text_hooks);
    install_table(dk6_window_hooks);
    install_table(dk6_web_hooks);
    install_table(dk6_cells_hooks);
    install_table(dk6_bars_hooks);
    install_table(dk6_controllers_hooks);

    if (darkos6_is_preferences)
        install_table(dk6_prefs_hooks);
    if (photos_available())
        install_table(dk6_photos_hooks);
    if (darkos6_is_calendar)
        install_table(dk6_calendar_hooks);
    if (darkos6_is_music) {
        install_table(dk6_music_hooks);
        install_table(dk6_calayer_hooks);
    }
}
