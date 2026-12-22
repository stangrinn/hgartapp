# HGARt

HGARt is an iOS application that uses augmented reality to overlay videos and 3d animations on real-world art objects and places. 
The app recognizes predefined image targets and plays corresponding videos on top of them, creating an immersive AR experience.

The interface follows the iOS light or dark appearance. Camera overlays stay dark for contrast in both modes.

## Local Xcode build

Open `HGArt.xcodeproj`, select the shared `HGArt` scheme and an iPhone simulator, then build with Cmd+B. The project currently includes the main app and test targets only; App Clip source files are retained but are not attached to an Xcode target.

## iOS streaming

Videos use `AVURLAsset`, `AVQueuePlayer`, and `AVPlayerLooper`. The first use starts streaming immediately; once playback begins, the app downloads the full MP4 in parallel to `Caches/ARVideos`. Later plays use that local copy when it is available. The cache is purgeable by iOS, so playback falls back to streaming if the file is missing. The player uses a short forward-buffer preference and AVFoundation's automatic stall handling. Buffering and connection failures are shown on the artwork; no download percentage is fabricated.

Only the scene manager may start playback, after checking current image tracking and whether the experience is active. Resigning active or leaving the screen pauses playback and removes queued stream items to stop background buffering. After returning, fresh tracking recreates the loop from the local copy when cached, otherwise from the remote source. A stream already in progress is not interrupted when its download finishes. Reference-image loading/cache behavior is unchanged. Video playback requires connectivity when no cached copy is available.

With Autoplay sound off, each different artwork starts muted and its sound can be toggled manually; reacquiring the same artwork retains its sound choice. With Autoplay sound on, artwork sound is enabled and the dimmed sound controls explain how to restore manual control.

Swipe down on the recording bar to hide the camera interface; swipe up from the bottom of the screen to restore it. Playback and recording continue while the interface is hidden.

The bundled config contains 36 AR targets: all 34 works listed by the dev Shop API, plus The Fool and The Empress from the existing static assets. Tarot target reference images use verified site target assets; other works use their dev product images. Fallback videos use dev mobile-video assets. Admin-selected video overrides require each product's AR ID to match its target ID.

When an artwork is active, Info opens its artwork sheet; swipe up to expand it or down to dismiss it. Expanding pauses the current video; closing resumes it only if it was playing before expansion. A manually paused video stays paused. A different target resets the pause and starts its video. The sheet can save the artwork video to Photos, share the video file, open the website or product page, and show the product description from the Shop API. A new active target updates the open sheet. Without an active artwork, Info keeps the general app menu.

The filled Save star records a successful save locally per artwork and prevents duplicate saves. This status persists across app launches but cannot detect videos previously saved before this feature, deletion in Photos, or app reinstall; the app requests add-only Photos access, not library read access.

The 34 catalog targets have explicit dev `productUrl` values; the unused The Fool and The Empress targets have none. Product-page actions are disabled when a URL is absent; video sharing does not require a product URL. Release builds may load an older remote config; missing product URLs are filled from the bundled config by target ID, but the remote config still determines which targets are available. Update and verify that remote config separately before relying on all 34 artworks in a release build. Product URLs currently point to dev and must be reviewed before App Store release.

Validation: build the `HGArt` scheme for an iPhone and run its tests in an iOS Simulator. On-device acceptance must still check recognition, initial/repeated buffering on a slow connection, looping, stream errors, sound controls, losing/reacquiring an artwork, and background/foreground transitions. A late preparation or old tracking callback must never start an invisible/backgrounded video.

The Android app is maintained separately in the neighboring `../Android` Git repository.

## Features

- **Image Recognition**: Detects predefined target images from a configuration file
- **Video Overlay**: Places and plays videos directly on top of recognized targets
- **Real-time Tracking**: Videos follow the tracked images as they move in 3D space
- **UI Controls**: Toggle mute/unmute for video playback
- **Target Scanner**: Visual guide to help users find and scan targets

