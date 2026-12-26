INCLUDE "emu8086.inc"
name "GET OUT"

org 100h

; Grid dimensions: 15 rows x 21 columns = 315 bytes
ROWS        equ 15
COLS        equ 21
GRID_SIZE   equ ROWS * COLS
TIME_LIMIT  equ 280          ; 280 seconds countdown

; Keyboard scan codes (AH from INT 16h)
KEY_UP      equ 48h
KEY_DOWN    equ 50h
KEY_LEFT    equ 4bh
KEY_RIGHT   equ 4dh
KEY_ESC     equ 01h

; Tile codes in active_maze
TILE_EMPTY  equ 0
TILE_WALL   equ 1
TILE_KEY    equ 2
TILE_TRAP   equ 3
TILE_EXIT   equ 4

jmp main

.data
title_msg   db "==================== PROJECT: GET OUT ====================", 0dh, 0ah
            db "Rules:", 0dh, 0ah
            db " - Move with ARROW KEYS (ESC to quit).", 0dh, 0ah
            db " - Collect KEY (K): +1 Life, +1 Key.", 0dh, 0ah
            db " - Hit TRAP (T): -1 Life. Game Over if Life reaches -1!", 0dh, 0ah
            db " - EXIT (E) unlocks when Life >= 1 OR Keys >= 1.", 0dh, 0ah
            db " - Beat the 80-second timer in as few steps as possible!", 0dh, 0ah, 0ah
            db "Select Difficulty:", 0dh, 0ah
            db "  [1] Easy   (Random Easy 1 / Easy 2)", 0dh, 0ah
            db "  [2] Medium (Random Medium 1 / Medium 2)", 0dh, 0ah
            db "  [3] Hard   (Random Hard 1 / Hard 2)", 0dh, 0ah
            db "Choice (1-3): $"

str_easy    db "EASY$"
str_med     db "MEDIUM$"
str_hard    db "HARD$"
str_v1      db " (Map 1)$"
str_v2      db " (Map 2)$"

str_life    db "Life Points : $"
str_keys    db "Keys Found  : $"
str_steps   db "Total Steps : $"
str_time    db "Time Left   : $"
str_pos     db "Position    : $"
str_exit_lk db "Exit Status : LOCKED (Need Key or Life>=1)$"
str_exit_un db "Exit Status : UNLOCKED! Reach 'E'!       $"
str_status  db "Status      : $"
str_win     db "YOU ESCAPED! VICTORY!$"
str_dead    db "GAME OVER! Life reached -1!$"
str_timeout db "GAME OVER! Time ran out (80s)!$"
str_quit    db "Game exited by player.$"
str_locked_msg db "Exit is LOCKED! Get a Key (K) or Life >= 1.$"

; Active runtime state
active_maze db GRID_SIZE dup(0)
player_r    db 0
player_c    db 0
life_pts    dw 0            ; Signed: starts at 0, game over at -1
keys_cnt    dw 0
steps_cnt   dw 0
diff_choice db 1            ; 1=Easy, 2=Medium, 3=Hard
variant_num db 1            ; 1 or 2

start_tick_lo dw 0
start_tick_hi dw 0
time_left     dw TIME_LIMIT
end_reason    db 0          ; 0=none, 1=win, 2=life -1, 3=timeout, 4=quit
info_line     db 42 dup(' '), "$"

; -------------------------------------------------------------------------
; 2 EASY MAZES (15x21) - Diamond/cross inspired layouts, 2 Keys, 1 Trap
; -------------------------------------------------------------------------
easy1 db 1,1,1,1,1,1,1,1,1,1,4,1,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,0,0,0,3,0,0,0,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,0,0,1,0,1,0,1,0,0,1,1,1,1,1,1
      db 1,1,1,1,0,0,0,1,1,0,0,0,1,1,0,0,0,1,1,1,1
      db 1,1,1,0,0,1,0,0,0,0,2,0,0,0,0,1,0,0,1,1,1
      db 1,1,0,0,1,1,1,0,1,0,1,0,1,0,1,1,1,0,0,1,1
      db 1,0,0,1,1,0,0,0,1,0,0,0,1,0,0,0,1,1,0,0,1
      db 1,1,0,0,1,1,1,0,1,0,1,0,1,0,1,1,1,0,0,1,1
      db 1,1,1,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,1,1,1
      db 1,1,1,1,0,0,0,1,1,0,1,0,1,1,0,0,0,1,1,1,1
      db 1,1,1,1,1,1,0,0,1,0,2,0,1,0,0,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,0,0,0,0,0,0,0,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

