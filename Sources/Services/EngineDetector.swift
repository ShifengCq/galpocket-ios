import Foundation

struct EngineDetectionResult {
    let engine: GameEngine
    let rootRelativePath: String
    let entryFile: String
    let hasFont: Bool
    let fileCount: Int
    let totalBytes: Int64
    let warnings: [String]
}

enum EngineDetector {
    private static let onsEntries: Set<String> = [
        "0.txt", "00.txt", "nscript.dat", "nscript.___",
        "nscr_sec.dat", "onscript.nt2", "onscript.nt3",
        "arc.nsa", "arc.sar"
    ]

    static func inspect(directoryURL: URL, sourceFormat: String) -> EngineDetectionResult {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return EngineDetectionResult(
                engine: .unknown,
                rootRelativePath: "",
                entryFile: "",
                hasFont: false,
                fileCount: 0,
                totalBytes: 0,
                warnings: ["无法读取游戏目录。"]
            )
        }

        var relativePaths: [String] = []
        var totalBytes: Int64 = 0
        let basePath = directoryURL.standardizedFileURL.path

        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true else { continue }
            let full = fileURL.standardizedFileURL.path
            let rel = full.hasPrefix(basePath + "/")
                ? String(full.dropFirst(basePath.count + 1))
                : fileURL.lastPathComponent
            relativePaths.append(rel)
            totalBytes += Int64(values.fileSize ?? 0)
        }

        var warnings: [String] = []
        let hasFont = relativePaths.contains {
            let l = $0.lowercased()
            return l.hasSuffix(".ttf") || l.hasSuffix(".ttc") || l.hasSuffix(".otf")
        }

        let dllFiles = relativePaths.filter {
            let l = $0.lowercased()
            return l.hasSuffix(".dll") || l.hasSuffix(".tpm")
        }

        // Prioritize ONS detection (works for root, single subfolder, APK assets/, IPA Payload/*.app/)
        if let onsMatch = findMatch(in: relativePaths, predicate: { onsEntries.contains($0.lastPathComponentLower) }) {
            if !hasFont {
                warnings.append("未检测到字体文件 (.ttf/.ttc)，若文字显示异常可在卡片上补充字体。")
            }
            return EngineDetectionResult(
                engine: .ons,
                rootRelativePath: onsMatch.dir,
                entryFile: onsMatch.file,
                hasFont: hasFont,
                fileCount: relativePaths.count,
                totalBytes: totalBytes,
                warnings: warnings
            )
        }

        // Kirikiri (KRKR) detection
        if let krkrMatch = findMatch(in: relativePaths, predicate: {
            let name = $0.lastPathComponentLower
            return name == "data.xp3" || name.hasSuffix(".xp3") || name == "startup.tjs"
        }) {
            if !dllFiles.isEmpty {
                let sample = dllFiles.prefix(3).map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
                warnings.append("检测到 \(dllFiles.count) 个 Windows 原生插件 (\(sample))，iOS 端无法加载 Windows .dll，部分依赖插件的演出或解密可能受限。")
            }
            return EngineDetectionResult(
                engine: .krkr,
                rootRelativePath: krkrMatch.dir,
                entryFile: krkrMatch.file,
                hasFont: hasFont,
                fileCount: relativePaths.count,
                totalBytes: totalBytes,
                warnings: warnings
            )
        }

        if sourceFormat == "apk" || sourceFormat == "ipa" {
            warnings.append("已解包 .\(sourceFormat)，但未在 assets/ 或 Payload/*.app/ 中检测到标准 ONS 或 KRKR 资源（可能是 Unity/原生编译包）。")
        } else {
            warnings.append("未识别为 ONS 或 KRKR 引擎，已保存全部文件，可在 iPad“文件”App 中查看。")
        }

        return EngineDetectionResult(
            engine: .unknown,
            rootRelativePath: "",
            entryFile: "",
            hasFont: hasFont,
            fileCount: relativePaths.count,
            totalBytes: totalBytes,
            warnings: warnings
        )
    }

    private struct PathMatch {
        let dir: String
        let file: String
    }

    private static func findMatch(
        in paths: [String],
        predicate: ((path: String, lastPathComponentLower: String)) -> Bool
    ) -> PathMatch? {
        // Sort shortest path first so root / assets/ / Payload/*.app/ take priority
        let sorted = paths.sorted { $0.count < $1.count }
        for p in sorted {
            let last = (p as NSString).lastPathComponent.lowercased()
            if predicate((p, last)) {
                let dir = (p as NSString).deletingLastPathComponent
                return PathMatch(dir: dir, file: p)
            }
        }
        return nil
    }
}
