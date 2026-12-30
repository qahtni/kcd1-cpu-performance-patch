; The same as the assembler part of crosshair.c, for Microsoft's ml64 (build.bat).
; Keeps the four argument registers and xmm1, asks cross_decide, then goes on to the game's function or returns.
extern cross_decide:proc
extern cross_tramp:qword
.code
cross_stub proc frame
        push rcx
        .allocstack 8
        push rdx
        .allocstack 8
        push r8
        .allocstack 8
        push r9
        .allocstack 8
        sub rsp, 38h
        .allocstack 38h
        .endprolog
        movups xmmword ptr [rsp+20h], xmm1
        call cross_decide
        movups xmm1, xmmword ptr [rsp+20h]
        test eax, eax
        jz skip
        add rsp, 38h
        pop r9
        pop r8
        pop rdx
        pop rcx
        jmp cross_tramp
skip:
        add rsp, 38h
        pop r9
        pop r8
        pop rdx
        pop rcx
        ret
cross_stub endp
end