easy2 db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,0,3,0,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,0,0,0,0,0,0,0,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,0,0,1,1,0,1,1,0,0,1,1,1,1,1,1
      db 1,1,1,1,0,0,0,1,0,0,2,0,0,1,0,0,0,1,1,1,1
      db 1,1,1,0,0,1,0,0,0,1,0,1,0,0,0,1,0,0,1,1,1
      db 4,0,0,0,1,1,1,0,0,0,0,0,0,0,1,1,1,0,0,0,1
      db 1,0,1,0,0,0,0,0,1,1,0,1,1,0,0,0,0,0,1,0,1
      db 4,0,0,0,1,1,1,0,0,0,0,0,0,0,1,1,1,0,0,0,1
      db 1,1,1,0,0,1,0,0,0,1,0,1,0,0,0,1,0,0,1,1,1
      db 1,1,1,1,0,0,0,1,0,0,2,0,0,1,0,0,0,1,1,1,1
      db 1,1,1,1,1,1,0,0,1,1,0,1,1,0,0,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,0,0,0,0,0,0,0,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

; -------------------------------------------------------------------------
; 2 MEDIUM MAZES (15x21) - Stepped shape, 3 Keys, 2 Traps
; -------------------------------------------------------------------------
med1  db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,4,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,0,0,1,0,0,0,0,1,1,1,1,1,1
      db 1,1,1,1,1,1,0,2,0,0,1,0,1,1,0,0,1,1,1,1,1
      db 1,1,1,1,0,0,0,1,1,0,0,0,1,0,0,0,0,1,1,1,1
      db 1,1,1,0,0,1,0,0,0,0,1,0,0,0,1,1,0,0,1,1,1
      db 1,1,0,0,1,1,1,0,1,0,1,1,1,0,1,0,0,0,0,1,1
      db 1,0,0,1,0,0,0,0,1,0,0,0,0,0,1,0,1,1,0,0,1
      db 1,0,0,0,0,3,1,0,0,0,1,1,1,0,0,0,3,1,0,0,1
      db 1,0,0,1,0,0,0,0,1,0,0,0,0,0,1,0,1,1,0,0,1
      db 1,1,0,0,1,2,1,0,1,0,1,1,1,0,1,0,0,0,0,1,1
      db 1,1,1,0,0,1,0,0,0,0,1,0,0,0,1,1,0,0,1,1,1
      db 1,1,1,1,0,2,0,1,1,0,0,0,1,0,0,0,0,1,1,1,1
      db 1,1,1,1,1,1,0,0,0,0,1,0,1,1,0,0,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

med2  db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,4,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,0,0,1,0,0,0,0,1,1,1,1,1,1
      db 1,1,1,1,1,1,0,2,0,0,1,0,1,1,0,0,1,1,1,1,1
      db 1,1,1,1,0,0,0,1,1,0,0,0,1,0,0,0,0,1,1,1,1
      db 1,1,1,0,0,1,0,0,0,0,1,0,0,0,1,1,0,0,1,1,1
      db 1,1,0,0,1,1,1,0,1,0,1,1,1,0,1,0,0,0,0,1,1
      db 4,0,0,1,0,0,0,0,1,0,0,0,0,0,1,0,1,1,0,0,1
      db 1,0,0,0,0,3,1,0,0,0,1,1,1,0,0,0,3,1,0,0,1
      db 1,0,0,1,0,0,0,0,1,0,0,0,0,0,1,0,1,1,0,0,1
      db 1,1,0,0,1,2,1,0,1,0,1,1,1,0,1,0,0,0,0,1,1
      db 1,1,1,0,0,1,0,0,0,0,1,0,0,0,1,1,0,0,1,1,1
      db 1,1,1,1,0,2,0,1,1,0,0,0,1,0,0,0,0,1,1,1,1
      db 1,1,1,1,1,1,0,0,0,0,1,0,1,1,0,0,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

