import Foundation

enum GameEngine: String, Codable, CaseIterable {
    case ons = "ons"
    case krkr = "krkr"
    case unknown = "unknown"

    var displayName: String {
        switch self {
        case .ons: return "ONScripter"
        case .krkr: return "Kirikiri (KRKR)"
        case .unknown: return "未识别引擎"
        }
    }

    var isPlayable: Bool {
        self == .ons || self == .krkr
    }
}

struct GameItem: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var engine: GameEngine
    var rootRelativePath: String
    var entryFile: String
    var fileCount: Int
    var totalBytes: Int64
    var addedAt: Date
    var sourceFormat: String
    var hasFont: Bool
    var warnings: [String]

    var gameDirectoryURL: URL {
        GameLibraryStore.gamesRootURL.appendingPathComponent(id, isDirectory: true)
    }

    var engineRootURL: URL {
        if rootRelativePath.isEmpty {
            return gameDirectoryURL
        }
        return gameDirectoryURL.appendingPathComponent(rootRelativePath, isDirectory: true)
    }

    var saveDirectoryURL: URL {
        GameLibraryStore.savesRootURL.appendingPathComponent(id, isDirectory: true)
    }
}
