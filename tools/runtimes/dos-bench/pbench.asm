; PBENCH.COM: Pockette_Bench for the DOS runtime (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
; nasm -f bin -o PBENCH.COM pbench.asm   (tools/runtimes/dos-bench/build.sh)
; Runs by itself and quits: four phases of moving 4x4 boxes (0, 50, 200, 800) in mode 13h, drawn into a back buffer and copied to the
; screen each frame, about 5 s each (91 BIOS ticks), then a 1 s CPU loop. Writes BENCH.TXT in the current folder (the program's C:) in the
; "pockette runtime bench 1" form; fps10 is frames a second times ten (the BIOS clock ticks 18.2 times a second). Esc ends it early.
cpu 386
org 100h

PHASE_TICKS equ 91
MAXOBJ      equ 800

start:
        mov ax, cs
        add ax, 1000h
        mov [bufseg], ax            ; the back buffer: 64 KB after the program
        mov ax, 0013h
        int 10h
        xor si, si                  ; phase index
.phase:
        mov bx, si
        shl bx, 1
        mov ax, [phases + bx]
        mov [nobj], ax
        call init_objs
        mov dword [frames], 0
        call ticks
        mov [t0], eax
.frame:
        call draw_frame
        inc dword [frames]
        mov ah, 1
        int 16h
        jz .nokey
        xor ah, ah
        int 16h
        cmp al, 27
        jne .nokey
        mov byte [why], 'e'
        call ticks
        sub eax, [t0]
        call record
        jmp finish
.nokey:
        call ticks
        sub eax, [t0]
        cmp eax, PHASE_TICKS
        jb .frame
        call record
        inc si
        cmp si, 4
        jb .phase
        ; the CPU loop: iterations of a fixed integer sum in 18 ticks
        call ticks
        mov [t0], eax
        xor ecx, ecx
.wait:  call ticks                  ; start on a tick edge
        cmp eax, [t0]
        je .wait
        mov [t0], eax
        xor edi, edi
.cpu:   mov edx, 1000
.inner: add ecx, edx
        rol ecx, 3
        dec edx
        jnz .inner
        inc edi
        call ticks
        sub eax, [t0]
        cmp eax, 18
        jb .cpu
        mov [cpuloops], edi
finish:
        mov ax, 0003h
        int 10h
        call write_report
        mov ax, 4c00h
        int 21h

; eax = BIOS ticks since midnight
ticks:
        push cx
        push dx
        xor ah, ah
        int 1ah
        mov ax, cx
        shl eax, 16
        mov ax, dx
        pop dx
        pop cx
        ret

; record: eax = ticks of the phase just run; stores frames and ticks for phase si
record:
        mov bx, si
        shl bx, 3
        mov [res + bx], eax
        mov edx, [frames]
        mov [res + bx + 4], edx
        inc word [nres]
        ret

init_objs:
        mov cx, [nobj]
        xor bx, bx
        xor di, di
.l:     jcxz .done
        mov ax, di
        imul ax, 37
        xor dx, dx
        push cx
        mov cx, 316
        div cx
        mov [ox + bx], dx
        mov ax, di
        imul ax, 53
        xor dx, dx
        mov cx, 196
        div cx
        pop cx
        mov [oy + bx], dx
        mov ax, di
        and ax, 3
        sub ax, 2
        jnz .dx
        inc ax
.dx:    mov [odx + bx], ax
        mov ax, di
        and ax, 1
        shl ax, 1
        dec ax
        mov [ody + bx], ax
        add bx, 2
        inc di
        dec cx
        jmp .l
.done:  ret

draw_frame:
        push si
        push es
        mov es, [bufseg]
        xor di, di
        mov eax, 01010101h          ; clear to colour 1
        mov cx, 16000
        rep stosd
        mov cx, [nobj]
        xor bx, bx
.o:     jcxz .copy
        mov ax, [ox + bx]
        add ax, [odx + bx]
        cmp ax, 316
        jb .xok
        neg word [odx + bx]
        mov ax, [ox + bx]
.xok:   mov [ox + bx], ax
        mov dx, [oy + bx]
        add dx, [ody + bx]
        cmp dx, 196
        jb .yok
        neg word [ody + bx]
        mov dx, [oy + bx]
.yok:   mov [oy + bx], dx
        ; di = y*320 + x
        mov di, dx
        shl di, 6
        shl dx, 8
        add di, dx
        add di, ax
        mov al, bl
        shr al, 1
        and al, 15
        or al, 32
        mov ah, al
        mov dx, ax
        shl eax, 16
        mov ax, dx
        mov dx, 4
.row:   mov [es:di], eax
        add di, 320
        dec dx
        jnz .row
        add bx, 2
        dec cx
        jmp .o
.copy:  push ds
        mov ds, [cs:bufseg]
        mov ax, 0a000h
        mov es, ax
        xor si, si
        xor di, di
        mov cx, 16000
        rep movsd
        pop ds
        pop es
        pop si
        ret

; text output into outbuf; di = write position
puts:   ; ds:si = zero-terminated
        lodsb
        or al, al
        jz .r
        stosb
        jmp puts
.r:     ret
putu:   ; eax = unsigned number
        push ebx
        push ecx
        push edx
        mov ebx, 10
        xor ecx, ecx
.d:     xor edx, edx
        div ebx
        push dx
        inc cx
        or eax, eax
        jnz .d
.p:     pop ax
        add al, '0'
        stosb
        loop .p
        pop edx
        pop ecx
        pop ebx
        ret

write_report:
        push ds
        pop es
        mov di, outbuf
        mov si, s_head
        call puts
        cmp byte [why], 'e'
        jne .done_word
        mov si, s_escape
        jmp .w
.done_word:
        mov si, s_done
.w:     call puts
        xor bx, bx
        xor cx, cx
.ph:    cmp cx, [nres]
        jae .cpu
        mov si, s_phase
        call puts
        push bx
        mov bx, cx
        shl bx, 1
        movzx eax, word [phases + bx]
        pop bx
        call putu
        mov si, s_frames
        call puts
        mov eax, [res + bx + 4]
        call putu
        mov si, s_ticks
        call puts
        mov eax, [res + bx]
        call putu
        mov si, s_fps
        call puts
        mov eax, [res + bx + 4]     ; fps10 = frames * 182 / ticks
        imul eax, 182
        xor edx, edx
        mov esi, [res + bx]
        or esi, esi
        jnz .div
        inc esi
.div:   div esi
        call putu
        mov al, 13
        stosb
        mov al, 10
        stosb
        add bx, 8
        inc cx
        jmp .ph
.cpu:   mov si, s_cpu
        call puts
        mov eax, [cpuloops]
        call putu
        mov si, s_end
        call puts
        ; create BENCH.TXT and write outbuf..di
        mov cx, di
        sub cx, outbuf
        push cx
        mov ah, 3ch
        xor cx, cx
        mov dx, fname
        int 21h
        pop cx
        jc .screen
        mov bx, ax
        mov ah, 40h
        mov dx, outbuf
        int 21h
        mov ah, 3eh
        int 21h
.screen:                            ; and on the screen
        mov byte [di], '$'
        mov ah, 9
        mov dx, outbuf
        int 21h
        ret

phases   dw 0, 50, 200, 800
fname    db "BENCH.TXT", 0
s_head   db "# pockette runtime bench 1", 13, 10, "runtime: DOS (DOSBox Staging, from the launcher's log)", 13, 10
         db "game: Pockette_Bench (DOS, PBENCH.COM)", 13, 10, "screen: 320x200 mode 13h", 13, 10, "ended: ", 0
s_done   db "done", 13, 10, 0
s_escape db "escape", 13, 10, 0
s_phase  db "phase objects=", 0
s_frames db " frames=", 0
s_ticks  db " ticks=", 0
s_fps    db " fps10=", 0
s_cpu    db "cpu_loops_1s: ", 0
s_end    db 13, 10, "end", 13, 10, 0
why      db 'd'

section .bss
bufseg   resw 1
nobj     resw 1
nres     resw 1
frames   resd 1
t0       resd 1
cpuloops resd 1
res      resd 8
ox       resw MAXOBJ
oy       resw MAXOBJ
odx      resw MAXOBJ
ody      resw MAXOBJ
outbuf   resb 1024