; -------------------------------------------------------------------------
; 2 HARD MAZES (15x21) - Full rectangular corridors, multiple Keys & Traps
; -------------------------------------------------------------------------
hard1 db 1,1,1,1,1,1,4,1,1,1,1,1,1,1,1,1,1,1,1,1,1
      db 1,0,0,0,1,0,0,0,0,2,1,0,0,2,0,0,0,1,0,0,1
      db 1,0,1,0,1,0,1,1,1,0,1,0,1,1,1,1,0,1,0,1,1
      db 1,0,1,0,0,0,0,0,1,0,0,0,0,0,0,1,0,0,0,3,1
      db 1,0,1,1,1,1,1,0,1,1,1,0,1,1,0,1,1,1,1,0,1
      db 1,0,0,0,0,0,1,0,3,0,0,0,1,0,0,0,0,0,1,0,1
      db 1,1,1,1,1,0,1,1,1,1,1,0,1,0,1,1,1,0,1,2,1
      db 1,0,0,2,1,0,0,0,0,0,1,0,0,0,1,0,0,0,1,0,1
      db 1,0,1,1,1,1,1,1,1,0,1,1,1,1,1,0,1,1,1,0,1
      db 1,0,3,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,1
      db 1,0,1,1,1,1,1,0,1,1,1,1,1,0,1,1,1,1,1,0,1
      db 1,0,0,0,0,0,1,0,0,0,0,0,1,0,0,0,0,0,1,0,1
      db 1,1,1,1,1,0,1,1,1,1,1,0,1,1,1,1,1,0,1,0,1
      db 1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1
      db 1,1,1,1,1,4,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

hard2 db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
      db 1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1,0,0,0,1
      db 1,0,1,1,1,0,1,0,1,0,1,0,1,1,1,0,1,0,1,0,1
      db 1,0,1,2,3,0,0,0,1,0,0,0,1,0,2,0,0,0,1,0,1
      db 1,0,1,0,1,1,1,1,1,1,1,0,1,0,1,1,1,1,1,0,1
      db 1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1
      db 1,1,1,1,1,0,1,1,1,0,1,1,1,1,1,0,1,1,1,1,1
      db 1,3,2,0,1,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,1
      db 1,0,1,0,1,0,1,0,1,1,1,1,1,0,1,1,1,1,1,0,1
      db 1,0,1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1,0,1
      db 1,0,1,1,1,1,1,0,1,0,1,0,1,1,1,1,1,0,1,0,1
      db 1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1,0,0,0,1
      db 1,1,1,1,1,0,1,1,1,1,1,1,1,1,1,0,1,1,1,0,1
      db 1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,4,1
      db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

  

.code
main proc
    mov ax, cs
    mov ds, ax
    mov es, ax

    call clear_screen
    mov dx, offset title_msg
    mov ah, 09h
    int 21h

wait_diff:
    mov ah, 00h
    int 16h
    cmp al, '1'
    je set_easy
    cmp al, '2'
    je set_med
    cmp al, '3'
    je set_hard
    jmp wait_diff

set_easy:
    mov diff_choice, 1
    jmp pick_variant

set_med:
    mov diff_choice, 2
    jmp pick_variant

set_hard:
    mov diff_choice, 3

pick_variant:
    ; Random 1 or 2 from BIOS timer tick LSB
    mov ah, 00h
    int 1ah
    and dx, 1
    inc dl
    mov variant_num, dl

    call load_maze_and_reset
    call clear_screen
    call draw_static_maze
    call update_timer
    call draw_hud

game_loop:
    call update_timer
    cmp end_reason, 0
    jne game_over

    call draw_hud

    ; Check non-blocking keyboard buffer
    mov ah, 01h
    int 16h
    jz game_loop

    mov ah, 00h
    int 16h

    cmp al, 1bh          ; ESC
    je quit_pressed

    cmp ah, KEY_UP
    je do_up
    cmp ah, KEY_DOWN
    je do_down
    cmp ah, KEY_LEFT
    je do_left
    cmp ah, KEY_RIGHT
    je do_right
    jmp game_loop

