# GalPocket iPad 原生版（SwiftUI + C 流式解压 + 原生引擎桥接）

这是一个专为 **iPadOS 15+** 设计的原生 iOS App 工程，用来解决浏览器 PWA 受限于 1~2GB 运行内存、无法处理 10GB+ 大型压缩包的问题。

## 核心特性
1. **64KB 磁盘流式解压（支持 10GB+ 压缩包）**  
   通过原生 C `libarchive`（[LibArchiveBridge.c](Sources/Bridge/LibArchiveBridge.c)）直接从 iPad 磁盘分块读取并写入 `Documents/Games/`，解压 10GB `.7z` / `.rar` / `.zip` 仅占用极少内存。
2. **兼容 `.apk` 与 `.ipa` 资源解包**  
   支持将 `.apk` 和 `.ipa` 作为 ZIP 压缩包流式解包，并由 [EngineDetector.swift](Sources/Services/EngineDetector.swift) 自动扫描根目录、`assets/`（APK）以及 `Payload/*.app/`（IPA）中的 ONS 与 KRKR 游戏资源。
   > 注：iPadOS 无法直接运行安卓 `.dex/.so` 代码或嵌套 `.ipa` 二进制，仅支持提取其中包含的标准 ONS / KRKR 游戏资源。
3. **iPad 文件 App 直连（免二次拷贝）**  
   开启了 `UIFileSharingEnabled` 与 `LSSupportsOpeningDocumentsInPlace`，可通过数据线 Finder / 爱思助手或 iPad“文件”App 直接把 10GB 文件放进「我的 iPad → GalPocket」。
4. **原生 C++ 引擎桥接接口**  
   [EngineRunner.mm](Sources/Bridge/EngineRunner.mm) 提供 `onsyuri_main` 与 `krkrsdl2_main` 静态库接入点，直接通过磁盘路径 `chdir` 启动游戏，绕开浏览器虚拟内存限制。

## 如何云端编译 `.ipa` 并安装到 iPad
由于 Windows 无法本地运行 Xcode：
1. 将本文件夹 `galpocket-ios` 推送到一个 GitHub 仓库（确保 `.github/workflows/build-ipa.yml` 在仓库根目录的 `.github/workflows/` 下）。
2. 在 GitHub 仓库的 **Actions** 页面运行 **Build GalPocket iOS IPA**，等待几分钟后下载产物 `GalPocket-unsigned.ipa`。
3. 在电脑上用 **Sideloadly** 或 **AltStore** 将 `GalPocket-unsigned.ipa` 签名安装到 iPad。

> **关于原生游戏引擎静态库**：当前 GitHub Actions 工作流已完整配置 `libarchive` iOS arm64 编译与 XcodeGen 打包；如需在 App 内直接启动运行 ONS / KRKR 游戏，还需在 `Vendor/lib` 中链接为 iOS arm64 编译的 `libonsyuri.a`、`libkrkrsdl2.a` 及 `SDL2` 静态库，并在 `project.yml` 中开启 `ENABLE_ONSYURI_ENGINE` / `ENABLE_KRKRSDL2_ENGINE` 宏定义。
