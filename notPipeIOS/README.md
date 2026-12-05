# notPipe for iOS 3 — native Objective-C port

This is a native iOS rewrite targetting iPhone OS 3.0+ and 32-bit ARMv6/ARMv7 devices. It is built separately from the original Android Gradle project.

## Implemented in this initial native port

- Popular video feed and video search via multiple configured API providers.
- Invidious, Piped, TypeType and YtAPILegacy search/metadata endpoints.
- yt2009 stream endpoint selection, as well as legacy MPEG-4 and H.263 endpoint selection where supported by the configured server.
- Video details, related videos, comments and channel video listing.
- 360p, 480p, 720p and 1080p quality selection, limited by each API instance and available source streams.
- Refreshing and saving the upstream instance directory.
- Native UIKit screens and playback through the iOS system media player.

## Features not yet ported

This is not yet a feature-for-feature replacement for every part of the Android app. The following Android features still need dedicated iOS implementation and testing:

- Account sign-in and account persistence.
- Subscription feeds, subscription management and watch history.
- Likes/dislikes and watch progress reporting.
- Video download manager, progress UI, storage/cache management.
- Search suggestions and automatic instance refresh scheduling.
- Shorts filtering, advanced per-instance management and tablet-specific layout.
- Full fallback/conversion behavior for every provider and every codec.

The upstream README also lists playlists and local subscription accounts as TODO items.

## Build target

- Minimum OS: iPhone OS 3.0
- SDK: iPhoneOS 3.1.3
- Architectures: ARMv6 + ARMv7 (32-bit universal)
- UI: UIKit
- Memory management: manual reference counting (no ARC)
- Package: unsigned IPA

## Build with GitHub Actions

The workflow `.github/workflows/build-notpipe-ios3.yml` builds the `main` branch. It uses the same pinned legacy build setup as the Tap! project: macOS 15, Xcode 16.4, Theos, and the iPhoneOS 3.1.3 SDK. On success it uploads an artifact named `notPipe-iOS3-ARMv6-ARMv7-unsigned-IPA`.

## Local build

Install Theos, ldid, zip/unzip and the iPhoneOS 3.1.3 SDK. From this directory:

    export THEOS="$HOME/theos"
    sh ./build_ipa.sh

The build script verifies the IPA archive, app bundle, Info.plist, minimum OS version and both Mach-O architecture slices when lipo is available.

## Attribution and license

Based on the feature set and API behavior of gohoski/notPipe: https://github.com/gohoski/notPipe

The upstream application is licensed under WTFPL v2. This iOS implementation is a clean Objective-C rewrite; it does not include upstream Android Java source or the separately MIT-licensed NNJSON library. The port contains its own small JSON parser. The upstream project author asks that attribution be included when desired.
