#include <ksarm64.h>

;; The runtime always assembles Control Flow Guard variants of its dispatch helpers.
;; The MSVC CRT provides the guard function pointers they reference; for images that are
;; not built with /guard:cf, the pointers target no-op helpers. Provide the same no-op behavior.

    TEXTAREA

    LEAF_ENTRY ShcrtGuardCheckIcallNop, _TEXT
    ret
    LEAF_END ShcrtGuardCheckIcallNop

    ;; Runtime/arm64/DispatchResolve.asm passes the dispatch target in x9.
    LEAF_ENTRY ShcrtGuardDispatchIcallNop, _TEXT
    br      x9
    LEAF_END ShcrtGuardDispatchIcallNop

    AREA    |.rdata|, DATA, READONLY, ALIGN=3

    EXPORT  __guard_check_icall_fptr
    EXPORT  __guard_dispatch_icall_fptr

__guard_check_icall_fptr
    DCQ     ShcrtGuardCheckIcallNop
__guard_dispatch_icall_fptr
    DCQ     ShcrtGuardDispatchIcallNop

    END
