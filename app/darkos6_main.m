// entry point: resolve the process, load settings, install every hook table
// the original resolved identity once and never re-checked it afterwards

#import "darkos6.h"
#import "darkos6_hooks.h"
#import <notify.h>
#import <dlfcn.h>
#import <unistd.h>
#import <signal.h>

static dispatch_source_t g_schedule_timer;
// the last schedule verdict, the original kept it per process
static BOOL g_last_schedule;

// walks the windows and re-applies the theme; the original guarded re-entry
void darkos6_refresh_windows(void);

static void refresh_after_settings_change(void)
{
    g_last_schedule = darkos6_schedule_is_active();
    darkos6_refresh_windows();
}

// a schedule boundary resprings springboard instead of repainting in place
static void schedule_tick(void)
{
    darkos6_settings_load();
    BOOL active = darkos6_schedule_is_active();

    if (darkos6_globally_enabled() && darkos6_auto_mode() == DarkOS6AutoModeSchedule) {
        if (active != g_last_schedule) {
            g_last_schedule = active;
            kill(getpid(), SIGKILL);
        }
    } else {
        g_last_schedule = active;
    }
}

static void start_schedule_timer(void)
{
    if (g_schedule_timer != NULL)
        return;

    g_schedule_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    if (g_schedule_timer == NULL)
        return;

    dispatch_source_set_timer(g_schedule_timer, dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC),
                              15 * NSEC_PER_SEC, (uint64_t)(2.0 * NSEC_PER_SEC));
    dispatch_source_set_event_handler(g_schedule_timer, ^{
        NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
        schedule_tick();
        [pool drain];
    });
    dispatch_resume(g_schedule_timer);
}

__attribute__((constructor)) static void darkos6_init(void)
{
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];

    if (!darkos6_process_detect()) {
        [pool drain];
        return;
    }

    darkos6_settings_load();
    g_last_schedule = darkos6_schedule_is_active();
    darkos6_settings_set_refresh_handler(refresh_after_settings_change);
    darkos6_settings_install_observers();

    // the per-app tables only resolve their classes after the framework is loaded
    if (darkos6_is_photos || darkos6_is_camera || NSClassFromString(@"PLAlbumView") != nil) {
        dlopen("/System/Library/PrivateFrameworks/PhotoLibrary.framework/PhotoLibrary", RTLD_LAZY);
        dlopen("/System/Library/PrivateFrameworks/PhotoLibraryServices.framework/PhotoLibraryServices", RTLD_LAZY);
    }
    if (darkos6_is_calendar)
        dlopen("/System/Library/Frameworks/EventKitUI.framework/EventKitUI", RTLD_LAZY);
    if (darkos6_is_music) {
        dlopen("/System/Library/PrivateFrameworks/iPodUI.framework/iPodUI", RTLD_LAZY);
        dlopen("/System/Library/Frameworks/MediaPlayer.framework/MediaPlayer", RTLD_LAZY);
        dlopen("/System/Library/PrivateFrameworks/iTunesStoreUI.framework/iTunesStoreUI", RTLD_LAZY);
    }

    dk6_hooks_install();
    dk6_graphics_install();

    // the schedule timer only ever ran in springboard
    if (darkos6_is_springboard)
        start_schedule_timer();

    [pool drain];
}
