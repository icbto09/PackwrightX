using System.Collections.Concurrent;
using System.Buffers;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Text.Json.Serialization.Metadata;
using Packwright.Pkg.Reader;

namespace PackwrightX.NativeAot;

/// <summary>C-compatible entry points used by the SwiftUI application.</summary>
public static unsafe class Exports
{
    private const int StatusOk = 0;
    private const int StatusBufferTooSmall = 1;
    private const int StatusInvalidArgument = 2;
    private const int StatusBackendError = 3;
    private const int StatusOperationNotFound = 4;
    private const int StatusOperationRunning = 5;
    private const int StatusResponseTooLarge = 6;
    private const int MaximumPathBytes = 32 * 1024;
    private const int MaximumJsonResponseBytes = 64 * 1024 * 1024;

    private static readonly ConcurrentDictionary<ulong, ExtractionOperation> Extractions = new();
    private static long _nextExtractionId;

    [UnmanagedCallersOnly(EntryPoint = "pwx_abi_version", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int AbiVersion() => 3;

    /// <summary>
    /// Reads package metadata with Packwright's existing PS5 package parser and writes a UTF-8 JSON envelope.
    /// The required buffer size includes the trailing NUL byte. Call once with a null output buffer to query
    /// the size, then call again with that capacity. A backend error is also returned as a JSON envelope.
    /// </summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_read_metadata_json", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int ReadPackageMetadataJson(byte* pathUtf8, byte* output, int outputCapacity, int* requiredCapacity)
    {
        if (requiredCapacity == null) return StatusInvalidArgument;
        *requiredCapacity = 0;

        if (pathUtf8 == null || outputCapacity < 0 || (outputCapacity > 0 && output == null))
            return StatusInvalidArgument;

        try
        {
            string path = ReadUtf8Z(pathUtf8);
            if (string.IsNullOrWhiteSpace(path)) return StatusInvalidArgument;

            using PkgPackage package = PkgPackage.Open(path);
            PackageMetadata metadata = Project(package);
            var response = new PackageMetadataResponse { Ok = true, Package = metadata };
            return WriteJson(response, NativeJsonContext.Default.PackageMetadataResponse,
                output, outputCapacity, requiredCapacity, StatusOk);
        }
        catch (Exception error)
        {
            var response = new PackageMetadataResponse
            {
                Ok = false,
                ErrorType = error.GetType().Name,
                Message = error.Message
            };
            return WriteJson(response, NativeJsonContext.Default.PackageMetadataResponse,
                output, outputCapacity, requiredCapacity, StatusBackendError);
        }
    }

    /// <summary>Inspects the existing package engine's inner PFS file and directory index.</summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_inspect_files_json", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int InspectPackageFilesJson(byte* pathUtf8, byte* output, int outputCapacity, int* requiredCapacity)
    {
        if (requiredCapacity == null) return StatusInvalidArgument;
        *requiredCapacity = 0;

        if (pathUtf8 == null || outputCapacity < 0 || (outputCapacity > 0 && output == null))
            return StatusInvalidArgument;

        try
        {
            string path = ReadUtf8Z(pathUtf8);
            if (string.IsNullOrWhiteSpace(path)) return StatusInvalidArgument;

            using PkgPackage package = PkgPackage.Open(path);
            IReadOnlyList<PkgFile> files = package.Files;
            var projectedFiles = new PackageFileMetadata[files.Count];
            for (int index = 0; index < files.Count; index++)
            {
                PkgFile file = files[index];
                projectedFiles[index] = new PackageFileMetadata { Path = file.Path, Size = file.Size };
            }

            var filesystem = new PackageFilesystem
            {
                Files = projectedFiles,
                Directories = package.Directories.ToArray(),
                TotalBytes = package.GetExtractionSize(includeMetadata: true)
            };
            var response = new PackageFilesystemResponse { Ok = true, Filesystem = filesystem };
            return WriteJson(response, NativeJsonContext.Default.PackageFilesystemResponse,
                output, outputCapacity, requiredCapacity, StatusOk);
        }
        catch (Exception error)
        {
            var response = new PackageFilesystemResponse
            {
                Ok = false,
                ErrorType = error.GetType().Name,
                Message = error.Message
            };
            return WriteJson(response, NativeJsonContext.Default.PackageFilesystemResponse,
                output, outputCapacity, requiredCapacity, StatusBackendError);
        }
    }

    /// <summary>Starts one cancellable extraction and returns an opaque operation identifier.</summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_extract_start", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int StartExtraction(byte* packagePathUtf8, byte* destinationPathUtf8, ulong* operationId)
    {
        if (operationId == null) return StatusInvalidArgument;
        *operationId = 0;
        if (packagePathUtf8 == null || destinationPathUtf8 == null) return StatusInvalidArgument;

        string packagePath;
        string destinationPath;
        try
        {
            packagePath = ReadUtf8Z(packagePathUtf8);
            destinationPath = Path.GetFullPath(ReadUtf8Z(destinationPathUtf8));
        }
        catch (ArgumentException)
        {
            return StatusInvalidArgument;
        }
        catch
        {
            return StatusInvalidArgument;
        }

        string? parent = Path.GetDirectoryName(destinationPath);
        if (string.IsNullOrWhiteSpace(packagePath) || string.IsNullOrWhiteSpace(destinationPath)
            || !File.Exists(packagePath) || File.Exists(destinationPath) || Directory.Exists(destinationPath)
            || parent is null || !Directory.Exists(parent))
            return StatusInvalidArgument;

        long rawId = Interlocked.Increment(ref _nextExtractionId);
        if (rawId <= 0) return StatusBackendError;
        ulong id = (ulong)rawId;
        var operation = new ExtractionOperation();
        if (!Extractions.TryAdd(id, operation))
        {
            operation.Dispose();
            return StatusBackendError;
        }

        *operationId = id;
        try
        {
            _ = Task.Run(() => RunExtraction(operation, packagePath, destinationPath));
            return StatusOk;
        }
        catch
        {
            Extractions.TryRemove(id, out _);
            operation.Dispose();
            *operationId = 0;
            return StatusBackendError;
        }
    }

    /// <summary>Returns the current state of an extraction as a UTF-8 JSON response.</summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_extract_progress_json", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int GetExtractionProgressJson(ulong operationId, byte* output, int outputCapacity, int* requiredCapacity)
    {
        if (requiredCapacity == null) return StatusInvalidArgument;
        *requiredCapacity = 0;
        if (operationId == 0 || outputCapacity < 0 || (outputCapacity > 0 && output == null))
            return StatusInvalidArgument;
        if (!Extractions.TryGetValue(operationId, out ExtractionOperation? operation))
            return StatusOperationNotFound;

        return WriteJson(operation.Snapshot(), NativeJsonContext.Default.ExtractionProgressSnapshot,
            output, outputCapacity, requiredCapacity, StatusOk);
    }

    /// <summary>Requests cooperative cancellation of an extraction.</summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_extract_cancel", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int CancelExtraction(ulong operationId)
    {
        if (operationId == 0) return StatusInvalidArgument;
        if (!Extractions.TryGetValue(operationId, out ExtractionOperation? operation))
            return StatusOperationNotFound;
        operation.RequestCancellation();
        return StatusOk;
    }

    /// <summary>Waits for a terminal extraction state without allocating or serializing progress JSON.</summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_extract_wait_terminal", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int WaitForExtractionTerminal(ulong operationId, int timeoutMilliseconds)
    {
        if (operationId == 0 || timeoutMilliseconds < 0 || timeoutMilliseconds > 30_000)
            return StatusInvalidArgument;
        if (!Extractions.TryGetValue(operationId, out ExtractionOperation? operation))
            return StatusOperationNotFound;
        return operation.WaitForTerminal(timeoutMilliseconds) ? StatusOk : StatusOperationRunning;
    }

    /// <summary>Releases a terminal extraction operation. Running operations cannot be released.</summary>
    [UnmanagedCallersOnly(EntryPoint = "pwx_pkg_extract_release", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int ReleaseExtraction(ulong operationId)
    {
        if (operationId == 0) return StatusInvalidArgument;
        if (!Extractions.TryGetValue(operationId, out ExtractionOperation? operation))
            return StatusOperationNotFound;
        if (!operation.IsTerminal) return StatusOperationRunning;
        if (!Extractions.TryRemove(operationId, out ExtractionOperation? removed))
            return StatusOperationNotFound;
        removed.Dispose();
        return StatusOk;
    }

    private static void RunExtraction(ExtractionOperation operation, string packagePath, string destinationPath)
    {
        try
        {
            using (PkgPackage package = PkgPackage.Open(packagePath))
            {
                operation.BeginExtraction(package.GetExtractionSize(includeMetadata: true));
                package.ExtractTo(destinationPath, new ExtractionProgressSink(operation), operation.Token,
                    includeMetadata: true);
            }
            operation.MarkCompleted();
        }
        catch (OperationCanceledException)
        {
            operation.MarkCancelled();
        }
        catch (Exception error)
        {
            operation.MarkFailed(error.GetType().Name, error.Message);
        }
    }

    private static string ReadUtf8Z(byte* value)
    {
        int length = 0;
        while (length < MaximumPathBytes && value[length] != 0) length++;
        if (length == 0 || length == MaximumPathBytes)
            throw new ArgumentException("The path is empty or exceeds the UTF-8 path limit.");

        return Encoding.UTF8.GetString(new ReadOnlySpan<byte>(value, length));
    }

    private static PackageMetadata Project(PkgPackage package)
    {
        bool isMetadataOnly = package.IsMetadataOnly && !package.IsPatchImage;
        bool isPatch = package.IsPatchImage || (!package.IsMetadataOnly && IsPatch(package.ContentFlags));
        string kind = package.IsPatchImage ? "Patch PKG"
            : package.IsMetadataOnly ? "PS5 CNT metadata"
            : package.IsRetail ? "Retail PKG"
            : isPatch ? "Patch PKG"
            : "FPKG";

        return new PackageMetadata
        {
            Kind = kind,
            FileSize = package.FileSize,
            ContentId = package.ContentId,
            FormatVersion = isMetadataOnly ? null : package.FormatVersion,
            IsMetadataOnly = isMetadataOnly,
            IsPatch = isPatch,
            HeaderFlags = package.HeaderFlags,
            ContentType = package.ContentType,
            ContentFlags = package.ContentFlags,
            Entries = package.Entries.Select(entry => new PackageEntryMetadata
            {
                Id = entry.Id,
                Name = string.IsNullOrWhiteSpace(entry.Name) ? $"entry_0x{entry.Id:X4}.bin" : entry.Name,
                Size = checked((uint)entry.Size),
                IsEncrypted = entry.IsEncrypted
            }).ToArray(),
            Segments = package.Segments.Select(segment => new PackageSegmentMetadata
            {
                Name = segment.Name,
                Offset = segment.Offset,
                Size = segment.Size
            }).ToArray()
        };
    }

    private static bool IsPatch(uint contentFlags) =>
        (contentFlags & (0x00100000u | 0x00200000u | 0x40000000u)) != 0;

    private static int WriteJson<T>(T response, JsonTypeInfo<T> jsonTypeInfo, byte* output, int outputCapacity,
        int* requiredCapacity, int successStatus)
    {
        var writer = new LimitedBufferWriter(MaximumJsonResponseBytes - 1);
        try
        {
            using var jsonWriter = new Utf8JsonWriter(writer);
            JsonSerializer.Serialize(jsonWriter, response, jsonTypeInfo);
            jsonWriter.Flush();
        }
        catch (ResponseTooLargeException)
        {
            return StatusResponseTooLarge;
        }
        int jsonLength = writer.WrittenCount;
        int required = checked(jsonLength + 1);
        *requiredCapacity = required;
        if (output == null || outputCapacity < required) return StatusBufferTooSmall;

        writer.WrittenSpan.CopyTo(new Span<byte>(output, jsonLength));
        output[jsonLength] = 0;
        return successStatus;
    }

    private sealed class LimitedBufferWriter(int maximumCapacity) : IBufferWriter<byte>
    {
        private byte[] _buffer = new byte[Math.Min(4096, maximumCapacity)];
        private int _written;

        public void Advance(int count)
        {
            if (count < 0 || count > _buffer.Length - _written)
                throw new ArgumentOutOfRangeException(nameof(count));
            _written += count;
        }

        public Memory<byte> GetMemory(int sizeHint = 0)
        {
            EnsureCapacity(sizeHint);
            return _buffer.AsMemory(_written);
        }

        public Span<byte> GetSpan(int sizeHint = 0)
        {
            EnsureCapacity(sizeHint);
            return _buffer.AsSpan(_written);
        }

        public int WrittenCount => _written;
        public ReadOnlySpan<byte> WrittenSpan => _buffer.AsSpan(0, _written);

        private void EnsureCapacity(int sizeHint)
        {
            if (sizeHint < 0) throw new ArgumentOutOfRangeException(nameof(sizeHint));
            sizeHint = Math.Max(sizeHint, 1);
            int required = checked(_written + sizeHint);
            if (required > maximumCapacity) throw new ResponseTooLargeException();
            if (required <= _buffer.Length) return;

            int doubled = _buffer.Length <= maximumCapacity / 2 ? _buffer.Length * 2 : maximumCapacity;
            int capacity = Math.Max(required, doubled);
            Array.Resize(ref _buffer, capacity);
        }
    }

    private sealed class ResponseTooLargeException : Exception { }

    private sealed class ExtractionProgressSink(ExtractionOperation operation) : IProgress<PkgExtractProgress>
    {
        public void Report(PkgExtractProgress value) => operation.Report(value);
    }

    private sealed class ExtractionOperation : IDisposable
    {
        private readonly object _gate = new();
        private readonly CancellationTokenSource _cancellation = new();
        private readonly TaskCompletionSource<bool> _terminalSignal = new(TaskCreationOptions.RunContinuationsAsynchronously);
        private string _state = "preparing";
        private long _completedBytes;
        private long _totalBytes;
        private string _currentPath = string.Empty;
        private string? _errorType;
        private string? _message;

        public CancellationToken Token => _cancellation.Token;
        public bool IsTerminal
        {
            get
            {
                lock (_gate) return _state is "completed" or "cancelled" or "failed";
            }
        }

        public bool WaitForTerminal(int timeoutMilliseconds) => _terminalSignal.Task.Wait(timeoutMilliseconds);

        public void BeginExtraction(long totalBytes)
        {
            lock (_gate)
            {
                _state = "extracting";
                _totalBytes = totalBytes;
            }
        }

        public void Report(PkgExtractProgress progress)
        {
            lock (_gate)
            {
                _state = "extracting";
                _completedBytes = progress.CompletedBytes;
                _totalBytes = progress.TotalBytes;
                _currentPath = progress.CurrentPath;
            }
        }

        public void MarkCompleted()
        {
            lock (_gate)
            {
                _completedBytes = _totalBytes;
                _currentPath = string.Empty;
                _state = "completed";
            }
            _terminalSignal.TrySetResult(true);
        }

        public void MarkCancelled()
        {
            lock (_gate)
            {
                _currentPath = string.Empty;
                _state = "cancelled";
            }
            _terminalSignal.TrySetResult(true);
        }

        public void MarkFailed(string errorType, string message)
        {
            lock (_gate)
            {
                _errorType = errorType;
                _message = message;
                _currentPath = string.Empty;
                _state = "failed";
            }
            _terminalSignal.TrySetResult(true);
        }

        public void RequestCancellation()
        {
            try { _cancellation.Cancel(); }
            catch (ObjectDisposedException) { }
        }

        public ExtractionProgressSnapshot Snapshot()
        {
            lock (_gate)
            {
                return new ExtractionProgressSnapshot
                {
                    State = _state,
                    CompletedBytes = _completedBytes,
                    TotalBytes = _totalBytes,
                    CurrentPath = _currentPath,
                    ErrorType = _errorType,
                    Message = _message
                };
            }
        }

        public void Dispose() => _cancellation.Dispose();
    }
}

internal sealed class PackageMetadataResponse
{
    public bool Ok { get; init; }
    public PackageMetadata? Package { get; init; }
    public string? ErrorType { get; init; }
    public string? Message { get; init; }
}

internal sealed class PackageMetadata
{
    public string Kind { get; init; } = string.Empty;
    public long FileSize { get; init; }
    public string ContentId { get; init; } = string.Empty;
    public ushort? FormatVersion { get; init; }
    public bool IsMetadataOnly { get; init; }
    public bool IsPatch { get; init; }
    public uint HeaderFlags { get; init; }
    public uint ContentType { get; init; }
    public uint ContentFlags { get; init; }
    public IReadOnlyList<PackageEntryMetadata> Entries { get; init; } = [];
    public IReadOnlyList<PackageSegmentMetadata> Segments { get; init; } = [];
}

internal sealed class PackageEntryMetadata
{
    public uint Id { get; init; }
    public string Name { get; init; } = string.Empty;
    public uint Size { get; init; }
    public bool IsEncrypted { get; init; }
}

internal sealed class PackageSegmentMetadata
{
    public string Name { get; init; } = string.Empty;
    public long Offset { get; init; }
    public long Size { get; init; }
}

internal sealed class PackageFilesystemResponse
{
    public bool Ok { get; init; }
    public PackageFilesystem? Filesystem { get; init; }
    public string? ErrorType { get; init; }
    public string? Message { get; init; }
}

internal sealed class PackageFilesystem
{
    public IReadOnlyList<PackageFileMetadata> Files { get; init; } = [];
    public IReadOnlyList<string> Directories { get; init; } = [];
    public long TotalBytes { get; init; }
}

internal sealed class PackageFileMetadata
{
    public string Path { get; init; } = string.Empty;
    public long Size { get; init; }
}

internal sealed class ExtractionProgressSnapshot
{
    public string State { get; init; } = "preparing";
    public long CompletedBytes { get; init; }
    public long TotalBytes { get; init; }
    public string CurrentPath { get; init; } = string.Empty;
    public string? ErrorType { get; init; }
    public string? Message { get; init; }
}

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase)]
[JsonSerializable(typeof(PackageMetadataResponse))]
[JsonSerializable(typeof(PackageFilesystemResponse))]
[JsonSerializable(typeof(ExtractionProgressSnapshot))]
internal partial class NativeJsonContext : JsonSerializerContext
{
}
