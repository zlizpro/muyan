#include "FSEventsShim.h"
#include <CoreServices/CoreServices.h>
#include <dispatch/dispatch.h>

// SlideDeck's model is one active watcher per app process, so the user
// callback is delivered through a static dispatch slot: FSEvents' C
// callback cannot capture context.
//
// macOS 27 SDK note: the callback's `eventPaths` argument is now `void*`
// (a C array of char* with kFSEventStreamCreateFlagFileEvents, or a
// CFArray with UseCFTypes) — cast at the trampoline.
static FSEventsCallback s_user_callback;
static void *s_user_data;

static void dispatch_trampoline(
    ConstFSEventStreamRef stream,
    void *client_callback_info,
    size_t num_events,
    void *event_paths,
    const FSEventStreamEventFlags *event_flags,
    const FSEventStreamEventId *event_ids)
{
    (void)stream;
    (void)client_callback_info;
    (void)event_flags;
    (void)event_ids;
    if (s_user_callback && s_user_data) {
        size_t n = num_events > 0 ? num_events : 0;
        s_user_callback(s_user_data, (const char **)event_paths, (int)n);
    }
}

void *fsevents_create(const char *path, FSEventsCallback callback, void *user_data)
{
    if (!path || !callback) {
        return NULL;
    }
    s_user_callback = callback;
    s_user_data = user_data;

    FSEventStreamContext context;
    context.version = 0;
    context.info = NULL;
    context.retain = NULL;
    context.release = NULL;
    context.copyDescription = NULL;

    CFStringRef cfPath = CFStringCreateWithCString(NULL, path, kCFStringEncodingUTF8);
    CFArrayRef cfPaths = CFArrayCreate(NULL, (const void **)&cfPath, 1, NULL);
    FSEventStreamRef stream = FSEventStreamCreate(
        NULL,
        dispatch_trampoline,
        &context,
        cfPaths,
        kFSEventStreamEventIdSinceNow,
        0.3,
        kFSEventStreamCreateFlagFileEvents);
    CFRelease(cfPath);
    CFRelease(cfPaths);
    if (!stream) {
        s_user_callback = NULL;
        s_user_data = NULL;
        return NULL;
    }
    // Schedule on the main queue before start (dispatch-based API; the
    // run-loop variant is deprecated as of macOS 13).
    FSEventStreamSetDispatchQueue(stream, dispatch_get_main_queue());
    FSEventStreamStart(stream);
    return (void *)stream;
}

void fsevents_cancel(void *id)
{
    if (id) {
        FSEventStreamRef stream = (FSEventStreamRef)id;
        FSEventStreamStop(stream);
        FSEventStreamInvalidate(stream);
        FSEventStreamRelease(stream);
    }
    s_user_callback = NULL;
    s_user_data = NULL;
}
