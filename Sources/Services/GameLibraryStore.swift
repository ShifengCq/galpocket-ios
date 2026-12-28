import Foundation

@MainActor
final class GameLibraryStore: ObservableObject {
    @Published var games: [GameItem] = []
    @Published var isImporting = false
    @Published var importStatus = ""
    @Published var extractedFilesCount = 0
    @Published var extractedBytes: Int64 = 0
    @Published var errorMessage: String?

    @Published var pendingPasswordURL: URL?
    @Published var showPasswordPrompt = false

    static var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var gamesRootURL: URL {
        documentsURL.appendingPathComponent("Games", isDirectory: true)
    }

    static var savesRootURL: URL {
        documentsURL.appendingPathComponent("Saves", isDirectory: true)
    }

    private static var indexFileURL: URL {
        documentsURL.appendingPathComponent("library.json")
    }

    init() {
        ensureBaseDirectories()
        loadGames()
    }

    private func ensureBaseDirectories() {
        let fm = FileManager.default
        try? fm.createDirectory(at: Self.gamesRootURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: Self.savesRootURL, withIntermediateDirectories: true)
    }

    func loadGames() {
        guard let data = try? Data(contentsOf: Self.indexFileURL),
              let decoded = try? JSONDecoder().decode([GameItem].self, from: data) else {
            games = []
            return
        }
        games = decoded.sorted { $0.addedAt > $1.addedAt }
    }

    private func persistGames() {
        if let data = try? JSONEncoder().encode(games) {
            try? data.write(to: Self.indexFileURL, options: .atomic)
        }
    }

    func importArchive(at url: URL, passphrase: String? = nil) async {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }

        let ext = url.pathExtension.lowercased()
        let gameId = "game_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(5))"
        let destURL = Self.gamesRootURL.appendingPathComponent(gameId, isDirectory: true)

        isImporting = true
        importStatus = "正在打开 \(url.lastPathComponent)..."
        extractedFilesCount = 0
        extractedBytes = 0
        errorMessage = nil

        do {
            try await ArchiveExtractor.extract(
                archiveURL: url,
                to: destURL,
                passphrase: passphrase
            ) { [weak self] count, bytes, path in
                Task { @MainActor in
                    self?.extractedFilesCount = count
                    self?.extractedBytes = bytes
                    self?.importStatus = "正在解压 (\(count)): \((path as NSString).lastPathComponent)"
                }
            }

            importStatus = "正在识别引擎..."
            let detected = EngineDetector.inspect(directoryURL: destURL, sourceFormat: ext)

            let item = GameItem(
                id: gameId,
                title: url.deletingPathExtension().lastPathComponent,
                engine: detected.engine,
                rootRelativePath: detected.rootRelativePath,
                entryFile: detected.entryFile,
                fileCount: detected.fileCount,
                totalBytes: detected.totalBytes,
                addedAt: Date(),
                sourceFormat: ext,
                hasFont: detected.hasFont,
                warnings: detected.warnings
            )

            try? FileManager.default.createDirectory(at: item.saveDirectoryURL, withIntermediateDirectories: true)
            games.insert(item, at: 0)
            persistGames()
            isImporting = false
        } catch ArchiveExtractError.passwordRequired {
            try? FileManager.default.removeItem(at: destURL)
            isImporting = false
            pendingPasswordURL = url
            showPasswordPrompt = true
        } catch {
            try? FileManager.default.removeItem(at: destURL)
            isImporting = false
            errorMessage = error.localizedDescription
        }
    }

    func importExistingFolder(at folderURL: URL) {
        let accessing = folderURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { folderURL.stopAccessingSecurityScopedResource() }
        }

        let gameId = "game_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(5))"
        let destURL = Self.gamesRootURL.appendingPathComponent(gameId, isDirectory: true)

        do {
            try FileManager.default.copyItem(at: folderURL, to: destURL)
            let detected = EngineDetector.inspect(directoryURL: destURL, sourceFormat: "folder")
            let item = GameItem(
                id: gameId,
                title: folderURL.lastPathComponent,
                engine: detected.engine,
                rootRelativePath: detected.rootRelativePath,
                entryFile: detected.entryFile,
                fileCount: detected.fileCount,
                totalBytes: detected.totalBytes,
                addedAt: Date(),
                sourceFormat: "folder",
                hasFont: detected.hasFont,
                warnings: detected.warnings
            )
            try? FileManager.default.createDirectory(at: item.saveDirectoryURL, withIntermediateDirectories: true)
            games.insert(item, at: 0)
            persistGames()
        } catch {
            errorMessage = "导入文件夹失败: \(error.localizedDescription)"
        }
    }

    func attachFont(_ fontURL: URL, to game: GameItem) {
        let accessing = fontURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { fontURL.stopAccessingSecurityScopedResource() }
        }

        let targetURL = game.engineRootURL.appendingPathComponent("default.ttf")
        do {
            if FileManager.default.fileExists(atPath: targetURL.path) {
                try FileManager.default.removeItem(at: targetURL)
            }
            try FileManager.default.copyItem(at: fontURL, to: targetURL)
            if let idx = games.firstIndex(where: { $0.id == game.id }) {
                games[idx].hasFont = true
                games[idx].warnings.removeAll { $0.contains("未检测到字体文件") }
                persistGames()
            }
        } catch {
            errorMessage = "补充字体失败: \(error.localizedDescription)"
        }
    }

    func deleteGame(_ game: GameItem) {
        try? FileManager.default.removeItem(at: game.gameDirectoryURL)
        games.removeAll { $0.id == game.id }
        persistGames()
    }
}