do_up:
    mov dh, player_r
    mov dl, player_c
    cmp dh, 0
    je beep_wall
    dec dh
    call try_move
    jmp check_after_move

do_down:
    mov dh, player_r
    mov dl, player_c
    cmp dh, ROWS - 1
    je beep_wall
    inc dh
    call try_move
    jmp check_after_move

do_left:
    mov dh, player_r
    mov dl, player_c
    cmp dl, 0
    je beep_wall
    dec dl
    call try_move
    jmp check_after_move

do_right:
    mov dh, player_r
    mov dl, player_c
    cmp dl, COLS - 1
    je beep_wall
    inc dl
    call try_move
    jmp check_after_move

beep_wall:
    mov ah, 02h
    mov dl, 07h
    int 21h
    jmp game_loop

check_after_move:
    cmp end_reason, 0
    jne game_over
    jmp game_loop

quit_pressed:
    mov end_reason, 4

game_over:
    call update_timer
    call draw_hud
    call set_status_line

    ; Move cursor below game area (row 18, col 0)
    mov dh, 18
    mov dl, 0
    mov bh, 0
    mov ah, 02h
    int 10h

    mov dx, offset info_line
    mov ah, 09h
    int 21h

    mov ah, 4ch
    int 21h
main endp

; -------------------------------------------------------------------------
; Loads selected difficulty + random variant into active_maze and resets stats
; -------------------------------------------------------------------------
load_maze_and_reset proc
    mov life_pts, 0
    mov keys_cnt, 0
    mov steps_cnt, 0
    mov time_left, TIME_LIMIT
    mov end_reason, 0

    mov al, diff_choice
    cmp al, 1
    je src_easy
    cmp al, 2
    je src_med
    jmp src_hard

src_easy:
    cmp variant_num, 1
    je cpy_e1
    lea si, easy2
    jmp do_copy
cpy_e1:
    lea si, easy1
    jmp do_copy

src_med:
    cmp variant_num, 1
    je cpy_m1
    lea si, med2
    jmp do_copy
cpy_m1:
    lea si, med1
    jmp do_copy

src_hard:
    cmp variant_num, 1
    je cpy_h1
    lea si, hard2
    jmp do_copy
cpy_h1:
    lea si, hard1

do_copy:
    lea di, active_maze
    mov cx, GRID_SIZE
    rep movsb

    ; Default spawn coordinates per difficulty
    cmp diff_choice, 1
    je spawn_easy
    cmp diff_choice, 2
    je spawn_med
    ; Hard spawn near center corridor
    mov player_r, 9
    mov player_c, 10
    jmp ensure_spawn_open

spawn_easy:
    mov player_r, 8
    mov player_c, 10
    jmp ensure_spawn_open

spawn_med:
    mov player_r, 10
    mov player_c, 10

ensure_spawn_open:
    ; Make sure starting cell is empty (0)
    mov al, player_r
    xor ah, ah
    mov bl, COLS
    mul bl
    mov bl, player_c
    xor bh, bh
    add ax, bx
    mov si, ax
    mov active_maze[si], TILE_EMPTY

    ; Capture start tick for 80-second countdown
    mov ah, 00h
    int 1ah
    mov start_tick_lo, dx
    mov start_tick_hi, cx
    ret
load_maze_and_reset endp

; -------------------------------------------------------------------------
; Attempts to move player to (DH = new_r, DL = new_c)
; -------------------------------------------------------------------------
try_move proc
    push dx
    mov al, dh
    xor ah, ah
    mov bl, COLS
    mul bl
    xor bh, bh
    mov bl, dl
    add ax, bx
    mov si, ax

    mov bl, active_maze[si]
    cmp bl, TILE_WALL
    je hit_wall

    cmp bl, TILE_EXIT
    je hit_exit

    ; Valid step into empty, key, or trap cell
    pop dx
    ; Erase old player icon on screen
    push dx
    mov bh, 0
    mov dl, player_c
    mov dh, player_r
    mov ah, 02h
    int 10h
    mov al, ' '
    mov ah, 09h
    mov bl, 07h
    mov cx, 1
    int 10h
    pop dx

    ; Update player position & step counter
    mov player_r, dh
    mov player_c, dl
    inc steps_cnt

    ; Recompute index for new cell
    mov al, dh
    xor ah, ah
    mov bl, COLS
    mul bl
    xor bh, bh
    mov bl, dl
    add ax, bx
    mov si, ax
    mov bl, active_maze[si]

    cmp bl, TILE_KEY
    je collect_key
    cmp bl, TILE_TRAP
    je step_trap
    jmp draw_player

