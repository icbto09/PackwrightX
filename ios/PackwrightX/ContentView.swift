import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    private static let extractionNoProgressTimeout: TimeInterval = 5 * 60
    private static let extractionMaximumDuration: TimeInterval = 24 * 60 * 60

    @State private var isChoosingPackage = false
    @State private var isChoosingDestination = false
    @State private var isReadingMetadata = false
    @State private var isInspectingFilesystem = false
    @State private var isExtracting = false
    @State private var isShowingFilesystem = false
    @State private var isExportingDiagnostics = false
    @State private var packageURL: URL?
    @State private var destinationFolderURL: URL?
    @State private var package: PackageMetadata?
    @State private var filesystem: PackageFilesystem?
    @State private var extractionProgress: ExtractionProgress?
    @State private var extractionOperationID: UInt64?
    @State private var transferBytesPerSecond: Double = 0
    @State private var extractionStatus: String?
    @State private var errorMessage: String?
    @State private var isShowingLegal = false
    @State private var diagnosticDocument = DiagnosticLogDocument(data: Data())

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PackwrightX")
                            .font(.largeTitle.bold())
                        Text("Local package inspection and extraction")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        isChoosingPackage = true
                    } label: {
                        Label("Choose a PS5 package", systemImage: "doc.badge.magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isReadingMetadata || isInspectingFilesystem || isExtracting)

                    Button {
                        exportDiagnostics()
                    } label: {
                        Label("Export diagnostic log", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityHint("Save a copy of the local diagnostic log using Files.")

                    Button("License and credits") {
                        isShowingLegal = true
                    }
                    .font(.footnote)

                    if isReadingMetadata {
                        ProgressView("Reading package metadata…")
                    }
                    if isInspectingFilesystem {
                        ProgressView("Inspecting package filesystem…")
                    }

                    if let errorMessage {
                        ContentUnavailableView(
                            "Package operation failed",
                            systemImage: "exclamationmark.triangle",
                            description: Text(errorMessage)
                        )
                    }

                    if let package {
                        packageSummary(package)

                        if !package.isMetadataOnly {
                            filesystemActions(package)
                        }
                    }

                    if isExtracting {
                        extractionProgressView
                    } else if let extractionStatus {
                        Label(extractionStatus, systemImage: "checkmark.circle")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
            }
            .navigationTitle("PackwrightX")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(
                isPresented: $isChoosingPackage,
                allowedContentTypes: [.data],
                allowsMultipleSelection: false,
                onCompletion: handlePackageImport
            )
            .fileImporter(
                isPresented: $isChoosingDestination,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false,
                onCompletion: handleDestinationImport
            )
            .fileExporter(
                isPresented: $isExportingDiagnostics,
                document: diagnosticDocument,
                contentType: .plainText,
                defaultFilename: "PackwrightX-Diagnostics"
            ) { result in
                switch result {
                case .success:
                    DiagnosticLog.write("INFO", "Diagnostic log export completed")
                case .failure(let error):
                    errorMessage = error.localizedDescription
                    DiagnosticLog.writeFailure("Diagnostic log export", error: error)
                }
            }
            .sheet(isPresented: $isShowingFilesystem) {
                if let filesystem {
                    PackageFilesystemView(filesystem: filesystem)
                }
            }
            .sheet(isPresented: $isShowingLegal) {
                LegalView()
            }
        }
        .task {
            DiagnosticLog.write("INFO", "PackwrightX launched")
        }
    }

    @ViewBuilder
    private func packageSummary(_ package: PackageMetadata) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(package.kind)
                .font(.title2.bold())

            LabeledContent("Content ID", value: package.contentId.isEmpty ? "Not present" : package.contentId)
            LabeledContent("File size", value: ByteCountFormatter.string(fromByteCount: package.fileSize, countStyle: .file))
            LabeledContent("Metadata entries", value: "\(package.entries.count)")
            if let formatVersion = package.formatVersion {
                LabeledContent("Format version", value: "\(formatVersion)")
            }

            if !package.entries.isEmpty {
                Divider()
                Text("Entries")
                    .font(.headline)
                ForEach(package.entries) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.name)
                            .font(.body.weight(.medium))
                        Text("0x\(String(entry.id, radix: 16, uppercase: true)) · \(ByteCountFormatter.string(fromByteCount: Int64(entry.size), countStyle: .file))\(entry.isEncrypted ? " · encrypted" : "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func filesystemActions(_ package: PackageMetadata) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                inspectFilesystem()
            } label: {
                Label("Inspect package files", systemImage: "list.bullet.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(isInspectingFilesystem || isExtracting)

            if let filesystem {
                LabeledContent("Package files", value: "\(filesystem.files.count)")
                LabeledContent("Extracted size", value: ByteCountFormatter.string(fromByteCount: filesystem.totalBytes, countStyle: .file))
                Button("View all package files") {
                    isShowingFilesystem = true
                }
                .accessibilityHint("Shows all files and directories found in the package.")
            }

            Button {
                isChoosingDestination = true
            } label: {
                Label(destinationFolderURL == nil ? "Choose destination in Files" : "Change destination folder", systemImage: "folder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(isExtracting)

            if let destinationFolderURL {
                Text("Creates \(exportFolderName(for: package.contentId)) inside \(destinationFolderURL.lastPathComponent). Connected USB-C storage may appear in Files.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button {
                    beginExtraction(package: package, filesystem: filesystem)
                } label: {
                    Label("Extract package", systemImage: "archivebox")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(filesystem == nil || isExtracting || isInspectingFilesystem)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var extractionProgressView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Extracting package")
                .font(.headline)
            if let extractionProgress, extractionProgress.totalBytes > 0 {
                ProgressView(
                    value: Double(extractionProgress.completedBytes),
                    total: Double(extractionProgress.totalBytes)
                )
                .accessibilityLabel("Package extraction progress")
                .accessibilityValue("\(Int(progressFraction * 100)) percent")

                Text("\(ByteCountFormatter.string(fromByteCount: extractionProgress.completedBytes, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: extractionProgress.totalBytes, countStyle: .file))")
                    .font(.caption)
                Text("Transfer speed: \(formattedTransferSpeed)")
                    .font(.caption)
                Text("Estimated time remaining: \(formattedRemainingTime)")
                    .font(.caption)
                if !extractionProgress.currentPath.isEmpty {
                    Text(extractionProgress.currentPath)
                        .font(.caption2.monospaced())
                        .lineLimit(2)
                        .textSelection(.enabled)
                }
            } else {
                ProgressView("Preparing package filesystem…")
            }
            if let extractionStatus {
                Text(extractionStatus)
                    .font(.caption)
                    .accessibilityLiveRegion(.polite)
            }

            Button("Cancel extraction", role: .destructive) {
                cancelExtraction()
            }
            .disabled(extractionOperationID == nil)
            .accessibilityHint("Stops extraction and asks the package engine to remove its partial output.")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var progressFraction: Double {
        guard let progress = extractionProgress, progress.totalBytes > 0 else { return 0 }
        return min(max(Double(progress.completedBytes) / Double(progress.totalBytes), 0), 1)
    }

    private var formattedTransferSpeed: String {
        guard transferBytesPerSecond > 0 else { return "Estimating…" }
        return ByteCountFormatter.string(fromByteCount: Int64(transferBytesPerSecond), countStyle: .file) + "/s"
    }

    private var formattedRemainingTime: String {
        guard let progress = extractionProgress, transferBytesPerSecond > 0 else { return "Estimating…" }
        let seconds = Double(max(0, progress.totalBytes - progress.completedBytes)) / transferBytesPerSecond
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: seconds) ?? "Estimating…"
    }

    private func handlePackageImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            packageURL = url
            destinationFolderURL = nil
            filesystem = nil
            package = nil
            errorMessage = nil
            extractionStatus = nil
            isReadingMetadata = true
            DiagnosticLog.write("INFO", "Package metadata read started")

            Task {
                do {
                    let metadata = try await Task.detached(priority: .userInitiated) {
                        try BackendClient.readPackageMetadata(at: url)
                    }.value
                    package = metadata
                    DiagnosticLog.write("INFO", "Package metadata read completed")
                } catch {
                    errorMessage = error.localizedDescription
                    DiagnosticLog.writeFailure("Package metadata read", error: error)
                }
                isReadingMetadata = false
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
            DiagnosticLog.writeFailure("File selection", error: error)
        }
    }

    private func handleDestinationImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            destinationFolderURL = urls.first
            extractionStatus = nil
        case .failure(let error):
            errorMessage = error.localizedDescription
            DiagnosticLog.writeFailure("Destination selection", error: error)
        }
    }

    private func inspectFilesystem() {
        guard let packageURL else { return }
        isInspectingFilesystem = true
        errorMessage = nil
        DiagnosticLog.write("INFO", "Package filesystem inspection started")

        Task {
            do {
                let inspected = try await Task.detached(priority: .userInitiated) {
                    try BackendClient.inspectFilesystem(at: packageURL)
                }.value
                filesystem = inspected
                DiagnosticLog.write("INFO", "Package filesystem inspection completed")
            } catch {
                errorMessage = error.localizedDescription
                DiagnosticLog.writeFailure("Package filesystem inspection", error: error)
            }
            isInspectingFilesystem = false
        }
    }

    private func beginExtraction(package: PackageMetadata, filesystem: PackageFilesystem?) {
        guard let packageURL, let destinationFolderURL, let filesystem else { return }
        let outputURL = destinationFolderURL.appendingPathComponent(
            exportFolderName(for: package.contentId),
            isDirectory: true
        )
        guard !FileManager.default.fileExists(atPath: outputURL.path) else {
            errorMessage = "A folder with this package name already exists at the selected destination. Choose another destination folder."
            return
        }

        errorMessage = nil
        extractionStatus = nil
        extractionProgress = nil
        transferBytesPerSecond = 0
        isExtracting = true
        DiagnosticLog.write("INFO", "Package extraction started")

        Task {
            let packageAccessGranted = packageURL.startAccessingSecurityScopedResource()
            let destinationAccessGranted = destinationFolderURL.startAccessingSecurityScopedResource()
            defer {
                if packageAccessGranted { packageURL.stopAccessingSecurityScopedResource() }
                if destinationAccessGranted { destinationFolderURL.stopAccessingSecurityScopedResource() }
            }

            do {
                guard packageAccessGranted, destinationAccessGranted else {
                    throw BackendClientError.fileAccessDenied
                }
                let availableBytes = try availableCapacity(at: destinationFolderURL)
                let reserveBytes = max(filesystem.totalBytes / 20, 128 * 1024 * 1024)
                let (requiredBytes, overflow) = filesystem.totalBytes.addingReportingOverflow(reserveBytes)
                guard !overflow, availableBytes >= requiredBytes else {
                    throw ExtractionPreflightError.insufficientCapacity
                }

                let gate = ExtractionCoordinationGate()
                let operationID: UInt64 = try await withCheckedThrowingContinuation { continuation in
                    DispatchQueue.global(qos: .userInitiated).async {
                        do {
                            try BackendClient.coordinateExtraction(
                                packageURL: packageURL,
                                destinationFolderURL: destinationFolderURL,
                                outputFolderName: outputURL.lastPathComponent,
                                gate: gate
                            ) { startedID in
                                continuation.resume(returning: startedID)
                            }
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    }
                }
                extractionOperationID = operationID
                var operationReachedTerminalState = false
                defer {
                    if operationReachedTerminalState {
                        do {
                            try BackendClient.releaseExtraction(operationID: operationID)
                        } catch {
                            DiagnosticLog.writeFailure("Extraction operation release", error: error)
                        }
                    }
                    extractionOperationID = nil
                    gate.finish()
                }

                do {
                    let extractionStartedAt = ProcessInfo.processInfo.systemUptime
                    var lastProgressAt = extractionStartedAt
                    var lastProgressState = ""
                    var lastProgressBytes: Int64 = -1
                    var lastProgressPath = ""
                    var lastSampleTime = ProcessInfo.processInfo.systemUptime
                    var lastSampleBytes: Int64 = 0
                    var smoothedRate: Double = 0

                    while true {
                        let progress = try BackendClient.extractionProgress(operationID: operationID)
                        extractionProgress = progress
                        let currentTime = ProcessInfo.processInfo.systemUptime
                        if progress.state != lastProgressState
                            || progress.completedBytes != lastProgressBytes
                            || progress.currentPath != lastProgressPath {
                            lastProgressAt = currentTime
                            lastProgressState = progress.state
                            lastProgressBytes = progress.completedBytes
                            lastProgressPath = progress.currentPath
                        }
                        let elapsed = currentTime - lastSampleTime
                        let deltaBytes = progress.completedBytes - lastSampleBytes
                        if elapsed > 0, deltaBytes > 0 {
                            let measuredRate = Double(deltaBytes) / elapsed
                            smoothedRate = smoothedRate == 0 ? measuredRate : (smoothedRate * 0.7 + measuredRate * 0.3)
                            transferBytesPerSecond = smoothedRate
                        }
                        lastSampleTime = currentTime
                        lastSampleBytes = progress.completedBytes

                        switch progress.state {
                        case "completed":
                            operationReachedTerminalState = true
                            extractionStatus = "Extraction completed."
                            DiagnosticLog.write("INFO", "Package extraction completed")
                            isExtracting = false
                            return
                        case "cancelled":
                            operationReachedTerminalState = true
                            extractionStatus = "Extraction cancelled and partial files removed."
                            DiagnosticLog.write("INFO", "Package extraction cancelled")
                            isExtracting = false
                            return
                        case "failed":
                            operationReachedTerminalState = true
                            let failure = BackendClientError.backend(progress.message ?? progress.errorType ?? "Package extraction failed.")
                            errorMessage = failure.localizedDescription
                            DiagnosticLog.writeFailure("Package extraction", error: failure)
                            isExtracting = false
                            return
                        default:
                            if currentTime - extractionStartedAt > Self.extractionMaximumDuration {
                                throw ExtractionWatchdogError.maximumDuration
                            }
                            if currentTime - lastProgressAt > Self.extractionNoProgressTimeout {
                                throw ExtractionWatchdogError.noProgress
                            }
                            await waitForProgressPoll()
                        }
                    }
                } catch {
                    do {
                        try BackendClient.cancelExtraction(operationID: operationID)
                    } catch {
                        DiagnosticLog.writeFailure("Extraction cancellation request", error: error)
                    }
                    let cancellationRequestedAt = ProcessInfo.processInfo.systemUptime
                    var terminalWaitWarningShown = false
                    var terminalWaitErrorBackoff: TimeInterval = 1
                    while true {
                        do {
                            if try await waitForNativeTerminal(operationID: operationID) {
                                operationReachedTerminalState = true
                                break
                            }
                        } catch BackendClientError.nativeOperationUnavailable {
                            // A missing registry entry cannot still own a running worker; release the Files scope.
                            break
                        } catch {
                            DiagnosticLog.writeFailure("Extraction terminal wait", error: error)
                            await waitForProgressPoll(interval: terminalWaitErrorBackoff)
                            terminalWaitErrorBackoff = min(terminalWaitErrorBackoff * 2, 30)
                        }
                        let cancellationWait = ProcessInfo.processInfo.systemUptime - cancellationRequestedAt
                        if cancellationWait >= 60, !terminalWaitWarningShown {
                            extractionStatus = "Cancellation is taking longer than expected. Files access remains open until the native operation stops."
                            terminalWaitWarningShown = true
                        }
                    }
                    errorMessage = error.localizedDescription
                    DiagnosticLog.writeFailure("Package extraction", error: error)
                    isExtracting = false
                }
            } catch {
                errorMessage = error.localizedDescription
                DiagnosticLog.writeFailure("Package extraction", error: error)
                isExtracting = false
            }
        }
    }

    private func cancelExtraction() {
        guard let extractionOperationID else { return }
        do {
            try BackendClient.cancelExtraction(operationID: extractionOperationID)
            extractionStatus = "Cancelling extraction…"
            DiagnosticLog.write("INFO", "Package extraction cancellation requested")
        } catch {
            errorMessage = error.localizedDescription
            DiagnosticLog.writeFailure("Package extraction cancellation", error: error)
        }
    }

    private func availableCapacity(at folderURL: URL) throws -> Int64 {
        let values = try folderURL.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ])
        if let available = values.volumeAvailableCapacityForImportantUsage { return available }
        if let available = values.volumeAvailableCapacity { return Int64(available) }
        throw ExtractionPreflightError.capacityUnavailable
    }

    private func waitForProgressPoll(interval: TimeInterval = 0.25) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + interval) {
                continuation.resume()
            }
        }
    }

    private func waitForNativeTerminal(operationID: UInt64) async throws -> Bool {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
            DispatchQueue.global(qos: .utility).async {
                do {
                    continuation.resume(returning: try BackendClient.waitForExtractionTerminal(operationID: operationID))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func exportFolderName(for contentId: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let components = contentId.components(separatedBy: allowed.inverted).filter { !$0.isEmpty }
        let safeName = components.joined(separator: "-")
        return safeName.isEmpty ? "PackwrightX-Export" : String(safeName.prefix(80))
    }

    private func exportDiagnostics() {
        do {
            diagnosticDocument = DiagnosticLogDocument(data: try DiagnosticLog.exportData())
            isExportingDiagnostics = true
        } catch {
            errorMessage = error.localizedDescription
            DiagnosticLog.writeFailure("Diagnostic log export", error: error)
        }
    }
}

private enum ExtractionPreflightError: LocalizedError {
    case capacityUnavailable
    case insufficientCapacity

    var errorDescription: String? {
        switch self {
        case .capacityUnavailable:
            "The selected destination did not report available storage capacity. Choose a local or external folder with readable capacity information."
        case .insufficientCapacity:
            "The selected destination does not have enough free space for this extraction and its safety margin."
        }
    }
}

private enum ExtractionWatchdogError: LocalizedError {
    case noProgress
    case maximumDuration

    var errorDescription: String? {
        switch self {
        case .noProgress:
            "Extraction made no observable progress for five minutes. Cancellation was requested."
        case .maximumDuration:
            "Extraction exceeded its 24-hour time limit. Cancellation was requested."
        }
    }
}

private struct PackageFilesystemView: View {
    let filesystem: PackageFilesystem

    var body: some View {
        NavigationStack {
            List {
                Section("Directories · \(filesystem.directories.count)") {
                    ForEach(filesystem.directories, id: \.self) { directory in
                        Label(directory, systemImage: "folder")
                            .lineLimit(2)
                            .textSelection(.enabled)
                    }
                }
                Section("Files · \(filesystem.files.count)") {
                    ForEach(filesystem.files) { file in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(file.path)
                                .font(.body)
                                .textSelection(.enabled)
                            Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Package filesystem")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct DiagnosticLogDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.plainText]
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private struct LegalView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    legalSection(title: "GNU General Public License v3", resource: "LICENSE", extension: nil)
                    legalSection(title: "Third-party notices and attribution", resource: "THIRD_PARTY_NOTICES", extension: "md")
                }
                .padding()
            }
            .navigationTitle("License and credits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func legalSection(title: String, resource: String, extension fileExtension: String?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            if let url = Bundle.main.url(forResource: resource, withExtension: fileExtension),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                Text(text)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("The bundled license notice could not be loaded.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
