import SwiftUI

struct PlayerContainerView: View {
    let game: GameItem
    @Environment(\.dismiss) private var dismiss
    @State private var statusText = "正在启动原生引擎..."
    @State private var exitMessage: String?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .tint(.white)
                Text(game.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(statusText)
                    .font(.subheadline)
                    .foregroundStyle(.gray)

                if let exitMessage {
                    Text(exitMessage)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Button("返回游戏库") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .tint(.white)
            }
        }
        .onAppear {
            startEngine()
        }
    }

    private func startEngine() {
        let rootPath = game.engineRootURL.path
        let savePath = game.saveDirectoryURL.path

        switch game.engine {
        case .ons:
            let defaultFont = game.engineRootURL.appendingPathComponent("default.ttf")
            let fontArg = FileManager.default.fileExists(atPath: defaultFont.path) ? defaultFont.path : nil
            statusText = "正在运行 ONScripter-Yuri (ARM64 磁盘流式直读)..."
            EngineRunner.launchONS(atRoot: rootPath, saveDir: savePath, fontPath: fontArg) { code in
                if code == -1 {
                    exitMessage = "未链接 libonsyuri 静态库，请使用 GitHub Actions 完整编译脚本打包。"
                } else {
                    statusText = "游戏已退出 (code: \(code))"
                }
            }
        case .krkr:
            statusText = "正在运行 Kirikiri SDL2 (ARM64 磁盘流式直读)..."
            EngineRunner.launchKRKR(atRoot: rootPath) { code in
                if code == -1 {
                    exitMessage = "未链接 libkrkrsdl2 静态库，请使用 GitHub Actions 完整编译脚本打包。"
                } else {
                    statusText = "游戏已退出 (code: \(code))"
                }
            }
        case .unknown:
            exitMessage = "不支持直接运行此引擎。"
        }
    }
}