collect_key:
    inc keys_cnt
    inc life_pts
    mov active_maze[si], TILE_EMPTY
    mov ah, 02h
    mov dl, 07h
    int 21h
    jmp draw_player

step_trap:
    dec life_pts
    mov active_maze[si], TILE_EMPTY
    mov ah, 02h
    mov dl, 07h
    int 21h
    cmp life_pts, -1
    jg draw_player
    mov end_reason, 2
    ret

draw_player:
    mov bh, 0
    mov dl, player_c
    mov dh, player_r
    mov ah, 02h
    int 10h
    mov al, 01h         ; Smiley symbol
    mov ah, 09h
    mov bl, 0eh         ; Bright yellow
    mov cx, 1
    int 10h
    ret

hit_wall:
    pop dx
    mov ah, 02h
    mov dl, 07h
    int 21h
    ret

hit_exit:
    pop dx
    ; Exit unlocks if life_pts >= 1 OR keys_cnt >= 1
    cmp life_pts, 1
    jge win_game
    cmp keys_cnt, 1
    jge win_game

    ; Still locked
    mov ah, 02h
    mov dl, 07h
    int 21h
    call show_locked_banner
    ret

win_game:
    inc steps_cnt
    mov player_r, dh
    mov player_c, dl
    mov end_reason, 1
    ret
try_move endp

; -------------------------------------------------------------------------
; Draws the 15x21 maze and initial player icon
; -------------------------------------------------------------------------
draw_static_maze proc
    mov ch, 0           ; row counter
row_loop:
    cmp ch, ROWS
    jge done_maze

    mov dh, ch
    mov dl, 0
    mov bh, 0
    mov ah, 02h
    int 10h

    mov cl, 0           ; col counter
col_loop:
    cmp cl, COLS
    jge next_row

    mov al, ch
    xor ah, ah
    mov bl, COLS
    mul bl
    xor bh, bh
    mov bl, cl
    add ax, bx
    mov si, ax
    mov bl, active_maze[si]

    cmp bl, TILE_WALL
    je draw_w
    cmp bl, TILE_KEY
    je draw_k
    cmp bl, TILE_TRAP
    je draw_t
    cmp bl, TILE_EXIT
    je draw_e

    ; Empty
    PUTC ' '
    jmp inc_col

draw_w:
    PUTC 219
    jmp inc_col

draw_k:
    PUTC 'K'
    jmp inc_col

draw_t:
    PUTC 'T'
    jmp inc_col

draw_e:
    PUTC 'E'

inc_col:
    inc cl
    jmp col_loop

next_row:
    inc ch
    jmp row_loop

done_maze:
    call draw_player
    ret
draw_static_maze endp

; -------------------------------------------------------------------------
; Computes remaining seconds out of 80 using INT 1Ah (~18 ticks/sec)
; -------------------------------------------------------------------------
update_timer proc
    push ax
    push bx
    push cx
    push dx

    mov ah, 00h
    int 1ah             ; CX:DX = current ticks

    sub dx, start_tick_lo
    sbb cx, start_tick_hi

    ; Convert ticks to seconds (approx 18 ticks per second)
    mov ax, dx
    mov bl, 18
    div bl              ; AL = elapsed seconds (up to 255)
    xor ah, ah

    mov bx, TIME_LIMIT
    sub bx, ax
    cmp bx, 0
    jg store_time
    mov bx, 0
    cmp end_reason, 0
    jne store_time
    mov end_reason, 3   ; Timeout

store_time:
    mov time_left, bx

    pop dx
    pop cx
    pop bx
    pop ax
    ret
update_timer endp

