import CoreServices
import Foundation
import SimpleTileCore

// Watches the parent directory of the config file via FSEvents so edits
// survive editors that use atomic rename-on-save.
@MainActor
final class ConfigWatcher {
    private var streamRef: FSEventStreamRef?
    private var debounceTimer: Timer?
    private var watchedDir: URL?
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func start(configPath: URL) {
        stop()
        let dir = configPath.deletingLastPathComponent()
        watchedDir = dir

        var ctx = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let stream = FSEventStreamCreate(
            nil,
            { _, info, _, _, _, _ in
                guard let info else { return }
                let watcher = Unmanaged<ConfigWatcher>.fromOpaque(info).takeUnretainedValue()
                MainActor.assumeIsolated { watcher.scheduleDebounce() }
            },
            &ctx,
            [dir.path] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.1,  // 100 ms kernel latency
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagNone)
        )

        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
        FSEventStreamStart(stream)
        streamRef = stream
    }

    func stop() {
        debounceTimer?.invalidate()
        debounceTimer = nil
        if let s = streamRef {
            FSEventStreamStop(s)
            FSEventStreamInvalidate(s)
            FSEventStreamRelease(s)
            streamRef = nil
        }
        watchedDir = nil
    }

    private func scheduleDebounce() {
        debounceTimer?.invalidate()
        // Extra 50 ms on top of FSEvents 100 ms kernel latency = ~150 ms total coalesce.
        debounceTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: false) {
            [weak self] _ in
            MainActor.assumeIsolated { self?.onChange() }
        }
    }
}
