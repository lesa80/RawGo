<p align="center"><img src="assets/RawGo.png" width="112" alt="RawGo"></p>

# RawGo

[Русский](README.md) · [English](README.en.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md) · [Српски](README.sr.md) · **简体中文**

**RawGo 是一款轻巧、快速的 macOS 照片查看器。**

以网格、行排列或水平胶片带浏览照片，也可以逐张查看。挑选满意的作品，直接使用 Adobe Camera Raw 插件进行编辑，无需安装 Adobe Photoshop。

**[下载 RawGo (DMG)](https://github.com/lesa80/RawGo/releases/latest/download/RawGo.dmg)** · [版本说明](https://github.com/lesa80/RawGo/releases/latest)

**macOS 13+ · Apple silicon · Objective-C / Objective-C++ · AppKit**

![图库](docs/screenshots/gallery.jpg)

## 主要功能

- 支持行排列、水平胶片带和网格三种布局，每种布局都会单独记住缩放比例。
- 可将同一文件夹中主文件名相同、扩展名不同的文件合并为一个缩略图。切换版本时，格式的排列顺序保持不变。
- 标记喜欢的照片，按 EXIF 信息筛选，查看 RGB 直方图。将指针移至精简 EXIF 面板上即可查看详细参数。
- 通过访达或紧凑窗口直接在 Camera Raw 中打开照片。支持八种语言，外观可选浅色、深色或跟随系统。

![单张照片](docs/screenshots/viewer.jpg)

### 自动填满视图

打开单张照片，点按底部工具栏中缩放控件旁的对角箭头按钮。当照片与显示区域的宽高比接近时，RawGo 会等比放大照片以填满视图，仅在上下或左右两侧各裁去最多 8%。如果宽高比相差较大，则会完整显示照片。此功能默认关闭，RawGo 会在下次启动时保留你的选择。

![自动填满视图](docs/screenshots/auto-fill.png)

[查看另一张隐藏 EXIF 面板的照片](docs/screenshots/river.jpg)

## 快速上手

1. 按照下方说明构建应用，或打开 DMG，将 RawGo 拖入“应用程序”文件夹。
2. 将文件夹拖入图库，或点按侧边栏中的 +。点按照片即可打开。
3. 长按缩略图或按住 ⌘ 键点按多张照片，再按 ⌘Return 将所选照片发送到 Camera Raw。打开下一组照片前，请先结束当前会话。

![水平胶片带](docs/screenshots/filmstrip.jpg)

在访达的“服务”菜单中选择使用 RawGo 或 Camera Raw 打开。将文件夹拖到 RawGo 图标上会打开图库，拖入单独的照片则会打开编辑器。

| 操作 | 快捷键 |
| --- | --- |
| 打开文件夹 | ⇧⌘O |
| 在 RawGo 中打开 | ⌥⌘O |
| 在 Camera Raw 中打开 | ⌘O |
| 上一张 / 下一张 | ← / → |
| 切换文件版本 | V |
| 显示 EXIF | I |
| 添加或取消收藏 | F |
| 设置 | ⌘, |

设置更改立即生效。点按面板外部即可关闭设置。

## Adobe Camera Raw

RawGo 是独立项目。源代码包不包含 Adobe 插件或 SDK。如需编辑照片，请单独安装 [Adobe Camera Raw](https://www.adobe.com/go/acr_installer_mac)。RawGo 会在加载前验证插件签名。

该集成功能仍处于实验阶段，已使用 Camera Raw 19.0 (2794) 和 Photoshop 26 API 配置进行测试。其他版本的表现可能有所不同。编辑器与应用在同一进程中运行，插件崩溃可能导致 RawGo 退出。

打开 RAW 文件时会先显示快速预览。如果已安装 Camera Raw，它会在后台生成应用了已保存调整的 JPEG。处理失败时会保留快速预览。HDR 和屏幕软打样效果可能与编辑器有所差异。

## 构建应用

安装 Xcode 命令行工具和 Git，然后在项目根目录运行以下命令。

```sh
./build.sh
open RawGo.app
```

首次构建会将指定版本的 [Photoshop C++ SDK](https://github.com/AdobeDocs/photoshop-cpp-sdk/tree/7e9aca4353a3d4615e9522f47521bf840fb4388c) 下载到 `work/`。如需使用本地副本，请将 `SDK_DIR` 设置为 `pluginsdk/photoshopapi` 的路径。

安装 [uv](https://docs.astral.sh/uv/) 并运行 `./package.sh`，即可在 `dist/` 中创建并验证 DMG。应用使用本地临时签名（ad hoc），尚未通过 Apple 公证。

[公证准备清单（俄语）](docs/NOTARIZATION.md)

## 测试

请在 macOS 图形会话中运行测试。第一条命令会检查版本、语言、访达、预览队列以及已安装的插件。其余命令需要自行提供长边超过 1000 像素的 DNG 文件。最后一项测试需要 Camera Raw。

```sh
./tests/run.sh
./tests/run.sh /path/to/sample.dng
sh tests/compact.sh /path/to/sample.dng
sh tests/preview.sh /path/to/sample.dng
```

## 本地数据

文件夹路径、收藏标记和设置保存在本机。JPEG 预览缓存在 `~/Library/Caches/local.lesa.RawGo/ACR`。缓存超过 1 GiB 时会删除较旧的文件，直至剩余约 900 MiB。可在设置中清空缓存。RawGo 通过向 Adobe 请求 HTTP 响应头来检查插件版本。

RawGo 每天在 GitHub Releases 上检查一次更新。你可以在 RawGo 菜单中关闭自动检查或手动检查更新。只有在你选择下载时，才会下载 DMG。

## 项目结构

| 文件 | 用途 |
| --- | --- |
| `RawGo.mm` | 启动、访达和紧凑模式 |
| `Camera.mm` | 插件适配器 |
| `Gallery.m`, `GalleryLayout.h`, `Inspector.h` | 图库、布局和 EXIF |
| `EmbeddedPreview.h`, `RawPreview.h` | 预览和缓存 |
| `Localization/`, `Localization.h` | 翻译 |
| `tests/`, `packaging/` | 测试和 DMG 打包 |

## 许可证

RawGo 采用 [MIT 许可证](LICENSE)发布。
