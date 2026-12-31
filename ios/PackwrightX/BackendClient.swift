import Foundation
import PackwrightXNative

struct PackageMetadata: Decodable, Sendable {
    let kind: String
    let fileSize: Int64
    let contentId: String
    let formatVersion: UInt16?
    let isMetadataOnly: Bool
    let isPatch: Bool
    let headerFlags: UInt32
    let contentType: UInt32
    let contentFlags: UInt32
    let entries: [PackageEntryMetadata]
    let segments: [PackageSegmentMetadata]
}

struct PackageEntryMetadata: Decodable, Sendable, Identifiable {
    let id: UInt32
    let name: String
    let size: UInt32
    let isEncrypted: Bool
}

struct PackageSegmentMetadata: Decodable, Sendable, Identifiable {
    let name: String
    let offset: Int64
    let size: Int64

    var id: String { name }
}

struct PackageFilesystem: Decodable, Sendable {
    let files: [PackageFileMetadata]
    let directories: [String]
    let totalBytes: Int64
}

struct PackageFileMetadata: Decodable, Sendable, Identifiable {
    let path: String
    let size: Int64

    var id: String { path }
}

struct ExtractionProgress: Decodable, Sendable {
    let state: String
    let completedBytes: Int64
    let totalBytes: Int64
    let currentPath: String
    let errorType: String?
    let message: String?
}

private struct NativeResponse: Decodable, Sendable {
    let ok: Bool
    let package: PackageMetadata?
    let errorType: String?
    let message: String?
}

private struct FilesystemResponse: Decodable, Sendable {
    let ok: Bool
    let filesystem: PackageFilesystem?
    let errorType: String?
    let message: String?
}

enum BackendClientError: LocalizedError, Sendable {
    case incompatibleABI(Int32)
    case invalidNativeResponse
    case nativeStatus(Int32)
    case backend(String)
    case responseTooLarge
    case nativeOperationUnavailable
    case fileAccessDenied

    var errorDescription: String? {
        switch self {
        case .incompatibleABI(let version):
            "The native backend ABI version \(version) is not supported by this app."
        case .invalidNativeResponse:
            "The native backend returned an invalid response."
        case .nativeStatus(let status):
            "The native backend call failed with status \(status)."
        case .backend(let message):
            message
        case .responseTooLarge:
            "The native response exceeded the supported size."
        case .fileAccessDenied:
            "PackwrightX could not obtain access to the selected Files item. Select the package again and check the Files and Folders permission."
        case .nativeOperationUnavailable:
            "The native extraction operation is no longer available. Select the package and destination again."
        }
    }
}

enum BackendClient {
    private static let abiVersion: Int32 = 3
    private static let maximumResponseBytes = 64 * 1024 * 1024
    private static let maximumResponseReadAttempts = 4

    static func readPackageMetadata(at url: URL) throws -> PackageMetadata {
        try withPackageAccess(url) { coordinatedURL in
            let abi = pwx_abi_version()
            guard abi == abiVersion else { throw BackendClientError.incompatibleABI(abi) }

            let (status, response) = try coordinatedURL.path.withCString { path in
                try readNativeJSON(NativeResponse.self) { output, capacity, required in
                    pwx_pkg_read_metadata_json(path, output, capacity, required)
                }
            }
            guard status == 0 || status == 3 else { throw BackendClientError.nativeStatus(status) }
            guard response.ok else {
                throw BackendClientError.backend(response.message ?? response.errorType ?? "Package metadata parsing failed.")
            }
            guard let package = response.package else { throw BackendClientError.invalidNativeResponse }
            return package
        }
    }

    static func inspectFilesystem(at url: URL) throws -> PackageFilesystem {
        try withPackageAccess(url) { coordinatedURL in
            let abi = pwx_abi_version()
            guard abi == abiVersion else { throw BackendClientError.incompatibleABI(abi) }

            let (status, response) = try coordinatedURL.path.withCString { path in
                try readNativeJSON(FilesystemResponse.self) { output, capacity, required in
                    pwx_pkg_inspect_files_json(path, output, capacity, required)
                }
            }
            guard status == 0 || status == 3 else { throw BackendClientError.nativeStatus(status) }
            guard response.ok else {
                throw BackendClientError.backend(response.message ?? response.errorType ?? "Package filesystem inspection failed.")
            }
            guard let filesystem = response.filesystem else { throw BackendClientError.invalidNativeResponse }
            return filesystem
        }
    }

    static func startExtraction(packageURL: URL, destinationURL: URL) throws -> UInt64 {
        let abi = pwx_abi_version()
        guard abi == abiVersion else { throw BackendClientError.incompatibleABI(abi) }

        var operationID: UInt64 = 0
        let status = packageURL.path.withCString { packagePath in
            destinationURL.path.withCString { destinationPath in
                pwx_pkg_extract_start(packagePath, destinationPath, &operationID)
            }
        }
        guard status == 0, operationID != 0 else { throw BackendClientError.nativeStatus(status) }
        return operationID
    }

