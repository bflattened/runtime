;; The runtime always assembles Control Flow Guard variants of its dispatch helpers.
;; The MSVC CRT provides the guard function pointers they reference; for images that are
;; not built with /guard:cf, the pointers target no-op helpers. Provide the same no-op behavior.

.code

ShcrtGuardCheckIcallNop proc
        ret
ShcrtGuardCheckIcallNop endp

ShcrtGuardDispatchIcallNop proc
        jmp     rax
ShcrtGuardDispatchIcallNop endp

.const

PUBLIC __guard_check_icall_fptr
PUBLIC __guard_dispatch_icall_fptr

__guard_check_icall_fptr    dq ShcrtGuardCheckIcallNop
__guard_dispatch_icall_fptr dq ShcrtGuardDispatchIcallNop

end
