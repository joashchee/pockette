; MIDICHK.COM: Pockette's MIDI check for a DOS program's view of MIDI (docs/MIDI-CHECK.md). Original, public domain (CC0).
; nasm -f bin -o MIDICHK.COM midichk.asm   (tools/midi-check/build.sh)
; Talks to the MPU-401 at 330h/331h the way a DOS game does: reset (FFh) and UART mode (3Fh) with their acknowledgements, a short test
; of output (a General MIDI reset, a C major chord, a drum on channel 10, all notes off: 35 bytes), then listens for MIDI input for N seconds
; (the command line, 10 by default; any key ends it), both through IRQ 9 (the handler) and by polling, so a host that has data but never
; raises the interrupt is told apart. Writes MIDIRES.TXT in the current folder (the program's C:) and shows the same on the screen.
cpu 386
org 100h

MPU_D   equ 330h
MPU_S   equ 331h
BUFMAX  equ 24

start:
        cld
        mov si, 81h                 ; the command tail: seconds to listen
        xor bx, bx
        xor cx, cx                  ; cx: digits seen
.skip:  mov al, [si]
        inc si
        cmp al, ' '
        je .skip
.dig:   sub al, '0'
        cmp al, 9
        ja .done
        mov ah, 0
        imul bx, bx, 10
        add bx, ax
        inc cx
        mov al, [si]
        inc si
        jmp .dig
.done:  jcxz .dflt
        cmp bx, 600
        jbe .setsec
        mov bx, 600
.setsec: mov [secs], bx
        jmp .go
.dflt:  mov word [secs], 10
.go:
        mov dx, msg_start
        mov ah, 9
        int 21h
        ; reset, then UART mode, each answered with FEh
        mov al, 0FFh
        call mpu_cmd
        call wait_ack
        jc .noreset
        mov byte [reset_ack], 1
.noreset:
        mov al, 3Fh
        call mpu_cmd
        call wait_ack
        jc .nouart
        mov byte [uart_ack], 1
.nouart:
        ; output: the test messages, with pauses to hear them
        mov si, out_table
.msg:   movzx cx, byte [si]
        inc si
        jcxz .outdone
.byte:  lodsb
        call mpu_put
        loop .byte
        movzx bx, byte [si]         ; the pause after it, in 1/18 s
        inc si
        call delay
        jmp .msg
.outdone:
        ; input: IRQ 9 (INT 71h), slave PIC input 1, and the cascade input on the master
        mov dx, msg_listen
        mov ah, 9
        int 21h
        mov ax, 3571h
        int 21h
        mov [old71], bx
        mov [old71+2], es
        push cs
        pop es                      ; INT 21h/35h left ES at the vector's segment
        mov dx, irq9
        mov ax, 2571h
        int 21h
        cli
        in al, 0A1h
        mov [pic2], al
        and al, 0FDh
        out 0A1h, al
        in al, 21h
        mov [pic1], al
        and al, 0FBh
        out 21h, al
        sti
        movzx eax, word [secs]
        imul eax, eax, 18
        mov [want], eax
        call ticks
        mov [t0], eax
.listen:
        mov dx, MPU_S
        in al, dx
        test al, 80h
        jnz .nodata
        mov dx, MPU_D
        in al, dx
        inc word [polled]
        call store
.nodata:
        mov ah, 1
        int 16h
        jnz .key
        call ticks
        sub eax, [t0]
        cmp eax, [want]
        jb .listen
        jmp .stop
.key:   xor ah, ah
        int 16h
.stop:  cli
        mov al, [pic1]
        out 21h, al
        mov al, [pic2]
        out 0A1h, al
        sti
        push ds
        lds dx, [old71]
        mov ax, 2571h
        int 21h
        pop ds
        ; the report
        mov di, outbuf
        mov si, s_head
        call puts
        mov si, s_reset
        call puts
        movzx ax, byte [reset_ack]
        call put_dec
        mov si, s_uart
        call puts
        movzx ax, byte [uart_ack]
        call put_dec
        mov si, s_sent
        call puts
        mov ax, [sent]
        call put_dec
        mov si, s_inb
        call puts
        mov ax, [inbytes]
        call put_dec
        mov si, s_as
        call puts
        mov ax, [asense]
        call put_dec
        mov si, s_irq
        call puts
        mov ax, [irqs]
        call put_dec
        mov si, s_poll
        call puts
        mov ax, [polled]
        call put_dec
        mov si, s_first
        call puts
        mov cx, [inlen]
        mov si, inbuf
        jcxz .nofirst
.fh:    lodsb
        call put_hex
        mov byte [di], ' '
        inc di
        loop .fh
        dec di                      ; no space after the last
.nofirst:
        mov word [di], 0A0Dh
        add di, 2
        mov si, s_end
        call puts
        sub di, outbuf
        mov [outlen], di
        ; the screen, then MIDIRES.TXT
        mov bx, 1
        call write_out
        mov ah, 3Ch
        xor cx, cx
        mov dx, fname
        int 21h
        jc .exit
        mov bx, ax
        push bx
        call write_out
        pop bx
        mov ah, 3Eh
        int 21h
.exit:  mov ax, 4C00h
        int 21h

write_out:                          ; bx = handle
        mov ah, 40h
        mov cx, [outlen]
        mov dx, outbuf
        int 21h
        ret

ticks:                              ; eax = the BIOS clock (18.2 a second)
        push es
        xor ax, ax
        mov es, ax
        mov eax, [es:46Ch]
        pop es
        ret

delay:                              ; bx = ticks to wait
        push eax
        movzx ebx, bx
        call ticks
        mov [t1], eax
.w:     call ticks
        sub eax, [t1]
        cmp eax, ebx
        jb .w
        pop eax
        ret

mpu_cmd:                            ; al = command byte, once the port takes it
        push ax
        mov cx, 0FFFFh
.w:     mov dx, MPU_S
        in al, dx
        test al, 40h
        jz .go
        loop .w
.go:    pop ax
        mov dx, MPU_S
        out dx, al
        ret

mpu_put:                            ; al = data byte
        push ax
        push cx
        mov cx, 0FFFFh
.w:     mov dx, MPU_S
        in al, dx
        test al, 40h
        jz .go
        loop .w
.go:    pop cx
        pop ax
        mov dx, MPU_D
        out dx, al
        inc word [sent]
        ret

wait_ack:                           ; carry clear when FEh came within a second
        call ticks
        mov [t1], eax
.l:     mov dx, MPU_S
        in al, dx
        test al, 80h
        jnz .no
        mov dx, MPU_D
        in al, dx
        cmp al, 0FEh
        je .ok
.no:    call ticks
        sub eax, [t1]
        cmp eax, 18
        jb .l
        stc
        ret
.ok:    clc
        ret

store:                              ; al = a byte that came in (kept: 24 of them; active sensing, FEh, only counted)
        push bx
        cmp al, 0FEh
        jne .d
        inc word [asense]
        jmp .r
.d:     inc word [inbytes]
        mov bx, [inlen]
        cmp bx, BUFMAX
        jae .r
        mov [inbuf + bx], al
        inc word [inlen]
.r:     pop bx
        ret

irq9:                               ; the MPU-401's interrupt: take what is waiting, end the interrupt on both controllers
        push ax
        push bx
        push cx
        push dx
        push ds
        mov ax, cs
        mov ds, ax
        inc word [irqs]
        mov cx, 256
.n:     mov dx, MPU_S
        in al, dx
        test al, 80h
        jnz .e
        mov dx, MPU_D
        in al, dx
        call store
        loop .n
.e:     mov al, 20h
        out 0A0h, al
        out 20h, al
        pop ds
        pop dx
        pop cx
        pop bx
        pop ax
        iret

puts:                               ; si = zero-ended text, to [di]
.l:     lodsb
        test al, al
        jz .e
        stosb
        jmp .l
.e:     ret

put_dec:                            ; ax, in decimal, to [di]
        push bx
        push cx
        push dx
        mov bx, 10
        xor cx, cx
.a:     xor dx, dx
        div bx
        push dx
        inc cx
        test ax, ax
        jnz .a
.b:     pop dx
        add dl, '0'
        mov [di], dl
        inc di
        loop .b
        pop dx
        pop cx
        pop bx
        ret

put_hex:                            ; al, as two hex digits, to [di]
        push ax
        shr al, 4
        call .n
        pop ax
        and al, 0Fh
.n:     add al, '0'
        cmp al, '9'
        jbe .s
        add al, 7
.s:     mov [di], al
        inc di
        ret

fname       db 'MIDIRES.TXT', 0
msg_start   db 'MIDICHK: MPU-401 at 330h', 13, 10, '$'
msg_listen  db 'Sending a chord. Now play the device (any key stops).', 13, 10, '$'
s_head      db 'pockette midi check 1', 13, 10, 0
s_reset     db 'reset_ack=', 0
s_uart      db 13, 10, 'uart_ack=', 0
s_sent      db 13, 10, 'out_bytes=', 0
s_inb       db 13, 10, 'in_bytes=', 0
s_as        db 13, 10, 'in_active_sensing=', 0
s_irq       db 13, 10, 'in_irq=', 0
s_poll      db 13, 10, 'in_polled=', 0
s_first     db 13, 10, 'in_first=', 0
s_end       db 'end', 13, 10, 0
; length, bytes, pause (1/18 s); a zero length ends
out_table:
        db 6, 0F0h, 7Eh, 7Fh, 09h, 01h, 0F7h, 9        ; General MIDI reset (SysEx)
        db 2, 0C0h, 00h, 1                             ; program 0 on channel 1
        db 9, 90h, 3Ch, 64h, 90h, 40h, 64h, 90h, 43h, 64h, 18   ; C major
        db 9, 80h, 3Ch, 40h, 80h, 40h, 40h, 80h, 43h, 40h, 2
        db 3, 99h, 24h, 7Fh, 9                         ; kick on channel 10
        db 3, 89h, 24h, 40h, 1
        db 3, 0B0h, 7Bh, 00h, 1                        ; all notes off
        db 0

secs        dw 10
reset_ack   db 0
uart_ack    db 0
sent        dw 0
inbytes     dw 0
asense      dw 0
irqs        dw 0
polled      dw 0
inlen       dw 0
pic1        db 0
pic2        db 0
outlen      dw 0
old71       dd 0
want        dd 0
t0          dd 0
t1          dd 0
inbuf       times BUFMAX db 0
outbuf      times 400 db 0