    static func coordinateExtraction(
        packageURL: URL,
        destinationFolderURL: URL,
        outputFolderName: String,
        gate: ExtractionCoordinationGate,
        onStarted: @escaping @Sendable (UInt64) -> Void
    ) throws {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        let outcome = FileCoordinationOutcome<Void>()
        var coordinationError: NSError?

        coordinator.coordinate(
            readingItemAt: packageURL,
            options: [],
            writingItemAt: destinationFolderURL,
            options: .forMerging,
            error: &coordinationError
        ) { coordinatedPackageURL, coordinatedFolderURL in
            do {
                let outputURL = coordinatedFolderURL.appendingPathComponent(
                    outputFolderName,
                    isDirectory: true
                )
                let operationID = try startExtraction(
                    packageURL: coordinatedPackageURL,
                    destinationURL: outputURL
                )
                outcome.store(.success(()))
                onStarted(operationID)
                gate.waitUntilFinished()
            } catch {
                outcome.store(.failure(error))
            }
        }

        if let result = outcome.load() {
            try result.get()
            return
        }
        if let coordinationError { throw coordinationError }
        throw BackendClientError.invalidNativeResponse
    }

    static func extractionProgress(operationID: UInt64) throws -> ExtractionProgress {
        let (status, progress) = try readNativeJSON(ExtractionProgress.self) { output, capacity, required in
            pwx_pkg_extract_progress_json(operationID, output, capacity, required)
        }
        guard status == 0 else { throw BackendClientError.nativeStatus(status) }
        return progress
    }

    static func cancelExtraction(operationID: UInt64) throws {
        let status = pwx_pkg_extract_cancel(operationID)
        guard status == 0 else { throw BackendClientError.nativeStatus(status) }
    }

    static func waitForExtractionTerminal(operationID: UInt64, timeoutMilliseconds: Int32 = 30_000) throws -> Bool {
        let status = pwx_pkg_extract_wait_terminal(operationID, timeoutMilliseconds)
        if status == 0 { return true }
        if status == 5 { return false }
        if status == 4 { throw BackendClientError.nativeOperationUnavailable }
        throw BackendClientError.nativeStatus(status)
    }

    static func releaseExtraction(operationID: UInt64) throws {
        let status = pwx_pkg_extract_release(operationID)
        guard status == 0 else { throw BackendClientError.nativeStatus(status) }
    }

    private static func withPackageAccess<T>(_ url: URL, operation: (URL) throws -> T) throws -> T {
        let accessGranted = url.startAccessingSecurityScopedResource()
        defer {
            if accessGranted { url.stopAccessingSecurityScopedResource() }
        }
        guard accessGranted else { throw BackendClientError.fileAccessDenied }

        let coordinator = NSFileCoordinator(filePresenter: nil)
        let outcome = FileCoordinationOutcome<T>()
        var coordinationError: NSError?
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { coordinatedURL in
            outcome.store(Result { try operation(coordinatedURL) })
        }
        if let result = outcome.load() { return try result.get() }
        if let coordinationError { throw coordinationError }
        throw BackendClientError.invalidNativeResponse
    }

    private static func readNativeJSON<Response: Decodable>(
        _ responseType: Response.Type,
        call: (UnsafeMutablePointer<UInt8>?, Int32, UnsafeMutablePointer<Int32>) -> Int32
    ) throws -> (Int32, Response) {
        for _ in 0..<maximumResponseReadAttempts {
            var requiredCapacity: Int32 = 0
            let queryStatus = call(nil, 0, &requiredCapacity)
            if queryStatus == 6 { throw BackendClientError.responseTooLarge }
            guard queryStatus == 1, requiredCapacity > 0 else {
                throw BackendClientError.nativeStatus(queryStatus)
            }
            guard Int(requiredCapacity) <= maximumResponseBytes else {
                throw BackendClientError.responseTooLarge
            }

            var responseBytes = [UInt8](repeating: 0, count: Int(requiredCapacity))
            let responseStatus = responseBytes.withUnsafeMutableBufferPointer { buffer in
                call(buffer.baseAddress, Int32(buffer.count), &requiredCapacity)
            }
            if responseStatus == 1 { continue }
            guard responseStatus == 0 || responseStatus == 3 else {
                if responseStatus == 6 { throw BackendClientError.responseTooLarge }
                throw BackendClientError.nativeStatus(responseStatus)
            }
            guard let terminator = responseBytes.firstIndex(of: 0) else { continue }

            do {
                let responseData = Data(responseBytes[..<terminator])
                return (responseStatus, try JSONDecoder().decode(responseType, from: responseData))
            } catch is DecodingError {
                continue
            } catch {
                throw BackendClientError.invalidNativeResponse
            }
        }
        throw BackendClientError.invalidNativeResponse
    }
}

final class ExtractionCoordinationGate: @unchecked Sendable {
    private let semaphore = DispatchSemaphore(value: 0)

    func waitUntilFinished() {
        semaphore.wait()
    }

    func finish() {
        semaphore.signal()
    }
}

private final class FileCoordinationOutcome<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var result: Result<Value, Error>?

    func store(_ result: Result<Value, Error>) {
        lock.lock()
        self.result = result
        lock.unlock()
    }

    func load() -> Result<Value, Error>? {
        lock.lock()
        defer { lock.unlock() }
        return result
    }
}
