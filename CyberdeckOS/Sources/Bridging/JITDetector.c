#include "JITDetector.h"

#if defined(__APPLE__)
#include <sys/types.h>
#include <unistd.h>

#define CYBER_CS_OPS_STATUS 0U
#define CYBER_CS_DEBUGGED   0x10000000U

extern int csops(pid_t pid, unsigned int ops, void *useraddr, size_t usersize);

uint32_t cyber_get_cs_flags(void) {
    uint32_t flags = 0;
    if (csops(getpid(), CYBER_CS_OPS_STATUS, &flags, sizeof(flags)) == 0) {
        return flags;
    }
    return 0;
}

bool cyber_is_jit_enabled(void) {
    return (cyber_get_cs_flags() & CYBER_CS_DEBUGGED) != 0;
}

#else

uint32_t cyber_get_cs_flags(void) {
    return 0;
}

bool cyber_is_jit_enabled(void) {
    return false;
}

#endif
