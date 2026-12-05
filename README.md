# notPipe for iOS 3

Native Objective-C port of [gohoski/notPipe](https://github.com/gohoski/notPipe), targeting iPhone OS 3.0+ and 32-bit ARMv6/ARMv7 devices.

The application source, Theos build configuration, unsigned IPA validation script, and GitHub Actions workflow live in [notPipeIOS](notPipeIOS/).

The initial port covers popular videos, search, video details, related videos, comments, channel videos, API instance refresh, and system-player playback. It is an initial compatibility port, not feature parity with the Android application; see [port status](notPipeIOS/README.md).

The build uses Theos and the iPhoneOS 3.1.3 SDK. GitHub Actions produces an unsigned ARMv6/ARMv7 IPA artifact.
