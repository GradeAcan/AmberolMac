# AmberolMac

A native, hopefully minimal-resource audio player for macOS, inspired by the design philosophy of [Amberol](https://github.com/adamjatim/amberol).

## Features

- **Native Stack:** Written in Swift and SwiftUI, powered by `AVFoundation`.
- **No Bullshit:** Lightweight resource footprint (approximately 3.5% CPU and 87–120 MB RAM in observed usage).
- **Dynamic UI:** Blurred background that adapts to the current track's album artwork.
- **macOS Integration:** Support for `MPRemoteCommandCenter`, including Control Center and hardware media keys.
- **QoL Controls:** Playlist drag-and-drop, shuffle, repeat modes (`off`, `all`, `one`), and automatic track progression.
- **Universal Binary:** Native support for both Apple Silicon (`arm64`) and Intel (`x86_64`) Macs.

## Building from Source

No Xcode or paid Apple Developer account required.

The project uses Apple's Swift compiler and command-line tools directly. Build automation is provided through `build.sh`.

```bash
git clone https://github.com/GradeAcan/AmberolMac.git
cd AmberolMac
./build.sh
```

The resulting application bundle will be available as `AmberolMac.app`.

### Releases

Prebuilt application bundles are available in the [Releases](https://github.com/GradeAcan/AmberolMac/releases) section.

Releases are distributed as ZIP archives.

## Troubleshooting

### Gatekeeper / Quarantine

Locally built, ad-hoc signed applications may be blocked by macOS Gatekeeper when downloaded or transferred from another machine.

If you trust the application and have verified its origin, you can remove the quarantine attribute:

```bash
xattr -cr AmberolMac.app
```

This removes quarantine metadata; it does not notarize the application or change its code signature.
