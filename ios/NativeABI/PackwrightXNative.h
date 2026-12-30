#ifndef PACKWRIGHT_X_NATIVE_H
#define PACKWRIGHT_X_NATIVE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// ABI version 1. Functions use the C calling convention and UTF-8 strings.
int32_t pwx_abi_version(void);

// Returns 0 on success, 1 when outputCapacity is too small, 2 for invalid arguments,
// and 3 when package parsing failed. requiredCapacity includes the trailing NUL byte.
// On status 0 or 3, output contains a UTF-8 JSON response when the supplied buffer fits.
int32_t pwx_pkg_read_metadata_json(const char *pathUtf8,
                                  uint8_t *output,
                                  int32_t outputCapacity,
                                  int32_t *requiredCapacity);

#ifdef __cplusplus
}
#endif

#endif
