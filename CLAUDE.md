# SwipeShot

Independent macOS 15.2+ accessory app. Build from this directory with `make`. Usage, permissions and uninstall are in [README.md](README.md).

- `Sources/Main.m` owns the menu, permission request, SMAppService login item and wake reconnect. Only register automatically on first launch. A new installation can report either notRegistered or notFound. The settings section toggles ShutterSoundEnabled in NSUserDefaults (default on). Start feedback only on successful copy.
- `Sources/Main.m` also owns DoubleTapPasteEnabled (default on). Require CGPreflightPostEventAccess before posting one Command-V pair. Paste never reads the clipboard. The global pause stops both gestures.
- `Sources/Trackpad.c` loads MultitouchSupport dynamically. Its frame callback keeps separate gesture state per device and dispatches recognized gestures to the main queue.
- `Sources/Swipe.h` describes the private 96-byte contact layout. `Sources/Swipe.c` emits a screenshot for a downward swipe, or paste for two nearby three-finger taps with a 25–360 ms gap. Complete gestures on lift and consume each tap at most once.
- `Sources/Capture.m` excludes our own windows, captures the main display with SCCaptureResolutionBest and sizes the frame in pixels using pointPixelScale. Preserve PNG density without resampling. Return the captured CGImage to the main queue only for the duration of the callback after copying.
- `Sources/ShotPreview.m` uses a nonactivating click-through panel. Flash and shrink with QuartzCore unless Reduce Motion is enabled. Hold the thumbnail for three seconds. Dismiss it before a new capture and ignore stale fade completions.
- Run `make test check-trackpad all` on a Mac with a trackpad. Tests use a private pasteboard. Real screenshots require screen recording permission, and posting Command-V requires Accessibility permission.
