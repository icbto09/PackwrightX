#ifndef PACKWRIGHT_X_NATIVE_H
#define PACKWRIGHT_X_NATIVE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// ABI version 3. Functions use the C calling convention and UTF-8 strings.
int32_t pwx_abi_version(void);

// Returns 0 on success, 1 when outputCapacity is too small, 2 for invalid arguments,
// and 3 when package parsing failed. requiredCapacity includes the trailing NUL byte.
// On status 0 or 3, output contains a UTF-8 JSON response when the supplied buffer fits.
int32_t pwx_pkg_read_metadata_json(const char *pathUtf8,
                                  uint8_t *output,
                                  int32_t outputCapacity,
                                  int32_t *requiredCapacity);

// ABI 3: inspect the package's inner PFS filesystem and return all paths, file sizes,
// directory names, and total regular-file bytes as a UTF-8 JSON envelope.
int32_t pwx_pkg_inspect_files_json(const char *pathUtf8,
                                  uint8_t *output,
                                  int32_t outputCapacity,
                                  int32_t *requiredCapacity);

// ABI 3: begin extraction to a destination path that must not yet exist. Poll progress
// until state is completed, cancelled, or failed. All paths are NUL-terminated UTF-8.
int32_t pwx_pkg_extract_start(const char *packagePathUtf8,
                             const char *destinationPathUtf8,
                             uint64_t *operationId);
int32_t pwx_pkg_extract_progress_json(uint64_t operationId,
                                     uint8_t *output,
                                     int32_t outputCapacity,
                                     int32_t *requiredCapacity);
int32_t pwx_pkg_extract_cancel(uint64_t operationId);
// Wait at most 30,000 ms; returns 0 when terminal, 5 when the timeout expires.
int32_t pwx_pkg_extract_wait_terminal(uint64_t operationId, int32_t timeoutMilliseconds);

// Status 4 means the operation id is unknown. Status 5 means the operation is still running.
// Status 6 means a JSON response exceeded the fixed 64 MiB response limit (JSON functions only).
int32_t pwx_pkg_extract_release(uint64_t operationId);

#ifdef __cplusplus
}
#endif

#endif
