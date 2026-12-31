import Foundation
import OSLog

enum DiagnosticLog {
    private static let queue = DispatchQueue(label: "org.packwrightx.ios.diagnostics")
    private static let systemLog = Logger(subsystem: "org.packwrightx.ios", category: "diagnostics")
    private static let maximumLogSize = 2_000_000

    static func writeFailure(_ operation: String, error: Error) {
        let errorType = String(reflecting: type(of: error))
        write("ERROR", "\(operation) failed (error type: \(errorType))")
    }

    static func exportData() throws -> Data {
        try queue.sync {
            let logURL = try currentLogURL()
            if FileManager.default.fileExists(atPath: logURL.path) {
                return try Data(contentsOf: logURL)
            }
            let emptyLog = Data()
            try emptyLog.write(to: logURL, options: .atomic)
            return emptyLog
        }
    }

    static func write(_ level: String, _ message: String) {
        queue.sync {
            let line = "\(ISO8601DateFormatter().string(from: Date())) [\(level)] \(message)\n"
            guard let data = line.data(using: .utf8) else { return }

            do {
                let logURL = try currentLogURL()
                let directory = logURL.deletingLastPathComponent()
                if FileManager.default.fileExists(atPath: logURL.path) {
                    let values = try logURL.resourceValues(forKeys: [.fileSizeKey])
                    if (values.fileSize ?? 0) > maximumLogSize {
                        let previousURL = directory.appendingPathComponent("diagnostics.previous.log")
                        try? FileManager.default.removeItem(at: previousURL)
                        try FileManager.default.moveItem(at: logURL, to: previousURL)
                    }
                }

                if FileManager.default.fileExists(atPath: logURL.path),
                   let handle = try? FileHandle(forWritingTo: logURL) {
                    try handle.seekToEnd()
                    try handle.write(contentsOf: data)
                    try handle.close()
                } else {
                    try data.write(to: logURL, options: .atomic)
                }
            } catch {
                let errorType = String(reflecting: type(of: error))
                systemLog.error("Could not write diagnostics.log (error type: \(errorType, privacy: .public))")
            }
        }
    }

    private static func currentLogURL() throws -> URL {
        let directory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("PackwrightX", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("diagnostics.log")
    }
}