## Architecture

The application follows a modular architecture with specialized managers for different responsibilities:

- **ARSessionManager**: Handles AR session configuration, image target loading, and tracking setup
- **ARSceneManager**: Manages AR scene elements, node creation, and scene graph updates
- **VideoOverlayManager**: Creates and manages video overlays on detected targets
- **RecordingManager**: Handles screen recording functionality
- **PlayerObserver**: Observes player state changes using KVO

## Technical Details

- **Frameworks**: ARKit, SceneKit, AVFoundation, SpriteKit, ReplayKit
- **Minimum iOS Version**: 15.0
- **Target Devices**: iPhone (ARKit-compatible)
- **Swift Version**: 5.5+

## Setup and Configuration

### Target Configuration

```json
{
  "targets": [
    {
      "id": "target-1",
      "name": "target1",
      "imageUrl": "https://example.com/target1.jpg",
      "videoUrl": "https://example.com/video1.mp4",
      "physicalWidth": 0.1,
      "videoRevision": "1",
      "productUrl": "https://example.com/product/target1",
      "enabled": true
    }
  ]
}
```

Each target has:
- A stable unique `id` (older configs without it use `name` as the ID)
- A display `name`
- URL to the reference image
- URL to the video that will be played when the target is recognized
- Physical width in meters of the reference image
- Optional `videoRevision`, which should change when video content is replaced at the same URL to invalidate its cached copy
- Optional HTTPS `productUrl` for artwork sharing, product pages, and the Shop API description
- Optional `enabled` flag, defaulting to `true`; disabled targets are not loaded

### Usage

1. Point the device camera at a recognized target image
2. The app will display a scanning overlay to help with alignment
3. Once recognized, the video will play directly on top of the target
4. Use on-screen controls to manage playback

## Project Structure

```
HGARtApp/
├── AppDelegate.swift
├── ViewController.swift
├── Managers/
│   ├── ARSceneManager.swift
│   ├── ARSessionManager.swift
│   ├── ARVideoOverlayManager.swift
│   ├── RecordingManager.swift
│   └── VideoManager.swift
├── Helpers/
│   ├── PlayerObserver.swift
│   └── TargetScannerOverlay.swift
├── Models/
│   └── ARTarget.swift
├── UI/
│   ├── Assets/
│   │   └── Loader.mp4
│   └── Components/
│       ├── PaddedLabelText.swift
│       └── ToggleIconButton.swift
├── Resources/
│   └── ar-config.json
└── Info.plist

HGARtAppClip/
├── AppDelegate.swift
├── Info.plist
└── Assets.xcassets/

Tests/
├── HGARtTests.swift
├── Managers/
│   ├── ARSceneManagerTests.swift
│   ├── ARSessionManagerTests.swift
│   ├── VideoManagerTests.swift
+│   └── VideoOverlayManagerTests.swift
├── Helpers/
│   ├── PlayerObserverTests.swift
│   └── TargetScannerOverlayTests.swift
└── UI/
  └── Components/
    └── ToggleIconButtonTests.swift
```

## Testing

The project includes comprehensive unit tests for all major components. Tests are organized to mirror the structure of the main application:

```
HGARtTests/
├── Managers/
│   ├── ARSceneManagerTests.swift
│   ├── ARSessionManagerTests.swift
│   ├── VideoManagerTests.swift
│   └── VideoOverlayManagerTests.swift
├── Helpers/
│   ├── PlayerObserverTests.swift
│   └── TargetScannerOverlayTests.swift
└── UI/
    └── Components/
        └── ToggleIconButtonTests.swift
```

## Requirements

- Xcode 14.0+
- iOS 15.0+
- Swift 5.5+
- Device with ARKit support
 - iPhone with ARKit support

## License

Copyright © 2025 HGARt. All rights reserved. 