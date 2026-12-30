import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var isImporting = false
    @State private var isReading = false
    @State private var package: PackageMetadata?
    @State private var errorMessage: String?
    @State private var isShowingLegal = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PackwrightX")
                            .font(.largeTitle.bold())
                        Text("Local package inspection")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        isImporting = true
                    } label: {
                        Label("Choose a PS5 package", systemImage: "doc.badge.magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isReading)

                    Button("License and credits") {
                        isShowingLegal = true
                    }
                    .font(.footnote)

                    if isReading {
                        ProgressView("Reading package metadata…")
                    }

                    if let errorMessage {
                        ContentUnavailableView("Could not read package", systemImage: "exclamationmark.triangle", description: Text(errorMessage))
                    }

                    if let package {
                        packageSummary(package)
                    }
                }
                .padding()
            }
            .navigationTitle("PackwrightX")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.data],
                allowsMultipleSelection: false,
                onCompletion: handleImport
            )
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
                ForEach(package.entries.prefix(12)) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.name)
                            .font(.body.weight(.medium))
                        Text("0x\(String(entry.id, radix: 16, uppercase: true)) · \(ByteCountFormatter.string(fromByteCount: Int64(entry.size), countStyle: .file))\(entry.isEncrypted ? " · encrypted" : "")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 3)
                }
                if package.entries.count > 12 {
                    Text("And \(package.entries.count - 12) more entries")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            isReading = true
            errorMessage = nil
            package = nil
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
                    DiagnosticLog.write("ERROR", "Package metadata read failed: \(error.localizedDescription)")
                }
                isReading = false
            }
        case .failure(let error):
            errorMessage = error.localizedDescription
            DiagnosticLog.write("ERROR", "File selection failed: \(error.localizedDescription)")
        }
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
