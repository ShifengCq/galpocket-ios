import Foundation

enum ArchiveExtractError: LocalizedError {
    case passwordRequired
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .passwordRequired:
            return "压缩包已加密，需要输入正确的解压密码。"
        case .failed(let msg):
            return msg
        }
    }
}

private final class ProgressContext {
    let handler: (Int, Int64, String) -> Void
    init(_ handler: @escaping (Int, Int64, String) -> Void) {
        self.handler = handler
    }
}

final class ArchiveExtractor {
    static func extract(
        archiveURL: URL,
        to destinationURL: URL,
        passphrase: String?,
        onProgress: @escaping (Int, Int64, String) -> Void
    ) async throws {
        try FileManager.default.createDirectory(at: destinationURL, withIntermediateDirectories: true)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let context = ProgressContext(onProgress)
                let ctxPtr = Unmanaged.passUnretained(context).toOpaque()
                var errBuf = [CChar](repeating: 0, count: 1024)

                let code: Int32 = archiveURL.path.withCString { srcPtr in
                    destinationURL.path.withCString { dstPtr in
                        if let pwd = passphrase, !pwd.isEmpty {
                            return pwd.withCString { pwdPtr in
                                gal_extract_archive(
                                    srcPtr, dstPtr, pwdPtr,
                                    { count, bytes, pathPtr, rawCtx in
                                        guard let rawCtx else { return }
                                        let ctx = Unmanaged<ProgressContext>.fromOpaque(rawCtx).takeUnretainedValue()
                                        let path = pathPtr.map { String(cString: $0) } ?? ""
                                        ctx.handler(Int(count), bytes, path)
                                    },
                                    ctxPtr, &errBuf, Int32(errBuf.count)
                                )
                            }
                        } else {
                            return gal_extract_archive(
                                srcPtr, dstPtr, nil,
                                { count, bytes, pathPtr, rawCtx in
                                    guard let rawCtx else { return }
                                    let ctx = Unmanaged<ProgressContext>.fromOpaque(rawCtx).takeUnretainedValue()
                                    let path = pathPtr.map { String(cString: $0) } ?? ""
                                    ctx.handler(Int(count), bytes, path)
                                },
                                ctxPtr, &errBuf, Int32(errBuf.count)
                            )
                        }
                    }
                }

                if code == 0 {
                    continuation.resume()
                } else if code == -2 {
                    continuation.resume(throwing: ArchiveExtractError.passwordRequired)
                } else {
                    let msg = String(cString: errBuf)
                    continuation.resume(throwing: ArchiveExtractError.failed(msg.isEmpty ? "解压失败" : msg))
                }
            }
        }
    }
}
