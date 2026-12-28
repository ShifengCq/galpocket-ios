import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var store: GameLibraryStore
    @State private var showArchivePicker = false
    @State private var showFolderPicker = false
    @State private var showFontPickerFor: GameItem?
    @State private var passwordInput = ""
    @State private var activeGame: GameItem?

    private static let archiveTypes: [UTType] = [
        .zip,
        .gzip,
        .bz2,
        UTType(filenameExtension: "7z") ?? .data,
        UTType(filenameExtension: "rar") ?? .data,
        UTType(filenameExtension: "tar") ?? .data,
        UTType(filenameExtension: "apk") ?? .data,
        UTType(filenameExtension: "ipa") ?? .data,
        .data
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    importCard
                    compatibilityNotice
                    librarySection
                }
                .padding()
            }
            .background(Color(red: 0.05, green: 0.07, blue: 0.09).ignoresSafeArea())
            .navigationTitle("GalPocket iPad 原生版")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Text(freeSpaceLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .fileImporter(
                isPresented: $showArchivePicker,
                allowedContentTypes: Self.archiveTypes,
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    Task { await store.importArchive(at: url) }
                }
            }
            .fileImporter(
                isPresented: $showFolderPicker,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    store.importExistingFolder(at: url)
                }
            }
            .fileImporter(
                isPresented: Binding(
                    get: { showFontPickerFor != nil },
                    set: { if !$0 { showFontPickerFor = nil } }
                ),
                allowedContentTypes: [UTType(filenameExtension: "ttf") ?? .data, .data],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result,
                   let fontURL = urls.first,
                   let game = showFontPickerFor {
                    store.attachFont(fontURL, to: game)
                }
                showFontPickerFor = nil
            }
            .alert("压缩包已加密", isPresented: $store.showPasswordPrompt) {
                SecureField("请输入解压密码", text: $passwordInput)
                Button("取消", role: .cancel) {
                    passwordInput = ""
                    store.pendingPasswordURL = nil
                }
                Button("确认解压") {
                    let pwd = passwordInput
                    passwordInput = ""
                    if let url = store.pendingPasswordURL {
                        store.pendingPasswordURL = nil
                        Task { await store.importArchive(at: url, passphrase: pwd) }
                    }
                }
            } message: {
                Text("请输入密码以继续流式解压。")
            }
            .alert("提示", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("确定", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
            .fullScreenCover(item: $activeGame) { game in
                PlayerContainerView(game: game)
            }
        }
    }

    private var importCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "shippingbox.fill")
                .font(.system(size: 36))
                .foregroundStyle(.blue)

            Text("导入游戏压缩包、APK/IPA 或文件夹")
                .font(.headline)

            Text("原生 C 流式解压（64KB 分块直写磁盘），支持 10GB+ 大型 .7z / .rar / .zip，并支持从 .apk / .ipa 提取 ONS 与 KRKR 游戏资源。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button {
                    showArchivePicker = true
                } label: {
                    Label("选择压缩包 / APK / IPA", systemImage: "doc.zipper")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    showFolderPicker = true
                } label: {
                    Label("导入已解压文件夹", systemImage: "folder.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            if store.isImporting {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView()
                        .progressViewStyle(.linear)
                    Text("\(store.importStatus) · 已写入 \(ByteCountFormatter.string(fromByteCount: store.extractedBytes, countStyle: .file))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 6)
            }
        }
        .padding(20)
        .background(Color(red: 0.09, green: 0.11, blue: 0.14))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.gray.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
        )
    }

    private var compatibilityNotice: some View {
        DisclosureGroup("iPad 原生运行与 10GB+ 大游戏说明") {
            VStack(alignment: .leading, spacing: 6) {
                Text("• **磁盘直读流式运行**：原生 App 直接从 iPad 本地磁盘读取 .xp3 / .nsa，不再受浏览器 Safari 1~2GB 内存限制。")
                Text("• **APK / IPA 兼容说明**：App 会把 .apk / .ipa 当作压缩包自动扫描内部 assets/ 与 Payload/*.app/ 中的 ONS/KRKR 游戏资源并提取游玩；无法直接执行安卓字节码或嵌套 iOS 二进制。")
                Text("• **快速传大文件**：可通过 Finder / 爱思助手 / 文件 App 把 10GB 游戏直接放进「我的 iPad → GalPocket」目录。")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 6)
        }
        .padding(14)
        .background(Color(red: 0.09, green: 0.11, blue: 0.14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("我的游戏库")
                    .font(.title3.bold())
                Spacer()
                Text("\(store.games.count) 款游戏")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if store.games.isEmpty {
                Text("还没有导入任何游戏，点击上方按钮选择压缩包、APK、IPA 或文件夹。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(32)
                    .background(Color(red: 0.09, green: 0.11, blue: 0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    ForEach(store.games) { game in
                        gameCard(game)
                    }
                }
            }
        }
    }

    private func gameCard(_ game: GameItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Text(game.title)
                    .font(.headline)
                    .lineLimit(2)
                Spacer()
                Text(game.engine.displayName)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(badgeColor(for: game.engine).opacity(0.2))
                    .foregroundStyle(badgeColor(for: game.engine))
                    .clipShape(Capsule())
            }

            Text("文件数: \(game.fileCount) · 体积: \(ByteCountFormatter.string(fromByteCount: game.totalBytes, countStyle: .file))")
                .font(.caption)
                .foregroundStyle(.secondary)

            if !game.warnings.isEmpty {
                Text(game.warnings.joined(separator: "\n"))
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            HStack(spacing: 8) {
                if game.engine.isPlayable {
                    Button {
                        activeGame = game
                    } label: {
                        Label("开始游玩", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                if game.engine == .ons {
                    Button {
                        showFontPickerFor = game
                    } label: {
                        Text("补充字体")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Spacer()

                Button(role: .destructive) {
                    store.deleteGame(game)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(16)
        .background(Color(red: 0.09, green: 0.11, blue: 0.14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func badgeColor(for engine: GameEngine) -> Color {
        switch engine {
        case .ons: return .green
        case .krkr: return .blue
        case .unknown: return .orange
        }
    }

    private var freeSpaceLabel: String {
        let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        if let free = attrs?[.systemFreeSize] as? Int64 {
            return "iPad 可用空间: \(ByteCountFormatter.string(fromByteCount: free, countStyle: .file))"
        }
        return ""
    }
}
