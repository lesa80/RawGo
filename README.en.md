<p align="center"><img src="assets/RawGo.png" width="112" alt="RawGo"></p>

# RawGo

[Русский](README.md) · **English** · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md) · [Српски](README.sr.md) · [简体中文](README.zh-Hans.md)

**RawGo is a fast, lightweight photo viewer for macOS.**

Browse photos in a grid, in rows, in a horizontal filmstrip or one at a time. Pick your best shots and edit them in the Adobe Camera Raw plug-in without installing Adobe Photoshop.

**[Download RawGo (DMG)](https://github.com/lesa80/RawGo/releases/latest/download/RawGo.dmg)** · [Release notes](https://github.com/lesa80/RawGo/releases/latest)

**macOS 13+ · Apple silicon · Objective-C / Objective-C++ · AppKit**

![Gallery](docs/screenshots/gallery.jpg)

## Features

- Choose rows, a horizontal filmstrip or a grid. Each layout remembers its zoom level.
- Group files with the same base name in the same folder. Switch between formats without changing their order.
- Mark favorites, filter by EXIF and check the RGB histogram. Hover over the compact EXIF panel for details.
- Use Finder or drop files into the compact window to open them directly in Camera Raw. Choose from eight languages and light, dark or system appearance.

![Single photo](docs/screenshots/viewer.jpg)

### Auto-fill

Open a photo and click the diagonal arrows next to the zoom control in the bottom toolbar. When the photo and viewing area have similar aspect ratios, RawGo fills the view without distortion, cropping up to 8% from each of two opposite edges. Otherwise, the entire photo stays visible. Auto-fill is off by default. RawGo remembers your choice between sessions.

![Auto-fill](docs/screenshots/auto-fill.png)

[View another photo without the EXIF panel](docs/screenshots/river.jpg)

## Quick start

1. Build the app below or open the DMG and drag RawGo to Applications.
2. Drop a folder into the gallery or click + in the sidebar. Click a photo to view it.
3. Press and hold a thumbnail or ⌘-click to select multiple photos. Press ⌘Return to open the selection in Camera Raw. Finish the current session before starting another.

![Horizontal filmstrip](docs/screenshots/filmstrip.jpg)

Finder’s Services menu lets you choose RawGo or Camera Raw. Dropping a folder onto the app icon opens the gallery. Dropping individual photos opens the editor.

| Action | Shortcut |
| --- | --- |
| Open folder | ⇧⌘O |
| Open in RawGo | ⌥⌘O |
| Open in Camera Raw | ⌘O |
| Previous / next photo | ← / → |
| Switch file version | V |
| Show EXIF | I |
| Toggle favorite | F |
| Settings | ⌘, |

Changes take effect immediately. Click outside the settings panel to close it.

## Adobe Camera Raw

RawGo is independent. The plug-in and Adobe SDK are distributed separately. Install [Adobe Camera Raw](https://www.adobe.com/go/acr_installer_mac) for editing. RawGo checks the plug-in signature before loading it.

The experimental integration was tested with Camera Raw 19.0 (2794) and the Photoshop 26 API profile. Other versions may behave differently. The editor runs in the app process, so a plug-in crash can close RawGo.

A quick RAW preview appears first. When available, Camera Raw renders a JPEG with saved edits in the background. The quick preview stays visible if rendering fails. HDR and soft proofing may differ from the editor.

## Build

Install Xcode Command Line Tools and Git. Run these commands from the project root.

```sh
./build.sh
open RawGo.app
```

The first build downloads the pinned [Photoshop C++ SDK](https://github.com/AdobeDocs/photoshop-cpp-sdk/tree/7e9aca4353a3d4615e9522f47521bf840fb4388c) into `work/`. For a local copy, point `SDK_DIR` at `pluginsdk/photoshopapi`.

Install [uv](https://docs.astral.sh/uv/) and run `./package.sh` to build and verify the DMG in `dist/`. The app is signed ad hoc and has not been notarized by Apple.

[Notarization checklist (Russian)](docs/NOTARIZATION.md)

## Tests

Run in a graphical macOS session. The first command checks versions, languages, Finder, the preview queue and the plug-in if installed. For the remaining tests, supply your own DNG over 1000 pixels on its long side. The last test requires Camera Raw.

```sh
./tests/run.sh
./tests/run.sh /path/to/sample.dng
sh tests/compact.sh /path/to/sample.dng
sh tests/preview.sh /path/to/sample.dng
```

## Local data

Folder paths, favorites and preferences stay on your Mac. Edited JPEG previews are cached in `~/Library/Caches/local.lesa.RawGo/ACR`. Above 1 GiB, older files are removed until about 900 MiB remain. Clear the cache in Settings. RawGo requests HTTP headers from Adobe to check the plug-in version.

RawGo checks GitHub Releases daily. Use the RawGo menu to disable automatic checks or check manually. The DMG downloads only when you request it.

## Project structure

| File | Role |
| --- | --- |
| `RawGo.mm` | Launch, Finder and compact mode |
| `Camera.mm` | Plug-in adapter |
| `Gallery.m`, `GalleryLayout.h`, `Inspector.h` | Gallery, layout and EXIF |
| `EmbeddedPreview.h`, `RawPreview.h` | Previews and cache |
| `Localization/`, `Localization.h` | Translations |
| `tests/`, `packaging/` | Tests and DMG packaging |

## License

RawGo is distributed under the [MIT License](LICENSE).
