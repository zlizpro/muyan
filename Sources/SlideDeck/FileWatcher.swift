import Foundation
#if canImport(FSEventsShim)
import FSEventsShim
#endif

/// Directory-level FSEvents watcher. Editors save via temp-file + rename,
/// so the watch root is the *directory* (file-level watchers miss those).
///
/// One active watcher per process (the C trampoline holds a static slot).
/// All mutable state is main-queue-confined; `@unchecked Sendable` lets
/// the dispatch trampolines pass the instance across `@Sendable` closures
/// without fighting the compiler about the confinement.
final class FileWatcher: @unchecked Sendable {
    private var streamId: UnsafeMutableRawPointer?
    private var pending: DispatchWorkItem?
    private let onEvent: @MainActor () -> Void

    @MainActor
    init(onEvent: @escaping @MainActor () -> Void) {
        self.onEvent = onEvent
    }

    deinit {
        stopStream()
    }

    @MainActor
    func watch(dir: String) {
        stop()
        #if canImport(FSEventsShim)
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        guard let id = fsevents_create(dir, FileWatcher.cCallback, ptr) else { return }
        streamId = id
        #endif
    }

    @MainActor
    func stop() {
        stopStream()
    }

    private func stopStream() {
        #if canImport(FSEventsShim)
        if let id = streamId {
            fsevents_cancel(id)
            streamId = nil
        }
        #endif
    }

    /// C callback (function pointer: zero captures). Hops to main and
    /// debounces bursts to 300ms.
    private static let cCallback: FSEventsCallback = { userData, _, num in
        guard let userData else { return }
        let watcher = Unmanaged<FileWatcher>.fromOpaque(userData).takeUnretainedValue()
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                watcher.scheduleFire()
            }
        }
    }

    @MainActor
    private func scheduleFire() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            MainActor.assumeIsolated {
                self.pending = nil
                self.onEvent()
            }
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }
}