; -------------------------------------------------------------------------
; Draws HUD panel at columns 24..79
; -------------------------------------------------------------------------
draw_hud proc
    push ax
    push bx
    push cx
    push dx

    ; Row 0: Level & Variant
    mov dh, 0
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    PUTC 'L'
    PUTC 'e'
    PUTC 'v'
    PUTC 'e'
    PUTC 'l'
    PUTC ':'
    PUTC ' '

    cmp diff_choice, 1
    je hud_e
    cmp diff_choice, 2
    je hud_m
    mov dx, offset str_hard
    jmp hud_lvl_print
hud_e:
    mov dx, offset str_easy
    jmp hud_lvl_print
hud_m:
    mov dx, offset str_med
hud_lvl_print:
    mov ah, 09h
    int 21h

    cmp variant_num, 1
    je hud_v1
    mov dx, offset str_v2
    jmp hud_v_print
hud_v1:
    mov dx, offset str_v1
hud_v_print:
    mov ah, 09h
    int 21h

    ; Row 2: Life Points (signed)
    mov dh, 2
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    mov dx, offset str_life
    mov ah, 09h
    int 21h
    mov ax, life_pts
    call print_signed_num
    PUTC ' '
    PUTC ' '

    ; Row 4: Keys Collected
    mov dh, 4
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    mov dx, offset str_keys
    mov ah, 09h
    int 21h
    mov ax, keys_cnt
    call print_num
    PUTC ' '
    PUTC ' '

    ; Row 6: Total Steps
    mov dh, 6
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    mov dx, offset str_steps
    mov ah, 09h
    int 21h
    mov ax, steps_cnt
    call print_num
    PUTC ' '
    PUTC ' '

    ; Row 8: Time Left (80s)
    mov dh, 8
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    mov dx, offset str_time
    mov ah, 09h
    int 21h
    mov ax, time_left
    call print_num
    PUTC 's'
    PUTC ' '
    PUTC ' '

    ; Row 10: Position (R, C)
    mov dh, 10
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    mov dx, offset str_pos
    mov ah, 09h
    int 21h
    PUTC '('
    mov al, player_r
    xor ah, ah
    call print_num
    PUTC ','
    mov al, player_c
    xor ah, ah
    call print_num
    PUTC ')'
    PUTC ' '
    PUTC ' '

    ; Row 12: Exit Lock Status
    mov dh, 12
    mov dl, 24
    mov bh, 0
    mov ah, 02h
    int 10h
    cmp life_pts, 1
    jge exit_is_open
    cmp keys_cnt, 1
    jge exit_is_open
    mov dx, offset str_exit_lk
    jmp print_exit_st
exit_is_open:
    mov dx, offset str_exit_un
print_exit_st:
    mov ah, 09h
    int 21h

    pop dx
    pop cx
    pop bx
    pop ax
    ret
draw_hud endp

show_locked_banner proc
    push ax
    push dx
    mov dh, 16
    mov dl, 0
    mov bh, 0
    mov ah, 02h
    int 10h
    mov dx, offset str_locked_msg
    mov ah, 09h
    int 21h
    pop dx
    pop ax
    ret
show_locked_banner endp

set_status_line proc
    mov al, end_reason
    cmp al, 1
    je st_win
    cmp al, 2
    je st_dead
    cmp al, 3
    je st_time
    lea si, str_quit
    jmp cpy_st
st_win:
    lea si, str_win
    jmp cpy_st
st_dead:
    lea si, str_dead
    jmp cpy_st
st_time:
    lea si, str_timeout

cpy_st:
    lea di, info_line
    mov cx, 40
cpy_loop:
    mov al, [si]
    cmp al, '$'
    je pad_spaces
    mov [di], al
    inc si
    inc di
    loop cpy_loop
    jmp term_st

pad_spaces:
    mov byte ptr [di], ' '
    inc di
    loop pad_spaces

term_st:
    mov byte ptr [di], '$'
    ret
set_status_line endp

; Prints signed 16-bit integer in AX
print_signed_num proc
    test ax, ax
    jns call_uns
    push ax
    PUTC '-'
    pop ax
    neg ax
call_uns:
    call print_num
    ret
print_signed_num endp
 
 
 
 DEFINE_CLEAR_SCREEN
DEFINE_PRINT_NUM
DEFINE_PRINT_NUM_UNS


 
 
end main
