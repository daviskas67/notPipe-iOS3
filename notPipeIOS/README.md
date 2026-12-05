# notPipe for iOS 3

A native Objective-C port of [gohoski/notPipe](https://github.com/gohoski/notPipe), targeting iPhone OS 3.0+ and 32-bit ARMv6/ARMv7 devices.

This is a native UIKit application, not an Android APK wrapped in a web view. The interface follows the original app's dark palette, cyan accents, three bottom tabs, thumbnail-first video cards, video detail layout, channel pages, and settings sections. Original notPipe artwork and icon resources are included.

## Implemented

- Home, Subscriptions, and You tabs.
- Popular feed using the original rotating Hype playlist endpoints.
- Video search across Invidious, Piped, TypeType, and YtAPILegacy.
- Original provider-specific response parsing and daily instance-directory refresh.
- Thumbnail and channel-avatar loading with a small in-memory image cache.
- Video detail metadata, related videos, comments, and channel navigation.
- 360p/480p/720p/1080p playback selection where the selected provider supports it.
- TypeType SABR downloader-job stream resolution.
- yt2009 legacy stream and MPEG-4 Visual / H.263 conversion URLs.
- yt2009 device login, subscription feed, subscribed-channel strip, watch history, likes/dislikes, and subscribe/unsubscribe requests.
- Downloading the resolved stream to the app's Documents directory.
- Settings for preferred quality, instance refresh, and project information.

## Not yet feature-complete

This port is substantially broader than the first test build, but it is not yet a line-for-line feature match for the Android application. Still missing or simplified: full server-list editing and scheduling, live search suggestions, the personalized recommendations feed, Shorts filtering controls, complete channel sorting/pagination and tablet-specific layout, watch-time reporting, robust resume/progress UI for downloads, playlists, and audio-only downloads.

The original Android app has more mature handling of provider failover and playback conversions. The native port retries available providers for data requests, but edge cases still need testing against live instances.

## Compatibility notes

- Minimum OS target: iPhone OS 3.0.
- SDK: iPhoneOS 3.1.3.
- Architectures: ARMv6 + ARMv7.
- Manual reference counting; no ARC.
- Package: unsigned IPA.
- The device's old TLS stack may not connect to every modern HTTPS instance. Prefer reachable HTTP-compatible instances from the notPipe instance directory where available.

## Build with GitHub Actions

Push to main or run the Build notPipe iOS 3 IPA workflow manually. It uses Theos and the iPhoneOS 3.1.3 SDK, builds both ARM slices, validates the application bundle, and uploads an unsigned IPA artifact named notPipe-iOS3-ARMv6-ARMv7-unsigned-IPA.

## Local build

Install Theos, ldid, zip/unzip and the iPhoneOS 3.1.3 SDK, then run:

    export THEOS="$HOME/theos"
    cd notPipeIOS
    sh ./build_ipa.sh

The build script verifies the IPA archive, app executable, Info.plist, minimum OS version, and both Mach-O architecture slices when lipo is available.

## Attribution and license

Based on the feature set, user interface, and API behavior of gohoski/notPipe. The original Android project is licensed under WTFPL v2. See [UPSTREAM-LICENSE.txt](UPSTREAM-LICENSE.txt).
