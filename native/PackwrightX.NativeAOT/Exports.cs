using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Packwright.Pkg.Reader;

namespace PackwrightX.NativeAot;

/// <summary>C-compatible entry points used by the SwiftUI application.</summary>
public static unsafe class Exports
{
    private const int StatusOk = 0;
    private const int StatusBufferTooSmall = 1;
    private const int StatusInvalidArgument = 2;
    private const int StatusBackendError = 3;
    private const int MaximumPathBytes = 32 * 1024;

    [UnmanagedCallersOnly(EntryPoint = "pwx_abi_version", CallConvs = new[] { typeof(CallConvCdecl) })]
    public static int AbiVersion() => 1;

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

            var response = new PackageMetadataResponse
            {
                Ok = true,
                Package = metadata
            };

            return WriteJson(response, output, outputCapacity, requiredCapacity, StatusOk);
        }
        catch (Exception error)
        {
            var response = new PackageMetadataResponse
            {
                Ok = false,
                ErrorType = error.GetType().Name,
                Message = error.Message
            };
            return WriteJson(response, output, outputCapacity, requiredCapacity, StatusBackendError);
        }
    }

    private static string ReadUtf8Z(byte* value)
    {
        int length = 0;
        while (length < MaximumPathBytes && value[length] != 0) length++;
        if (length == 0 || length == MaximumPathBytes)
            throw new ArgumentException("The package path is empty or exceeds the UTF-8 path limit.");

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

    private static int WriteJson(PackageMetadataResponse response, byte* output, int outputCapacity,
        int* requiredCapacity, int successStatus)
    {
        byte[] json = JsonSerializer.SerializeToUtf8Bytes(response, NativeJsonContext.Default.PackageMetadataResponse);
        int required = checked(json.Length + 1);
        *requiredCapacity = required;
        if (output == null || outputCapacity < required) return StatusBufferTooSmall;

        json.CopyTo(new Span<byte>(output, outputCapacity));
        output[json.Length] = 0;
        return successStatus;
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

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase)]
[JsonSerializable(typeof(PackageMetadataResponse))]
internal partial class NativeJsonContext : JsonSerializerContext
{
}
