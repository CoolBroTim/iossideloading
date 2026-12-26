#ifndef JITDetector_h
#define JITDetector_h

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Returns true if the current process has the Darwin CS_DEBUGGED (0x10000000) code-signing flag active
/// (e.g. launched via StikDebug / LiveContainer "Launch with JIT").
bool cyber_is_jit_enabled(void);

/// Returns the raw Darwin csops(CS_OPS_STATUS) flags for diagnostics, or 0 if unavailable.
uint32_t cyber_get_cs_flags(void);

#ifdef __cplusplus
}
#endif

#endif /* JITDetector_h */
