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

private struct NativeResponse: Decodable, Sendable {
    let ok: Bool
    let package: PackageMetadata?
    let errorType: String?
    let message: String?
}

enum BackendClientError: LocalizedError, Sendable {
    case incompatibleABI(Int32)
    case invalidNativeResponse
    case nativeStatus(Int32)
    case backend(String)
    case responseTooLarge

    var errorDescription: String? {
        switch self {
        case .incompatibleABI(let version):
            "The native backend ABI version \(version) is not supported by this app."
        case .invalidNativeResponse:
            "The native backend returned an invalid metadata response."
        case .nativeStatus(let status):
            "The native metadata call failed with status \(status)."
        case .backend(let message):
            message
        case .responseTooLarge:
            "The native metadata response exceeded the supported size."
        }
    }
}

enum BackendClient {
    private static let maximumResponseBytes = 64 * 1024 * 1024

    static func readPackageMetadata(at url: URL) throws -> PackageMetadata {
        let accessGranted = url.startAccessingSecurityScopedResource()
        defer {
            if accessGranted {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let abiVersion = pwx_abi_version()
        guard abiVersion == 1 else {
            throw BackendClientError.incompatibleABI(abiVersion)
        }

        var requiredCapacity: Int32 = 0
        let queryStatus = url.path.withCString { path in
            pwx_pkg_read_metadata_json(path, nil, 0, &requiredCapacity)
        }
        guard queryStatus == 1, requiredCapacity > 0,
              Int(requiredCapacity) <= maximumResponseBytes else {
            if Int(requiredCapacity) > maximumResponseBytes {
                throw BackendClientError.responseTooLarge
            }
            throw BackendClientError.nativeStatus(queryStatus)
        }

        var responseBytes = [UInt8](repeating: 0, count: Int(requiredCapacity))
        let responseStatus = url.path.withCString { path in
            responseBytes.withUnsafeMutableBufferPointer { buffer in
                pwx_pkg_read_metadata_json(path, buffer.baseAddress, Int32(buffer.count), &requiredCapacity)
            }
        }

        guard responseStatus == 0 || responseStatus == 3 else {
            throw BackendClientError.nativeStatus(responseStatus)
        }
        guard let terminator = responseBytes.firstIndex(of: 0) else {
            throw BackendClientError.invalidNativeResponse
        }

        let response = try JSONDecoder().decode(NativeResponse.self, from: Data(responseBytes[..<terminator]))
        guard response.ok else {
            throw BackendClientError.backend(response.message ?? response.errorType ?? "Package metadata parsing failed.")
        }
        guard let package = response.package else {
            throw BackendClientError.invalidNativeResponse
        }
        return package
    }
}
