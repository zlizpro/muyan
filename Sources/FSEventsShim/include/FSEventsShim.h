#ifndef FSEVENTSSHIM_H
#define FSEVENTSSHIM_H

#ifdef __cplusplus
extern "C" {
#endif

/// C trampoline for FSEventStream: the C callback cannot capture context,
/// so the watcher object is passed as `user_data`.
typedef void (*FSEventsCallback)(void *user_data, const char **paths, int num_paths);

void *fsevents_create(const char *path, FSEventsCallback callback, void *user_data);
void fsevents_cancel(void *id);

#ifdef __cplusplus
}
#endif

#endif /* FSEVENTSSHIM_H */
