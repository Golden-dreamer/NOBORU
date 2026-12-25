<!--img src="/res/logo.png" width="50%" height="50%"><br-->
# Noboru
Application for PlayStation Vita to read manga or comics<br>

This is a fork of [Creckeryop/NOBORU](https://github.com/Creckeryop/NOBORU). Get builds from [this fork's releases](https://github.com/Golden-dreamer/NOBORU/releases). The fork adds a Python-based build pipeline with stable and dev update channels, a WebP-capable engine build (experimental), proxy authentication fixes, dynamic parser filters with searchable tag lists, a Random catalogue mode, a reader page cache, and i18n groundwork for translations. Parsers live in a separate [parser fork](https://github.com/Golden-dreamer/NOBORU-parsers) and are downloaded directly from its `master` branch, so parser updates do not require a new app build. To try native WebP, use a release that lists WebP support, then refresh your catalogs. No private proxy or image conversion service is required. An ordinary network proxy is optional if your connection needs one. The WebP build has been tested on Vita, but intermittent crashes have been reported.
![GitHub All Releases](https://img.shields.io/github/downloads/Creckeryop/NOBORU/total?style=flat-square)
![GitHub](https://img.shields.io/github/license/Creckeryop/NOBORU?style=flat-square)
![GitHub top language](https://img.shields.io/github/languages/top/Creckeryop/NOBORU?style=flat-square)
[![VitaDB](https://img.shields.io/badge/Vita-DB-blue?style=flat-square)](https://vitadb.rinnegatamante.it/#/info/534)
<br>
![Screenshots](/res/screenshots.gif)
## Features
* Browsing dozens of different manga / comics sites
* Build-in self-updater, so you don't need to download new version at VitaDB or GitHub
* Manga / Comics reader
* Manga / Comics downloading
* Vertical orientation in Reader
* Full-Touch support (MultiTouch, Swipes, Double-Tap, etc.)
* Manga / Comics tracking
* Long vertical pages can be decoded in strips, with downscaling when needed. Very large pages may still exceed available memory.
* Local reading and importing from ZIP and CBZ archives
* Multi-language (English, Russian, Spanish, Vietnamese, Italian, French, Turkish, Portuguese (Brazil), Traditional and Simplified Chinese, Romanian, Polish, German, Japanese)
* Offline mode (if you forgot to track manga / comics you downloaded, check history tab, and don't clear cache)
* Advanced search (Filters, Tags, etc.)
* Dynamic parser filters with searchable tag lists, and a Random catalogue mode
* Reader page cache for faster offline reading
* Custom settings for manga / comics (Orientation, Read Direction, Zoom mode)
* A large number of settings that will help you customize the application for yourself

Report catalog issues in the [parser fork](https://github.com/Golden-dreamer/NOBORU-parsers/issues).
## Table of Contents
- [Requirements](#requirements)
- [Data structure](#data-structure)
- [Importing](#importing)
- [Image formats](#image-formats)
- [Backup](#backup)
- [Known issues](#known-issues)
- [FAQ](#faq)
- [Building](#building)
- [ToDo List](#todo)
- [Credits](#credits)
## Requirements
* 50 - 60 MB memory for online reading
* More than 100 MB memory for offline reading (please make sure you have enough memory)
## Data structure
|Path|Description|
|---|---|
|```ux0:data/noboru/cache/```| folder containing cached manga info (also history) |
|```(ux0/uma0):data/noboru/chapters/```| folder containing saved chapters |
|```(ux0/uma0):data/noboru/import/```| folder where you can store files you want to read locally or import to Library (0.35+) |
|```ux0:data/noboru/parsers/```| folder for catalogs |
|```ux0:data/noboru/cusettings/```| folder for manga's custom settings |
|```ux0:data/noboru/save.dat```| library savefile |
|```ux0:data/noboru/c.c```| saved chapters info |
|```ux0:data/noboru/settings.ini```| application settings |

You can just delete `noboru` folder to reset all settings
## Importing
So if you want to add your manga to library, you have four ways:
* You can import folder with images
* You can import folder with folders with images
* You can import folder with (.cbz, .zip) files
* You can import one (.cbz, .zip) file

Also if you want to read .cbz file directly you can just open file in import section<br><br>
<b>Requirements to .cbz or .zip file:</b>
* Image entries are selected by lowercase suffix (`.jpg`, `.jpeg`, `.png`, `.bmp`, or `.gif`). Their contents must be in a supported format.

<b>Requirements to folders:</b>
* No extra (non-image) files

CBR not supported (I'm working to find the way to support RAR archives, some images brakes and I just can't add that on this moment)

## Image formats

| Format | Reader support |
|---|---|
| JPEG (`.jpg`, `.jpeg`), PNG (`.png`), BMP (`.bmp`) | Native decoding |
| GIF (`.gif`) | Native decoding as a still image by default. **Animate GIF (Experimental)** enables playback for eligible pages; animation uses more memory. |
| WebP (`.webp`) | Native decoding for still images in WebP-capable builds. The archive import suffix list is unchanged. |
| AVIF (`.avif`), animated WebP | No native decoder. |

The reader detects the format from the file bytes. A `.jpg` URL can still serve WebP; renaming the file does not convert it.

The engine exposes WebP support to parsers as `ImageFormats.webp`. Parsers supply their own image URLs and request headers. The normal network proxy setting still applies.
Older builds cannot display WebP from catalogs that now serve the original images. Update the app before refreshing those catalogs.
## Backup
If you want to backup, here's what you can backup
|Files|What saves|
|---|---|
|```save.dat```|Library list|
|```settings.ini```|Settings|
|```history.dat + info.txt```|History list|
|```info.txt + cache folders (as many you want)```|Bookmarks + Covers|
|```c.c + chapters folders (as many you want)```|Chapters|
|```cusettings/*.ini```|Custom settings for manga|

*Be careful, if you want to save chapters and don't search this chapter on internet you should backup History list*
## Known issues
<b>Issue</b> After importing archive file, manga / comic shows "Unknown error (Parser's)"<br>
<b>Advice</b> Make sure that archive file you have imported is supported.<br>
## FAQ
- **I've found a bug that ...**
    - Open an [issue in this fork](https://github.com/Golden-dreamer/NOBORU/issues). For a crash, include the build version, what you were doing, and a crash dump if available. Remove any credentials or private URLs before attaching logs or dumps publicly.
- **Catalog is empty / All manga has no chapters / All chapters has no images**
    - Update the app and refresh the catalogs. If the problem persists, open a [catalog issue](https://github.com/Golden-dreamer/NOBORU-parsers/issues) with the catalog, title, chapter, and page.
- **How to open debug console?**
    - DPAD_LEFT + START
- **How to download chapters in background?**
    - There is only one way to download in background, don't press *power* button! Screen will shut by itself
- **Image is loading at the same speed as when downloading from network, is it broken?**
    - It is not broken, if you download chapters at the same time with reading. Image loading and downloading working in the one-thread mode. And your page that you are reading putted in queue, but if first task in queue is active, app can't cancel it not to corrupt data. That's why it is happening. If i will find a way to make it faster, i will make it faster.
- **Reader doesn't load some images**
    - Check the actual [image format](#image-formats), not just the URL suffix. If you report the issue, include the catalog, manga, chapter, page, and any error shown in the debug console.
- **I downloaded app and can't see any catalogs**
    - Go to Catalog tab -> Press Triangle. This will update catalogs list.
- **How to setup proxy?**
    - Leave the proxy disabled unless you need one for connectivity. If you do, enter your own proxy host and choose a supported scheme, for example `socks5h://proxy.example.com`. The proxy only changes how requests reach the site.
- **Application is lagging sometimes, when new manga is appearing**
    - That's a print function problem, all new characters that appear should be cached. In the first launch, app can't load all glyphs because it's a longtime process, so app loads only Latin and Cryllic symbols.
## Building
Execute `build.py` to create working .vpk (requires Python 3):

```sh
python3 build.py --channel stable    # stable channel
python3 build.py --channel dev --dev-version 0.933    # dev channel
```

The script packages `source/` into `noboru-stable.vpk` or `noboru-dev.vpk` and writes a `.sha256` next to it. It does not compile the engine; the native binary is packaged as-is.

The experimental engine is packaged as `source/eboot.bin`. Its WebP source changes are in [`native/webp.patch`](native/webp.patch), against [Creckeryop/lpp-vita `0ab66ae`](https://github.com/Creckeryop/lpp-vita/tree/0ab66aeaa75500acd1b503e772fd4ebcdb4e256b), and require VitaSDK's `libwebp` and `libsharpyuv`. Packaging uses the existing binary; it does not compile the engine. The prototype was cross-built with a newer VitaSDK, so the binary also contains newer dependencies than the previous NOBORU build.

The app downloads catalogs and parsers directly from the [parser fork's `master` branch](https://github.com/Golden-dreamer/NOBORU-parsers); parser-only edits do not require a new VPK.
## TODO
* More languages
* Light novel (ranobe) support
* More parsers
* Stability: fewer crashes, especially with the experimental WebP engine
## Credits
[Rinnegatamante](https://github.com/Rinnegatamante) - [LuaPlayerPlus_Vita](https://github.com/Rinnegatamante/lpp-vita)
<br>[VitaSDK](https://github.com/vitasdk) - vitaSDK
<br>[xerpi](https://github.com/xerpi) - [libvita2d](https://github.com/xerpi/libvita2d)
<br>[theFloW](https://github.com/theOfficialFlow) - [VitaShell](https://github.com/TheOfficialFloW/VitaShell) for some functions
<br>[SamuEDL](https://github.com/SamuEDL) - Spanish translation
<br>[nguyenmao2101](https://github.com/nguyenmao2101) - Vietnamese translation
<br>[theheroGAC](https://github.com/theheroGAC) - Italian translation
<br>[Cimmerian-Iter](https://github.com/Cimmerian-Iter) - French translation
<br>[Kemal Sanlı](https://github.com/kemalsanli) - Turkish translation
<br>[rutantan](https://github.com/rutantan) - Portuguese (Brazil) translation
<br>[Qingyu510](https://github.com/Qingyu510) - Simplified Chinese & Traditional Chinese translation
<br>[tmihai20](https://github.com/tmihai20) - Romanian translation
<br>[tof4](https://github.com/tof4) - Polish translation
<br>[lukrynka](https://github.com/lukrynka) - German translation
<br>[kuragehime](https://github.com/kuragehimekurara1) - Japanese translation
