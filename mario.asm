; ============================================================================
;  SUPER MARIO ENGINE  -  EL2003 Computer Organization & Assembly Language
;  Team : 25F-3044 Abdul Rehman, 25F-3085 Mirza Asad Ali, 25F-3047 Umair Bilal
;  Build: nasm -f bin mario.asm -o MARIO.COM   (or BUILD.BAT)
;
;  VERSION 8 OF 8  -  modules 1 to 8 are done.
;  New in this version: Module 8 - HUD, Game States, Win and Lose.
;  All 8 modules are done: this is the complete game.
;
;  Our 8 modules:
;    1 program skeleton       2 video and level map   3 sprites
;    4 frame buffer, camera   5 keyboard and timer    6 player and collision
;    7 enemies, blocks, items 8 HUD, game states, win and lose
;  The 15 modules of the manual are marked with "MANUAL MODULE n" banners.
;
;  How we call procedures (used everywhere):
;   - Inputs are pushed on the stack, LAST input first, so inside the
;     procedure the first input is at [bp+4], the second at [bp+6] ...
;   - The procedure removes its own inputs with "ret n".
;   - A result (if any) comes back in AX.
;   - Every procedure saves and restores all other registers it uses.
; ============================================================================

        org  100h                   ; a .COM program always starts at 100h
        section .text
        jmp  Start                  ; jump over the constants and variables

; ============================================================================
;  MANUAL MODULE 1 - PROGRAM SKELETON: constants, variables, start-up, main loop
; ============================================================================

; ---- screen ----
SCREEN_W        equ 320
SCREEN_H        equ 200
PLAY_H          equ 192             ; 12 rows * 16 px, last 8 rows stay black
VIDEO_SEG       equ 0A000h          ; VGA memory
FB_WORDS        equ 32000           ; 64000 bytes = 32000 words
FB_PLAY_WORDS   equ 30720           ; the 192 sky rows, in words
FB_STRIP_WORDS  equ 1280            ; the 8 black rows, in words
FB_PARAGRAPHS   equ 4000            ; 64000 / 16
COM_PARAGRAPHS  equ 1000h           ; 64 KB = our own .COM block

; ---- map and camera ----
TILE_SIZE       equ 16
MAP_W           equ 60              ; level is 60 tiles wide ...
MAP_H           equ 12              ; ... and 12 tiles high
MAP_BYTES       equ MAP_W*MAP_H     ; 720
LEVEL_W_PX      equ MAP_W*TILE_SIZE ; 960 pixels
VISIBLE_COLS    equ 21              ; 20 full columns + 1 partly shown
CAMERA_FOLLOW_X equ 160             ; camera follows Mario after screen x 160
CAMERA_MAX      equ LEVEL_W_PX-SCREEN_W  ; 640
MARIO_START_X   equ 32
MARIO_START_Y   equ 144             ; standing on row 9
MARIO_MAX_X     equ LEVEL_W_PX-TILE_SIZE ; 944
FLAG_POLE_X     equ 51*TILE_SIZE    ; pole is in column 51
FLAG_BOTTOM_ROW equ 8               ; pole uses rows 2..8
CASTLE_DOOR_X   equ 56*TILE_SIZE
GROUND_TOP_Y    equ 160             ; first pixel row of the ground
FLAG_START_Y    equ 36
FLAG_END_Y      equ 128

; ---- colours (our own palette, see SetPalette) ----
C_SKY           equ 1
C_BLACK         equ 2
C_WHITE         equ 3
C_RED           equ 4
C_GOLD          equ 16
C_YELLOW        equ 19
C_NAVY          equ 20
C_LGRAY         equ 23
NUM_COLOURS     equ 24

; ---- tile codes (Appendix A.2, plus two castle tiles) ----
T_SKY           equ 0
T_GROUND        equ 1
T_BRICK         equ 2
T_QCOIN         equ 3
T_QMUSH         equ 4
T_EMPTY         equ 5
T_LAST_SOLID    equ 10              ; tiles 1..10 are solid
T_COIN          equ 11
T_DOOR          equ 14              ; last tile code

; ---- scan codes (Appendix A.3) and our debug keys ----
SC_ESC          equ 01h
SC_ENTER        equ 1Ch
SC_P            equ 19h
SC_SPACE        equ 39h
SC_LSHIFT       equ 2Ah
SC_UP           equ 48h
SC_DOWN         equ 50h
SC_LEFT         equ 4Bh
SC_RIGHT        equ 4Dh
SC_C            equ 2Eh             ; debug: colour test (title screen)
SC_F1           equ 3Bh             ; debug: time = 5 seconds
SC_F2           equ 3Ch             ; debug: +99 coins

; ---- timer ----
PIT_DIVISOR     equ 39773           ; 1193182 / 39773 = 30 ticks a second
TICKS_PER_SEC   equ 30

; ---- physics in 8.8 fixed point (Appendix A.5) ----
WALK_ACCEL      equ 0020h           ; 0.125
FRICTION        equ 0010h           ; 0.0625
MAX_WALK        equ 0180h           ; 1.5 px per frame
MAX_RUN         equ 0280h           ; 2.5
GRAVITY         equ 0040h           ; 0.25
JUMP_SPEED      equ -0580h          ; -5.5  (FA80h)
JUMP_CUT        equ -0200h          ; -2.0  (FE00h)
MAX_FALL        equ 0400h           ; 4.0
STOMP_BOUNCE    equ -0300h          ; -3.0  (FD00h)
STOMP_BOUNCE_HI equ -0580h          ; higher bounce while Space is held
GOOMBA_SPEED    equ 0080h           ; 0.5
KOOPA_SPEED     equ 00C0h           ; 0.75
SHELL_SPEED     equ 0300h           ; 3.0
MUSHROOM_SPEED  equ 0100h           ; 1.0
DEATH_HOP       equ -0500h          ; death jump, about 48 px high
COINPOP_SPEED   equ -0300h

; ---- Mario ----
FORM_SMALL      equ 0
FORM_SUPER      equ 1
SMALL_H         equ 16
SUPER_H         equ 32
HB_LEFT         equ 2               ; hitbox is 12 px wide: x+2 .. x+13
HB_RIGHT        equ 13
HB_CENTRE       equ 8
FACE_RIGHT      equ 0
FACE_LEFT       equ 1
POSE_STAND      equ 0
POSE_RUN        equ 1
POSE_RUN2       equ 2               ; second walking frame (legs move)
POSE_JUMP       equ 3

; ---- game limits (Appendix A.4), times in ticks ----
START_LIVES     equ 3
MAX_LIVES       equ 99
START_TIME      equ 300
INVULN_TICKS    equ 60              ; 2 s
FLAT_TICKS      equ 30              ; 1 s
KICK_GRACE      equ 8
DEATH_TICKS     equ 45              ; 1.5 s
LIFELOST_TICKS  equ 60              ; 2 s
SLIDE_TICKS     equ 30              ; 1 s down the pole
WALK_TICKS      equ 32              ; 1 s to the castle
COINPOP_TICKS   equ 10
MAX_ACTIVE      equ 8
ACTIVATE_MARGIN equ SCREEN_W+TILE_SIZE
LEFT_BEHIND     equ 32
SCORE_1UP       equ 0FFFFh          ; AddScore(SCORE_1UP) = one extra life

; ---- game states (index into state_table) ----
ST_TITLE        equ 0
ST_PLAYING      equ 1
ST_PAUSED       equ 2
ST_DYING        equ 3
ST_LIFELOST     equ 4
ST_WINSEQ       equ 5
ST_LEVELDONE    equ 6
ST_GAMEOVER     equ 7
ST_EXIT         equ 8
ST_COLOURTEST   equ 9

DEATH_NONE      equ 0
DEATH_ENEMY     equ 1
DEATH_PIT       equ 2
DEATH_TIME      equ 3

; ---- one 16-byte record, used for enemies and for items ----
EN_TYPE         equ 0               ; byte  what it is (0 = empty slot)
EN_STATE        equ 1               ; byte  what it is doing
EN_X            equ 2               ; word  world x
EN_XFR          equ 4               ; byte  x fraction
EN_YFR          equ 5               ; byte  y fraction
EN_Y            equ 6               ; word  world y
EN_SPEED        equ 8               ; word  speed (8.8)
EN_DIR          equ 10              ; byte  0 = right, 1 = left
EN_TIMER        equ 11              ; byte
EN_VY           equ 12              ; word  falling speed (8.8)
EN_GROUND       equ 14              ; byte  1 = standing on something
ENTITY_SIZE     equ 16
MAX_ENEMIES     equ 8
MAX_ITEMS       equ 4
DIR_RIGHT       equ 0
DIR_LEFT        equ 1

EN_NONE         equ 0               ; enemy types
EN_GOOMBA       equ 1
EN_KOOPA        equ 2
ES_WAITING      equ 0               ; enemy states
ES_WALKING      equ 1
ES_FLAT         equ 2
ES_SHELL        equ 3
ES_SLIDING      equ 4
ES_GONE         equ 5
IT_NONE         equ 0               ; item types
IT_MUSHROOM     equ 1
IT_COINPOP      equ 2

; ---- DrawSprite flags ----
SPR_MIRROR      equ 1               ; face left
SPR_TALL        equ 2               ; 16x32 instead of 16x16
SPR_BLINK       equ 4               ; only on even frames
SPR_OPAQUE      equ 8               ; no see-through pixels (faster copy)

; Mario (position = whole pixels in a word + fraction in a byte; together an
; 8.8 number with a 16-bit whole part, because the level is 960 px wide)
mario_world_x       dw MARIO_START_X
mario_world_x_fr    db 0
mario_world_y       dw MARIO_START_Y
mario_world_y_fr    db 0
mario_vx            dw 0                ; + = right
mario_vy            dw 0                ; + = down
mario_height        dw SMALL_H
on_ground           db 1
jumping             db 0                ; 1 = rising from a Space jump
form                db FORM_SMALL
hp                  db 1                ; always 1 or 2
invuln_timer        dw 0
stomp_chain         db 0
facing              db FACE_RIGHT
pose                db POSE_STAND
walk_anim           db 0                ; counts frames for the leg animation
prev_feet           dw MARIO_START_Y+SMALL_H
mario_hidden        db 0                ; 1 = inside the castle
in_left             db 0                ; keys read this frame
in_right            db 0
in_run              db 0
in_jump_held        db 0
in_jump_pressed     db 0

camera_x            dw 0

; score, coins, lives
score_lo            dw 0                ; 32-bit score
score_hi            dw 0
coins               dw 0
lives               dw START_LIVES
time_bonus          dw 0
score_before_lo     dw 0                ; score before the time bonus
score_before_hi     dw 0
stomp_points        dw 100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000
flag_row_points     dw 5000, 5000, 5000, 5000, 2000, 800, 400, 400, 100

; clock
tick_count          dw 0
last_tick           dw 0
pit_accum           dw 0
time_left           dw START_TIME
clock_ticks         dw 0
clock_last_tick     dw 0

; game state
game_state          dw ST_TITLE
menu_sel            dw 0                ; 0 = START GAME, 1 = EXIT
state_timer         dw 0
frame_count         dw 0
death_cause         db DEATH_NONE
win_phase           db 0
flag_y              dw FLAG_START_Y
block_hit_col       dw 0FFFFh           ; FFFFh = no block hit this frame
block_hit_row       dw 0

; system
fb_seg              dw 0                ; frame buffer segment
old_int09           dd 0
old_int08           dd 0

; text (our font only has capital letters)
str_title1          db 'SUPER MARIO', 0
str_title2          db 'ENGINE', 0
str_start           db 'START GAME', 0
str_exit            db 'EXIT', 0
str_arrow           db '>', 0
str_course          db 'EL2003 COAL PROJECT', 0
str_team1           db '25F-3044 ABDUL REHMAN', 0
str_team2           db '25F-3085 MIRZA ASAD ALI', 0
str_team3           db '25F-3047 UMAIR BILAL', 0
str_hud             db 'SCORE   COINS  WORLD  TIME LIVES  HP', 0
str_world_no        db '1-1', 0
str_x               db '*', 0
str_heart_full      db '[', 0
str_heart_empty     db '\', 0
str_paused          db 'PAUSED', 0
str_world_full      db 'WORLD 1-1', 0
str_game_over       db 'GAME OVER', 0
str_final_score     db 'FINAL SCORE', 0
str_press_enter     db 'PRESS ENTER', 0
str_level_done      db 'LEVEL COMPLETE!', 0
str_score           db 'SCORE', 0
str_coins           db 'COINS', 0
str_time_left       db 'TIME LEFT', 0
str_time_bonus      db 'TIME BONUS', 0
str_x50             db '* 50 =', 0
str_colour_test     db 'COLOUR TEST - ENTER', 0
str_fb_error        db 'Not enough memory for the frame buffer.', 13, 10, '$'

; big tables that do not need a start value: kept in .bss (not in the file)
section .bss
bss_start:
key_state           resb 128            ; 1 = key is held down
key_hit             resb 128            ; 1 = key was pressed (cleared on read)
work_map            resb MAP_BYTES      ; the map we change while playing
enemy_table         resb MAX_ENEMIES*ENTITY_SIZE
item_table          resb MAX_ITEMS*ENTITY_SIZE
bss_end:
section .text

; Start - program entry.  Set everything up, then run one frame of the
; current state every timer tick until the state becomes EXIT.
Start:
        call InitProgram
        jc   .no_memory
.main_loop:
        call WaitTick               ; one frame per timer tick
        call RunState               ; run one frame of the current state
        cmp  word [game_state], ST_EXIT
        jne  .main_loop
        call ShutdownProgram        ; does not come back
.no_memory:                         ; nothing was changed yet, just quit
        mov  dx, str_fb_error
        mov  ah, 09h
        int  21h
        mov  ax, 4C01h
        int  21h

; InitProgram - clear .bss, get the frame buffer, switch to Mode 13h, set
; the palette, install our keyboard and timer handlers, show the title.
; Out: CF = 1 if there was not enough memory.   Keeps: all registers
InitProgram:
        push ax
        push cx
        push di
        push es
        push ds
        pop  es
        mov  di, bss_start          ; fill the .bss tables with zeros
        mov  cx, bss_end-bss_start
        xor  al, al
        cld
        rep  stosb
        call AllocFrameBuffer
        jc   .done
        call SetGraphicsMode
        call SetPalette
        call InstallKeyboard
        call InstallTimer
        mov  ax, [tick_count]
        mov  [last_tick], ax
        push ST_TITLE
        call ChangeState
        clc
.done:  pop  es
        pop  di
        pop  cx
        pop  ax
        ret


; ############################################################################
;  MODULE 2 OF 8: VIDEO AND LEVEL MAP
;  Covers manual modules 2 (Video Mode and Colours) and 3 (Level Map and Tile Drawing).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 2 - VIDEO MODE AND COLOURS
; ============================================================================

; SetGraphicsMode / SetTextMode - BIOS INT 10h, AH=0: set video mode.
SetGraphicsMode:
        push ax
        mov  ax, 0013h              ; Mode 13h: 320x200, 256 colours
        int  10h
        pop  ax
        ret
SetTextMode:
        push ax
        mov  ax, 0003h              ; normal 80x25 text mode
        int  10h
        pop  ax
        ret

; SetPalette - write our 24 colours to the VGA: first colour number to port
; 3C8h, then red, green, blue (0..63) of each colour to port 3C9h.
; Keeps: all registers
SetPalette:
        push ax
        push cx
        push dx
        push si
        mov  dx, 3C8h
        xor  al, al                 ; start with colour 0
        out  dx, al
        inc  dx                     ; 3C9h
        mov  si, palette_rgb
        mov  cx, NUM_COLOURS*3
        cld
.next:  lodsb
        out  dx, al
        loop .next
        pop  si
        pop  dx
        pop  cx
        pop  ax
        ret

palette_rgb:                        ; R, G, B for colours 0..23
        db  0, 0, 0,   23,37,63,    0, 0, 0,   63,63,63   ; 0 see-through, 1 sky, 2 black, 3 white
        db 55,10, 6,   33,17, 5,   63,44,30,    8,16,52   ; 4 red, 5 brown, 6 skin, 7 blue
        db 50,25,10,   22, 9, 3,   63,48,10,   40,24, 4   ; 8 brick, 9 mortar, 10/11 "?" block
        db  8,44,10,    2,24, 4,   30,60,22,   40,40,42   ; 12-14 greens, 15 gray
        db 63,52, 0,   56,43,28,   20,20,22,   63,63,18   ; 16 gold, 17 tan, 18 dark gray, 19 yellow
        db  4, 6,22,   18, 8, 2,   60,34,14,   54,54,56   ; 20 navy, 21 dark brown, 22 orange, 23 light gray

; PutPixel(x, y, colour) - one pixel in the frame buffer.
; offset = y*320 + x, worked out with shifts: y*256 + y*64 + x.
; Pixels outside the screen are ignored.   Keeps: all registers
PutPixel:
        push bp
        mov  bp, sp
        push ax
        push di
        push es
        mov  ax, [bp+4]             ; x
        cmp  ax, SCREEN_W           ; unsigned test also catches x < 0
        jae  .done
        mov  di, [bp+6]             ; y
        cmp  di, SCREEN_H
        jae  .done
        mov  ax, di
        shl  di, 8                  ; y*256
        shl  ax, 6                  ; y*64
        add  di, ax
        add  di, [bp+4]             ; + x
        mov  es, [fb_seg]
        mov  al, [bp+8]
        mov  [es:di], al
.done:  pop  es
        pop  di
        pop  ax
        pop  bp
        ret  6

; FillRect(x, y, w, h, colour) - filled rectangle in the frame buffer.
; The rectangle is cut to the screen first, then each row is filled with
; REP STOSB.  Local: [bp-2] = y where we stop.   Keeps: all registers
FillRect:
        push bp
        mov  bp, sp
        sub  sp, 2
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        push es
        mov  bx, [bp+4]             ; BX = left x
        mov  dx, bx
        add  dx, [bp+8]             ; DX = right x + 1
        cmp  bx, 0
        jge  .l_ok
        xor  bx, bx
.l_ok:  cmp  dx, SCREEN_W
        jle  .r_ok
        mov  dx, SCREEN_W
.r_ok:  cmp  bx, dx
        jge  .done                  ; nothing left to draw
        mov  si, [bp+6]             ; SI = top y
        mov  ax, si
        add  ax, [bp+10]            ; AX = bottom y + 1
        cmp  si, 0
        jge  .t_ok
        xor  si, si
.t_ok:  cmp  ax, SCREEN_H
        jle  .b_ok
        mov  ax, SCREEN_H
.b_ok:  cmp  si, ax
        jge  .done
        mov  [bp-2], ax
        sub  dx, bx                 ; DX = width after cutting
        mov  es, [fb_seg]
        cld
.row:   mov  di, si
        shl  di, 8
        mov  ax, si
        shl  ax, 6
        add  di, ax                 ; DI = y*320
        add  di, bx
        mov  al, [bp+12]            ; colour
        mov  cx, dx
        rep  stosb
        inc  si
        cmp  si, [bp-2]
        jl   .row
.done:  pop  es
        pop  di
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        mov  sp, bp
        pop  bp
        ret  10

; DrawFrameBox(x, y, w, h, colour) - a 2-pixel border, used on the screens.
; Keeps: all registers
DrawFrameBox:
        push bp
        mov  bp, sp
        push ax
        push word [bp+12]           ; top edge
        push 2
        push word [bp+8]
        push word [bp+6]
        push word [bp+4]
        call FillRect
        push word [bp+12]           ; bottom edge
        push 2
        push word [bp+8]
        mov  ax, [bp+6]
        add  ax, [bp+10]
        sub  ax, 2
        push ax
        push word [bp+4]
        call FillRect
        push word [bp+12]           ; left edge
        push word [bp+10]
        push 2
        push word [bp+6]
        push word [bp+4]
        call FillRect
        push word [bp+12]           ; right edge
        push word [bp+10]
        push 2
        push word [bp+6]
        mov  ax, [bp+4]
        add  ax, [bp+8]
        sub  ax, 2
        push ax
        call FillRect
        pop  ax
        pop  bp
        ret  10

; DrawColourTest - the test screen of Module 2: a square of every game
; colour and a dotted line made with PutPixel.   Keeps: all registers
DrawColourTest:
        push ax
        push bx
        push cx
        push dx
        push C_NAVY
        call ClearScreenColour
        mov  bx, 1                  ; BX = colour number
        mov  cx, 16                 ; CX = x of the square
        mov  dx, 24                 ; DX = y of the row
.sq:    push C_LGRAY                ; light frame, so even navy shows
        push 32
        push 32
        mov  ax, dx
        dec  ax
        push ax
        mov  ax, cx
        dec  ax
        push ax
        call FillRect
        push bx                     ; the colour itself
        push 30
        push 30
        push dx
        push cx
        call FillRect
        add  cx, 37
        cmp  cx, 300
        jl   .same_row
        mov  cx, 16
        add  dx, 40
.same_row:
        inc  bx
        cmp  bx, NUM_COLOURS
        jb   .sq
        mov  cx, 16
.dot:   push C_WHITE
        push 186
        push cx
        call PutPixel
        add  cx, 2
        cmp  cx, 304
        jb   .dot
        push 1
        push C_WHITE
        push str_colour_test
        push 6
        push 84
        call DrawText
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 3 - LEVEL MAP AND TILE DRAWING
;  orig_map is never changed.  work_map is the copy used while playing.
;  Every collision and block test reads the map through GetTile.
; ============================================================================

; The level, 60 x 12 tiles.  0 sky, 1 ground, 2 brick, 3 "?" coin,
; 4 "?" mushroom, 5 empty, 6-9 pipe, 10 stair, 11 coin, 12 pole,
; 13 castle wall, 14 castle door.  Each row is drawn in the comment.
orig_map:
        ; row  0  ............................................................
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        ; row  1  ............................................................
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        ; row  2  ...................................................|........
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0,0,0,0,0,0,0
        ; row  3  ...................................................|........
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0,0,0,0,0,0,0
        ; row  4  ......................................oooo.........|........
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,11,11,11,11,0,0,0,0,0,0,0,0,0,12,0,0,0,0,0,0,0,0
        ; row  5  ...................................................|..W.W.W.
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,12,0,0,13,0,13,0,13,0
        ; row  6  ....C..M.BBBC.....o.........BMBC................S..|..WWWWW.
        db 0,0,0,0,3,0,0,4,0,2,2,2,3,0,0,0,0,0,11,0,0,0,0,0,0,0,0,0,2,4
        db 2,3,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,0,0,12,0,0,13,13,13,13,13,0
        ; row  7  ....................[]..oo.......ooo..BBBB.....SS..|..WWDWW.
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,7,0,0,11,11,0,0,0,0
        db 0,0,0,11,11,11,0,0,2,2,2,2,0,0,0,0,0,10,10,0,0,12,0,0,13,13,14,13,13,0
        ; row  8  ...............[]...{}........................SSS..|..WWDWW.
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,6,7,0,0,0,8,9,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,10,0,0,12,0,0,13,13,14,13,13,0
        ; row  9  ...............{}...{}.......................SSSS..S..WWDWW.
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,8,9,0,0,0,8,9,0,0,0,0,0,0,0,0
        db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,10,10,10,10,0,0,10,0,0,13,13,14,13,13,0
        ; row 10  ########################..#######...########################
        db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1
        db 1,1,1,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
        ; row 11  ########################..#######...########################
        db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,1,1,1,1
        db 1,1,1,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

tile_gfx:                           ; picture of every tile code 0..14
        dw 0, tile_ground, tile_brick, tile_question, tile_question
        dw tile_empty, tile_pipe_tl, tile_pipe_tr, tile_pipe_bl, tile_pipe_br
        dw tile_stair, spr_coin, tile_pole, tile_brick, tile_door  ; castle = bricks
tile_flags:                         ; tiles with no see-through pixels are
        dw 0, SPR_OPAQUE, SPR_OPAQUE, SPR_OPAQUE, SPR_OPAQUE  ; drawn faster
        dw SPR_OPAQUE, SPR_OPAQUE, SPR_OPAQUE, 0, 0
        dw SPR_OPAQUE, 0, 0, SPR_OPAQUE, SPR_OPAQUE

; ResetMap - copy the original map over the working map with one block
; move (REP MOVSB, 720 bytes).   Keeps: all registers
ResetMap:
        push cx
        push si
        push di
        push es
        push ds
        pop  es
        mov  si, orig_map
        mov  di, work_map
        mov  cx, MAP_BYTES
        cld
        rep  movsb
        pop  es
        pop  di
        pop  si
        pop  cx
        ret

; GetTile(px, py) - tile code at a world pixel.
; Out: AX = tile.  Above or below the map = sky, left/right of the level =
; ground (an invisible wall).  index = row*60 + col = row*64 - row*4 + col.
; Keeps: everything except AX
GetTile:
        push bp
        mov  bp, sp
        push bx
        push si
        mov  ax, [bp+6]             ; py
        cmp  ax, 0
        jl   .sky
        cmp  ax, PLAY_H
        jge  .sky
        mov  si, [bp+4]             ; px
        cmp  si, 0
        jl   .wall
        cmp  si, LEVEL_W_PX
        jge  .wall
        shr  ax, 4                  ; row
        shr  si, 4                  ; column
        mov  bx, ax
        shl  bx, 6
        shl  ax, 2
        sub  bx, ax                 ; BX = row*60
        mov  al, [work_map+bx+si]
        xor  ah, ah
        jmp  .done
.sky:   mov  ax, T_SKY
        jmp  .done
.wall:  mov  ax, T_GROUND
.done:  pop  si
        pop  bx
        pop  bp
        ret  4

; SetTile(col, row, code) - change one tile of the WORKING map.
; Keeps: all registers
SetTile:
        push bp
        mov  bp, sp
        push ax
        push bx
        push si
        mov  si, [bp+4]             ; column
        cmp  si, MAP_W
        jae  .done
        mov  ax, [bp+6]             ; row
        cmp  ax, MAP_H
        jae  .done
        mov  bx, ax
        shl  bx, 6
        shl  ax, 2
        sub  bx, ax                 ; row*60
        mov  al, [bp+8]
        mov  [work_map+bx+si], al
.done:  pop  si
        pop  bx
        pop  ax
        pop  bp
        ret  6

; SolidAt(px, py) - is the tile at this pixel solid (codes 1..10)?
; Out: AX = 1 solid, 0 free.   Keeps: everything except AX
SolidAt:
        push bp
        mov  bp, sp
        push word [bp+6]
        push word [bp+4]
        call GetTile
        cmp  ax, T_GROUND
        jb   .no
        cmp  ax, T_LAST_SOLID
        ja   .no
        mov  ax, 1
        jmp  .done
.no:    xor  ax, ax
.done:  pop  bp
        ret  4

; DrawTile(x, y, code) - draw one tile at a screen position.
; Keeps: all registers
DrawTile:
        push bp
        mov  bp, sp
        push ax
        push bx
        mov  bx, [bp+8]
        cmp  bx, T_DOOR
        ja   .done
        shl  bx, 1                  ; word table
        mov  ax, [tile_gfx+bx]
        or   ax, ax
        jz   .done                  ; sky is not drawn
        push word [tile_flags+bx]
        push ax
        push word [bp+6]
        push word [bp+4]
        call DrawSprite
.done:  pop  bx
        pop  ax
        pop  bp
        ret  6

; DrawMap - draw the 21 visible columns.  The first column is camera_x/16
; and it starts at screen x = -(camera_x mod 16), so the level scrolls one
; pixel at a time.  Row 0 is the HUD and is skipped.   Keeps: all registers
DrawMap:
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        mov  bx, [camera_x]
        shr  bx, 4                  ; BX = first column
        mov  dx, [camera_x]
        and  dx, 15
        neg  dx                     ; DX = screen x of that column
        mov  cx, VISIBLE_COLS
.col:   cmp  bx, MAP_W
        jae  .done
        mov  si, 1                  ; SI = row
        mov  di, MAP_W
        add  di, bx                 ; DI = index of (row 1, column BX)
.row:   mov  al, [work_map+di]
        or   al, al
        jz   .skip                  ; sky is already there
        xor  ah, ah
        push ax
        mov  ax, si
        shl  ax, 4                  ; y = row*16
        push ax
        push dx
        call DrawTile
.skip:  add  di, MAP_W              ; same column, next row
        inc  si
        cmp  si, MAP_H
        jb   .row
        inc  bx
        add  dx, TILE_SIZE
        loop .col
.done:  pop  di
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

; ############################################################################
;  MODULE 3 OF 8: SPRITES
;  Covers manual modules 4 (Sprites).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 4 - SPRITES
; ============================================================================

; DrawSprite(x, y, picture, flags) - draw a 16-wide picture at screen (x,y).
; Colour 0 is see-through.  flags: SPR_MIRROR, SPR_TALL, SPR_BLINK,
; SPR_OPAQUE.  Only the part inside the screen is drawn:
;   columns c0 = max(0,-x) .. c1 = min(16, 320-x)
;   rows    r0 = max(0,-y) .. r1 = min(height, 192-y)
; so we never write outside the frame buffer.
; Locals: [bp-2] c0, [bp-4] c1, [bp-6] r0, [bp-8] r1, [bp-10] height
; Keeps: all registers
DrawSprite:
        push bp
        mov  bp, sp
        sub  sp, 10
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        push es
        test word [bp+10], SPR_BLINK
        jz   .no_blink
        test word [frame_count], 1  ; blinking: skip odd frames
        jz   .no_blink
        jmp  .done
.no_blink:
        mov  word [bp-10], 16       ; height
        test word [bp+10], SPR_TALL
        jz   .h_ok
        mov  word [bp-10], 32
.h_ok:  mov  ax, [bp+4]             ; c0 = max(0, -x)
        neg  ax
        cmp  ax, 0
        jge  .c0
        xor  ax, ax
.c0:    mov  [bp-2], ax
        mov  ax, SCREEN_W           ; c1 = min(16, 320 - x)
        sub  ax, [bp+4]
        cmp  ax, 16
        jle  .c1
        mov  ax, 16
.c1:    mov  [bp-4], ax
        cmp  ax, [bp-2]
        jg   .see_x
        jmp  .done                  ; nothing visible
.see_x: mov  ax, [bp+6]             ; r0 = max(0, -y)
        neg  ax
        cmp  ax, 0
        jge  .r0
        xor  ax, ax
.r0:    mov  [bp-6], ax
        mov  ax, PLAY_H             ; r1 = min(height, 192 - y)
        sub  ax, [bp+6]
        cmp  ax, [bp-10]
        jle  .r1
        mov  ax, [bp-10]
.r1:    mov  [bp-8], ax
        cmp  ax, [bp-6]
        jg   .see_y
        jmp  .done
.see_y: mov  ax, [bp+6]             ; DI = (y + r0)*320 + x + c0
        add  ax, [bp-6]
        mov  di, ax
        shl  di, 8
        shl  ax, 6
        add  di, ax
        add  di, [bp+4]
        add  di, [bp-2]
        mov  bx, [bp-6]             ; BX = start of picture row r0
        shl  bx, 4
        add  bx, [bp+8]
        mov  es, [fb_seg]
        mov  dx, [bp-8]
        sub  dx, [bp-6]             ; DX = rows to draw
.row:   mov  cx, [bp-4]
        sub  cx, [bp-2]             ; CX = pixels in a row
        push di
        test word [bp+10], SPR_MIRROR
        jnz  .mirror
        mov  si, bx
        add  si, [bp-2]
        test word [bp+10], SPR_OPAQUE
        jz   .npix
        cld                         ; solid tile: copy the whole row at once
        rep  movsb
        jmp  .row_end
.npix:  mov  al, [si]               ; normal: left to right
        inc  si
        or   al, al
        jz   .nskip                 ; colour 0 = see-through
        mov  [es:di], al
.nskip: inc  di
        loop .npix
        jmp  .row_end
.mirror:
        mov  si, bx                 ; mirrored: read the row right to left
        add  si, 15
        sub  si, [bp-2]
.mpix:  mov  al, [si]
        dec  si
        or   al, al
        jz   .mskip
        mov  [es:di], al
.mskip: inc  di
        loop .mpix
.row_end:
        pop  di
        add  di, SCREEN_W           ; next screen row
        add  bx, 16                 ; next picture row
        dec  dx
        jnz  .row
.done:  pop  es
        pop  di
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        mov  sp, bp
        pop  bp
        ret  8

; Our own pictures: 16 numbers per row (one palette colour per pixel, 0 =
; see-through).  The comment shows the row with one letter per colour:
; K black, W white, R red, N brown, S skin, B blue, O brick, M mortar,
; Y/D "?" yellow/dark, G/H/L greens, A gray, C gold, T tan, Z dark gray,
; E yellow, X dark brown, Q orange, I light gray.  "times n" repeats a row.
; Small Mario standing (16x16, faces right)
spr_small_stand:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ....RRRRRR......
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRRRRRRRRR...
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0   ; ..RRRRRRRRRRRR..
        db  0, 0, 0, 0, 5, 6, 6, 6, 3, 2, 6, 6, 0, 0, 0, 0   ; ....NSSSWKSS....
        db  0, 0, 0, 5, 6, 6, 6, 6, 3, 2, 6, 6, 6, 0, 0, 0   ; ...NSSSSWKSSS...
        db  0, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NSSSSSSSSSS..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 6, 0, 0, 0, 0   ; ....SSSKKKKS....
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0   ; .....SSSSSS.....
        db  0, 0, 0, 0, 4, 7, 4, 4, 4, 4, 7, 4, 0, 0, 0, 0   ; ....RBRRRRBR....
        db  0, 0, 0, 4, 4, 7, 4, 4, 4, 4, 7, 4, 4, 0, 0, 0   ; ...RRBRRRRBRR...
        db  0, 0, 6, 6, 7, 7, 7,19,19, 7, 7, 7, 6, 6, 0, 0   ; ..SSBBBEEBBBSS..
        db  0, 0, 6, 6, 7, 7, 7, 7, 7, 7, 7, 7, 6, 6, 0, 0   ; ..SSBBBBBBBBSS..
        db  0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0, 0   ; ....BBBBBBBB....
        db  0, 0, 0, 0, 7, 7, 7, 0, 0, 7, 7, 7, 0, 0, 0, 0   ; ....BBB..BBB....
        db  0, 0, 0, 2, 2, 2, 2, 0, 0, 2, 2, 2, 2, 0, 0, 0   ; ...KKKK..KKKK...
        db  0, 0, 2, 2, 2, 2, 2, 0, 0, 2, 2, 2, 2, 2, 0, 0   ; ..KKKKK..KKKKK..

; Small Mario walking, frame 1 (legs apart)
spr_small_run:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ....RRRRRR......
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRRRRRRRRR...
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0   ; ..RRRRRRRRRRRR..
        db  0, 0, 0, 0, 5, 6, 6, 6, 3, 2, 6, 6, 0, 0, 0, 0   ; ....NSSSWKSS....
        db  0, 0, 0, 5, 6, 6, 6, 6, 3, 2, 6, 6, 6, 0, 0, 0   ; ...NSSSSWKSSS...
        db  0, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NSSSSSSSSSS..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 6, 0, 0, 0, 0   ; ....SSSKKKKS....
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0   ; .....SSSSSS.....
        db  0, 0, 0, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0, 0   ; ...RRRBRRBRR....
        db  0, 6, 6, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 6, 6, 0   ; .SSRRRBRRBRRRSS.
        db  0, 6, 6, 0, 7, 7, 7,19,19, 7, 7, 7, 0, 6, 6, 0   ; .SS.BBBEEBBB.SS.
        db  0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; ....BBBBBBBBB...
        db  0, 0, 0, 7, 7, 7, 7, 0, 0, 0, 7, 7, 7, 7, 0, 0   ; ...BBBB...BBBB..
        db  0, 0, 7, 7, 7, 0, 0, 0, 0, 0, 0, 7, 7, 7, 0, 0   ; ..BBB......BBB..
        db  0, 2, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 0   ; .KKKK.......KKK.
        db  0, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2   ; .KKK........KKKK

; Small Mario walking, frame 2 (legs together)
spr_small_run2:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ....RRRRRR......
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRRRRRRRRR...
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0   ; ..RRRRRRRRRRRR..
        db  0, 0, 0, 0, 5, 6, 6, 6, 3, 2, 6, 6, 0, 0, 0, 0   ; ....NSSSWKSS....
        db  0, 0, 0, 5, 6, 6, 6, 6, 3, 2, 6, 6, 6, 0, 0, 0   ; ...NSSSSWKSSS...
        db  0, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NSSSSSSSSSS..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 6, 0, 0, 0, 0   ; ....SSSKKKKS....
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0   ; .....SSSSSS.....
        db  0, 0, 0, 0, 4, 7, 4, 4, 4, 4, 7, 4, 0, 0, 0, 0   ; ....RBRRRRBR....
        db  0, 0, 0, 4, 4, 7, 4, 4, 4, 4, 7, 4, 4, 0, 0, 0   ; ...RRBRRRRBRR...
        db  0, 0, 0, 6, 7, 7, 7,19,19, 7, 7, 7, 6, 0, 0, 0   ; ...SBBBEEBBBS...
        db  0, 0, 0, 6, 7, 7, 7, 7, 7, 7, 7, 7, 6, 0, 0, 0   ; ...SBBBBBBBBS...
        db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 0, 0, 0, 0, 0   ; .....BBBBBB.....
        db  0, 0, 0, 0, 0, 0, 7, 7, 7, 7, 0, 0, 0, 0, 0, 0   ; ......BBBB......
        db  0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 0, 0, 0, 0, 0, 0   ; .....KKKKK......
        db  0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 0, 0, 0, 0, 0   ; .....KKKKKK.....

; Small Mario jumping
spr_small_jump:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 6, 6, 0   ; ....RRRRRR...SS.
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 6, 6, 0   ; ...RRRRRRRRR.SS.
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 6, 0   ; ..RRRRRRRRRRRRS.
        db  0, 0, 0, 0, 5, 6, 6, 6, 3, 2, 6, 6, 0, 4, 0, 0   ; ....NSSSWKSS.R..
        db  0, 0, 0, 5, 6, 6, 6, 6, 3, 2, 6, 6, 6, 4, 0, 0   ; ...NSSSSWKSSSR..
        db  0, 0, 0, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 4, 0, 0   ; ...NSSSSSSSSSR..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 6, 4, 0, 0, 0   ; ....SSSKKKKSR...
        db  0, 0, 4, 4, 4, 6, 6, 6, 6, 6, 6, 4, 4, 0, 0, 0   ; ..RRRSSSSSSRR...
        db  0, 4, 4, 4, 4, 7, 4, 4, 4, 4, 7, 4, 0, 0, 0, 0   ; .RRRRBRRRRBR....
        db  6, 6, 4, 4, 4, 7, 4, 4, 4, 4, 7, 4, 0, 0, 0, 0   ; SSRRRBRRRRBR....
        db  6, 6, 0, 7, 7, 7, 7,19,19, 7, 7, 7, 0, 0, 0, 0   ; SS.BBBBEEBBB....
        db  0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0, 2, 2   ; ...BBBBBBBBBB.KK
        db  0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 2, 2   ; ..BBBBBBBBBBBBKK
        db  0, 2, 7, 7, 7, 7, 7, 0, 0, 0, 0, 7, 7, 7, 2, 0   ; .KBBBBB....BBBK.
        db  0, 2, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; .KKKK...........
        db  0, 0, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ..KKK...........

; Super Mario standing (16x32)
spr_super_stand:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ....RRRRRR......
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRRRRRRRRR...
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0   ; ..RRRRRRRRRRRR..
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0   ; ..RRRRRRRRRRRRR.
        db  0, 0, 0, 0, 5, 5, 6, 6, 6, 3, 2, 6, 0, 0, 0, 0   ; ....NNSSSWKS....
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 3, 2, 6, 6, 0, 0, 0   ; ...NSNSSSWKSS...
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NSNSSSSSSSS..
        db  0, 0, 0, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NNSSSSSSSSS..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 2, 6, 0, 0, 0   ; ....SSSKKKKKS...
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0, 0   ; .....SSSSSSSS...
        db  0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 0, 0, 0, 0, 0, 0   ; ......SSSS......
        db  0, 0, 0, 0, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0   ; ....RRRBRRBRR...
        db  0, 0, 0, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 0, 0   ; ...RRRRBRRBRRR..
        db  0, 0, 4, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 4, 0   ; ..RRRRRBRRBRRRR.
        db  0, 0, 4, 4, 4, 4, 4, 7, 7, 7, 7, 4, 4, 4, 4, 0   ; ..RRRRRBBBBRRRR.
        db  0, 6, 6, 4, 4, 4, 7, 7, 7, 7, 7, 7, 4, 4, 6, 6   ; .SSRRRBBBBBBRRSS
        db  0, 6, 6, 6, 4, 7, 7,19, 7, 7,19, 7, 7, 6, 6, 6   ; .SSSRBBEBBEBBSSS
        db  0, 6, 6, 6, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 6, 6   ; .SSS.BBBBBBBB.SS
        db  0, 0, 6, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; ..S..BBBBBBBB...
        times 3 db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; .....BBBBBBBB...
        db  0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0   ; ....BBBBBBBBBB..
        times 2 db  0, 0, 0, 0, 7, 7, 7, 7, 0, 0, 7, 7, 7, 7, 0, 0   ; ....BBBB..BBBB..
        times 3 db  0, 0, 0, 0, 7, 7, 7, 0, 0, 0, 0, 7, 7, 7, 0, 0   ; ....BBB....BBB..
        db  0, 0, 0, 2, 2, 2, 2, 0, 0, 0, 0, 2, 2, 2, 2, 0   ; ...KKKK....KKKK.
        times 2 db  0, 0, 2, 2, 2, 2, 2, 0, 0, 0, 0, 2, 2, 2, 2, 2   ; ..KKKKK....KKKKK
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Super Mario walking, frame 1
spr_super_run:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ....RRRRRR......
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRRRRRRRRR...
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0   ; ..RRRRRRRRRRRR..
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0   ; ..RRRRRRRRRRRRR.
        db  0, 0, 0, 0, 5, 5, 6, 6, 6, 3, 2, 6, 0, 0, 0, 0   ; ....NNSSSWKS....
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 3, 2, 6, 6, 0, 0, 0   ; ...NSNSSSWKSS...
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NSNSSSSSSSS..
        db  0, 0, 0, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NNSSSSSSSSS..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 2, 6, 0, 0, 0   ; ....SSSKKKKKS...
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0, 0   ; .....SSSSSSSS...
        db  0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 0, 0, 0, 0, 0, 0   ; ......SSSS......
        db  0, 0, 0, 0, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0   ; ....RRRBRRBRR...
        db  0, 0, 4, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 0, 0   ; ..RRRRRBRRBRRR..
        db  0, 4, 4, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 4, 0   ; .RRRRRRBRRBRRRR.
        db  6, 6, 4, 4, 4, 4, 4, 7, 7, 7, 7, 4, 4, 4, 6, 6   ; SSRRRRRBBBBRRRSS
        db  6, 6, 0, 0, 4, 4, 7, 7, 7, 7, 7, 7, 4, 0, 6, 6   ; SS..RRBBBBBBR.SS
        db  0, 0, 0, 0, 4, 7, 7,19, 7, 7,19, 7, 7, 0, 0, 0   ; ....RBBEBBEBB...
        times 2 db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; .....BBBBBBBB...
        db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0   ; .....BBBBBBBBB..
        db  0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0   ; ....BBBBBBBBBB..
        db  0, 0, 0, 7, 7, 7, 7, 7, 0, 0, 7, 7, 7, 7, 7, 0   ; ...BBBBB..BBBBB.
        db  0, 0, 0, 7, 7, 7, 7, 0, 0, 0, 0, 7, 7, 7, 7, 0   ; ...BBBB....BBBB.
        db  0, 0, 7, 7, 7, 7, 0, 0, 0, 0, 0, 0, 7, 7, 7, 0   ; ..BBBB......BBB.
        db  0, 0, 7, 7, 7, 0, 0, 0, 0, 0, 0, 0, 7, 7, 7, 0   ; ..BBB.......BBB.
        times 2 db  0, 7, 7, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 7, 0   ; .BBB.........BB.
        db  2, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2   ; KKKK........KKKK
        db  2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2   ; KKK.........KKKK
        db  2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2   ; KKK..........KKK
        times 2 db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Super Mario walking, frame 2
spr_super_run2:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ....RRRRRR......
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRRRRRRRRR...
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0   ; ..RRRRRRRRRRRR..
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0   ; ..RRRRRRRRRRRRR.
        db  0, 0, 0, 0, 5, 5, 6, 6, 6, 3, 2, 6, 0, 0, 0, 0   ; ....NNSSSWKS....
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 3, 2, 6, 6, 0, 0, 0   ; ...NSNSSSWKSS...
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NSNSSSSSSSS..
        db  0, 0, 0, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0   ; ...NNSSSSSSSSS..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 2, 6, 0, 0, 0   ; ....SSSKKKKKS...
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 6, 6, 0, 0, 0   ; .....SSSSSSSS...
        db  0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 0, 0, 0, 0, 0, 0   ; ......SSSS......
        db  0, 0, 0, 0, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0   ; ....RRRBRRBRR...
        db  0, 0, 0, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 0, 0   ; ...RRRRBRRBRRR..
        db  0, 0, 4, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 4, 4, 0   ; ..RRRRRBRRBRRRR.
        db  0, 0, 4, 4, 4, 4, 4, 7, 7, 7, 7, 4, 4, 4, 4, 0   ; ..RRRRRBBBBRRRR.
        db  0, 6, 6, 4, 4, 4, 7, 7, 7, 7, 7, 7, 4, 4, 6, 6   ; .SSRRRBBBBBBRRSS
        db  0, 6, 6, 6, 4, 7, 7,19, 7, 7,19, 7, 7, 6, 6, 6   ; .SSSRBBEBBEBBSSS
        db  0, 6, 6, 6, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 6, 6   ; .SSS.BBBBBBBB.SS
        db  0, 0, 6, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; ..S..BBBBBBBB...
        times 3 db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; .....BBBBBBBB...
        times 2 db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0, 0   ; .....BBBBBBB....
        times 4 db  0, 0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 0, 0, 0, 0, 0   ; ......BBBBB.....
        db  0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 0, 0, 0, 0, 0   ; .....KKKKKK.....
        db  0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 2, 0, 0, 0, 0   ; .....KKKKKKK....
        db  0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 2, 2, 0, 0, 0, 0   ; ....KKKKKKKK....
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Super Mario jumping
spr_super_jump:
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 6, 6, 0   ; ....RRRRRR...SS.
        db  0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0, 6, 6, 0   ; ...RRRRRRRRR.SS.
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 6, 6, 0   ; ..RRRRRRRRRRRSS.
        db  0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 6, 0   ; ..RRRRRRRRRRRRS.
        db  0, 0, 0, 0, 5, 5, 6, 6, 6, 3, 2, 6, 0, 4, 0, 0   ; ....NNSSSWKS.R..
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 3, 2, 6, 6, 4, 0, 0   ; ...NSNSSSWKSSR..
        db  0, 0, 0, 5, 6, 5, 6, 6, 6, 6, 6, 6, 6, 4, 0, 0   ; ...NSNSSSSSSSR..
        db  0, 0, 0, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 4, 0, 0   ; ...NNSSSSSSSSR..
        db  0, 0, 0, 0, 6, 6, 6, 2, 2, 2, 2, 2, 6, 4, 0, 0   ; ....SSSKKKKKSR..
        db  0, 0, 0, 0, 0, 6, 6, 6, 6, 6, 6, 6, 6, 4, 0, 0   ; .....SSSSSSSSR..
        db  0, 0, 0, 0, 0, 0, 6, 6, 6, 6, 4, 4, 4, 0, 0, 0   ; ......SSSSRRR...
        db  0, 0, 0, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0   ; ...RRRRBRRBRR...
        db  0, 0, 4, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0   ; ..RRRRRBRRBRR...
        db  0, 4, 4, 4, 4, 4, 4, 7, 4, 4, 7, 4, 4, 0, 0, 0   ; .RRRRRRBRRBRR...
        db  6, 6, 4, 4, 4, 4, 4, 7, 7, 7, 7, 4, 4, 0, 0, 0   ; SSRRRRRBBBBRR...
        db  6, 6, 0, 0, 4, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; SS..RBBBBBBBB...
        db  0, 0, 0, 0, 0, 7, 7,19, 7, 7,19, 7, 7, 0, 0, 0   ; .....BBEBBEBB...
        db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0, 0   ; .....BBBBBBBB...
        db  0, 0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0, 0   ; .....BBBBBBBBB..
        db  0, 0, 0, 0, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 0   ; ....BBBBBBBBBBB.
        db  0, 0, 0, 7, 7, 7, 7, 7, 7, 0, 7, 7, 7, 7, 7, 7   ; ...BBBBBB.BBBBBB
        db  0, 0, 7, 7, 7, 7, 7, 7, 0, 0, 0, 7, 7, 7, 7, 2   ; ..BBBBBB...BBBBK
        db  0, 7, 7, 7, 7, 7, 7, 0, 0, 0, 0, 0, 7, 7, 2, 2   ; .BBBBBB.....BBKK
        db  0, 7, 7, 7, 7, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2   ; .BBBB........KKK
        db  2, 7, 7, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0   ; KBBB..........K.
        times 2 db  2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; KKK.............
        db  2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; KK..............
        times 4 db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Goomba
spr_goomba:
        db  0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0   ; ......NNNN......
        db  0, 0, 0, 0, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0   ; ....NNNNNNNN....
        db  0, 0, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0   ; ...NNNNNNNNNN...
        db  0, 0, 5, 5, 2, 2, 5, 5, 5, 5, 2, 2, 5, 5, 0, 0   ; ..NNKKNNNNKKNN..
        db  0, 5, 5, 5, 3, 2, 5, 5, 5, 5, 2, 3, 5, 5, 5, 0   ; .NNNWKNNNNKWNNN.
        db  0, 5, 5, 5, 3, 2, 2, 5, 5, 2, 2, 3, 5, 5, 5, 0   ; .NNNWKKNNKKWNNN.
        db  5, 5, 5, 5, 3, 3, 2, 5, 5, 2, 3, 3, 5, 5, 5, 5   ; NNNNWWKNNKWWNNNN
        times 2 db  5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5   ; NNNNNNNNNNNNNNNN
        db  0, 5, 5, 5, 5,17,17,17,17,17,17, 5, 5, 5, 5, 0   ; .NNNNTTTTTTNNNN.
        times 2 db  0, 0, 0, 0,17,17,17,17,17,17,17,17, 0, 0, 0, 0   ; ....TTTTTTTT....
        db  0, 0, 0, 2, 2,17,17,17,17,17,17, 2, 2, 0, 0, 0   ; ...KKTTTTTTKK...
        db  0, 0, 2, 2, 2, 2,17,17,17,17, 2, 2, 2, 2, 0, 0   ; ..KKKKTTTTKKKK..
        db  0, 0, 2, 2, 2, 2, 2, 0, 0, 2, 2, 2, 2, 2, 0, 0   ; ..KKKKK..KKKKK..
        db  0, 0, 0, 2, 2, 2, 0, 0, 0, 0, 2, 2, 2, 0, 0, 0   ; ...KKK....KKK...

; Goomba after a stomp
spr_goomba_flat:
        times 10 db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................
        db  0, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0   ; ..NNNNNNNNNNNN..
        db  0, 5, 5, 2, 2, 3, 5, 5, 5, 5, 3, 2, 2, 5, 5, 0   ; .NNKKWNNNNWKKNN.
        db  5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5   ; NNNNNNNNNNNNNNNN
        db  0, 5, 5,17,17,17,17,17,17,17,17,17,17, 5, 5, 0   ; .NNTTTTTTTTTTNN.
        db  0, 2, 2, 2, 2, 2, 0, 0, 0, 0, 2, 2, 2, 2, 2, 0   ; .KKKKK....KKKKK.
        db  0, 0, 2, 2, 2, 0, 0, 0, 0, 0, 0, 2, 2, 2, 0, 0   ; ..KKK......KKK..

; Koopa (faces left)
spr_koopa:
        db  0, 0,17,17, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ..TT............
        db  0,17,17,17,17, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; .TTTT...........
        db  0,17, 2,17,17, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; .TKTT...........
        db  0,17,17,17,17, 0, 0, 0,13,13,13,13,13, 0, 0, 0   ; .TTTT...HHHHH...
        db  0, 0,17,17,17, 0, 0,13,12,12,14,12,12,13, 0, 0   ; ..TTT..HGGLGGH..
        db  0, 0,17,17,17, 0,13,12,14,12,12,12,14,12,13, 0   ; ..TTT.HGLGGGLGH.
        db  0, 0,17,17, 0,13,12,12,12,13,12,12,12,12,13, 0   ; ..TT.HGGGHGGGGH.
        db  0, 0, 0,17,17,13,12,14,12,12,12,14,12,12,13, 0   ; ...TTHGLGGGLGGH.
        db  0, 0, 0,17,17,13,12,12,12,13,12,12,12,12,13, 0   ; ...TTHGGGHGGGGH.
        db  0, 0, 0, 0,13,12,12,14,12,12,12,14,12,12,13, 0   ; ....HGGLGGGLGGH.
        db  0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 0   ; ....WWWWWWWWWWW.
        db  0, 0, 0,17,17, 3, 3, 3, 3, 3, 3, 3, 3,17,17, 0   ; ...TTWWWWWWWWTT.
        db  0, 0, 0,17,17,17, 0, 0, 0, 0, 0,17,17,17, 0, 0   ; ...TTT.....TTT..
        db  0, 0,22,22,22, 0, 0, 0, 0, 0,22,22,22, 0, 0, 0   ; ..QQQ.....QQQ...
        db  0,22,22,22,22, 0, 0, 0, 0,22,22,22,22, 0, 0, 0   ; .QQQQ....QQQQ...
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Koopa shell
spr_shell:
        times 6 db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................
        db  0, 0, 0, 0, 0,13,13,13,13,13,13, 0, 0, 0, 0, 0   ; .....HHHHHH.....
        db  0, 0, 0,13,13,12,12,14,12,12,14,13,13, 0, 0, 0   ; ...HHGGLGGLHH...
        db  0, 0,13,12,12,12,13,12,12,12,13,12,12,13, 0, 0   ; ..HGGGHGGGHGGH..
        db  0,13,12,14,12,12,12,13,12,12,12,14,12,12,13, 0   ; .HGLGGGHGGGLGGH.
        db  0,13,12,12,12,13,12,12,12,13,12,12,12,12,13, 0   ; .HGGGHGGGHGGGGH.
        db  0,13,12,12,14,12,12,12,14,12,12,12,14,12,13, 0   ; .HGGLGGGLGGGLGH.
        db  3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3   ; WWWWWWWWWWWWWWWW
        db  0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 0   ; .WWWWWWWWWWWWWW.
        db  0, 0,13,13,13,13,13,13,13,13,13,13,13,13, 0, 0   ; ..HHHHHHHHHHHH..
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Mushroom
spr_mushroom:
        db  0, 0, 0, 0, 0, 0, 4, 4, 4, 4, 0, 0, 0, 0, 0, 0   ; ......RRRR......
        db  0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0   ; ....RRRRRRRR....
        db  0, 0, 0, 4, 4, 3, 3, 4, 4, 4, 4, 4, 4, 0, 0, 0   ; ...RRWWRRRRRR...
        db  0, 0, 4, 4, 3, 3, 3, 3, 4, 4, 3, 3, 4, 4, 0, 0   ; ..RRWWWWRRWWRR..
        db  0, 4, 4, 4, 3, 3, 3, 3, 4, 4, 3, 3, 3, 4, 4, 0   ; .RRRWWWWRRWWWRR.
        db  0, 4, 4, 4, 4, 3, 3, 4, 4, 4, 4, 3, 3, 4, 4, 0   ; .RRRRWWRRRRWWRR.
        db  4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4   ; RRRRRRRRRRRRRRRR
        db  4, 4, 3, 3, 4, 4, 4, 4, 4, 4, 4, 3, 3, 4, 4, 4   ; RRWWRRRRRRRWWRRR
        db  4, 3, 3, 3, 3, 4, 4, 4, 4, 4, 3, 3, 3, 3, 4, 4   ; RWWWWRRRRRWWWWRR
        db  0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 0   ; .RRRRRRRRRRRRRR.
        db  0, 0, 0, 0,17,17,17,17,17,17,17,17, 0, 0, 0, 0   ; ....TTTTTTTT....
        times 2 db  0, 0, 0,17,17,17, 2,17,17, 2,17,17,17, 0, 0, 0   ; ...TTTKTTKTTT...
        db  0, 0, 0,17,17,17,17,17,17,17,17,17,17, 0, 0, 0   ; ...TTTTTTTTTT...
        db  0, 0, 0, 0,17,17,17,17,17,17,17,17, 0, 0, 0, 0   ; ....TTTTTTTT....
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Coin (map coin and coin pop)
spr_coin:
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................
        db  0, 0, 0, 0, 0, 0,16,16,16,16, 0, 0, 0, 0, 0, 0   ; ......CCCC......
        db  0, 0, 0, 0, 0,16,19,19,19,19,16, 0, 0, 0, 0, 0   ; .....CEEEEC.....
        db  0, 0, 0, 0,16,19,19,16,16,19,19,16, 0, 0, 0, 0   ; ....CEECCEEC....
        db  0, 0, 0, 0,16,19,16,16,16,16,19,16, 0, 0, 0, 0   ; ....CECCCCEC....
        times 4 db  0, 0, 0, 0,16,19,16, 3,16,16,19,16, 0, 0, 0, 0   ; ....CECWCCEC....
        times 2 db  0, 0, 0, 0,16,19,16,16,16,16,19,16, 0, 0, 0, 0   ; ....CECCCCEC....
        db  0, 0, 0, 0,16,19,19,16,16,19,19,16, 0, 0, 0, 0   ; ....CEECCEEC....
        db  0, 0, 0, 0, 0,16,19,19,19,19,16, 0, 0, 0, 0, 0   ; .....CEEEEC.....
        db  0, 0, 0, 0, 0, 0,16,16,16,16, 0, 0, 0, 0, 0, 0   ; ......CCCC......
        times 2 db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Flag on the pole
spr_flag:
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3   ; ..............WW
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3   ; ............WWWW
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3, 3   ; ..........WWWWWW
        db  0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3,13,13, 3, 3   ; ........WWWWHHWW
        db  0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3,13,13,13, 3, 3   ; ......WWWWWHHHWW
        db  0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 3,13,13,13, 3, 3   ; ....WWWWWWWHHHWW
        db  0, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3,13,13, 3, 3   ; ..WWWWWWWWWWHHWW
        db  3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3   ; WWWWWWWWWWWWWWWW
        db  0, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3   ; ..WWWWWWWWWWWWWW
        db  0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3   ; ....WWWWWWWWWWWW
        db  0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3   ; ......WWWWWWWWWW
        db  0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3, 3, 3, 3   ; ........WWWWWWWW
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3, 3, 3   ; ..........WWWWWW
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3, 3   ; ............WWWW
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3   ; ..............WW
        db  0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0   ; ................

; Tile 1: ground
tile_ground:
        db 22,22,22,22,22,22,22,22,22,21,22,22,22,22,22,22   ; QQQQQQQQQXQQQQQQ
        times 3 db 22, 5, 5, 5, 5, 5, 5, 5, 5,21,22, 5, 5, 5, 5,21   ; QNNNNNNNNXQNNNNX
        db 22, 5, 5, 5, 5, 5, 5, 5, 5,21,21, 5, 5, 5, 5,21   ; QNNNNNNNNXXNNNNX
        db 22, 5, 5, 5, 5, 5, 5, 5, 5,21,22,21, 5, 5, 5,21   ; QNNNNNNNNXQXNNNX
        db 22, 5, 5, 5, 5, 5, 5, 5, 5,21,22,22,21,21,21,22   ; QNNNNNNNNXQQXXXQ
        db 22, 5, 5, 5, 5, 5, 5, 5, 5,21,22, 5, 5, 5, 5,21   ; QNNNNNNNNXQNNNNX
        db 21,21, 5, 5, 5, 5, 5, 5,21,22,22, 5, 5, 5, 5,21   ; XXNNNNNNXQQNNNNX
        db 22,22,21,21, 5, 5, 5, 5,21,22, 5, 5, 5, 5, 5,21   ; QQXXNNNNXQNNNNNX
        db 22, 5, 5,22,21,21,21,21,22, 5, 5, 5, 5, 5, 5,21   ; QNNQXXXXQNNNNNNX
        times 2 db 22, 5, 5,22, 5, 5, 5,21,22, 5, 5, 5, 5, 5, 5,21   ; QNNQNNNXQNNNNNNX
        db 22, 5, 5,22, 5, 5, 5,21,22, 5, 5, 5, 5, 5,21,21   ; QNNQNNNXQNNNNNXX
        db 22, 5, 5,22, 5, 5, 5,21,22,21,21,21,21,21,21,22   ; QNNQNNNXQXXXXXXQ
        db 21,21,21,21,21,21,21,21,21,21,22,22,22,22,22,21   ; XXXXXXXXXXQQQQQX

; Tile 2: brick
tile_brick:
        db  9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9   ; MMMMMMMMMMMMMMMM
        times 3 db  8, 8, 8, 8, 8, 8, 8, 9, 8, 8, 8, 8, 8, 8, 8, 9   ; OOOOOOOMOOOOOOOM
        db  9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9   ; MMMMMMMMMMMMMMMM
        times 3 db  8, 8, 8, 9, 8, 8, 8, 8, 8, 8, 8, 9, 8, 8, 8, 8   ; OOOMOOOOOOOMOOOO
        db  9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9   ; MMMMMMMMMMMMMMMM
        times 3 db  8, 8, 8, 8, 8, 8, 8, 9, 8, 8, 8, 8, 8, 8, 8, 9   ; OOOOOOOMOOOOOOOM
        db  9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9   ; MMMMMMMMMMMMMMMM
        times 3 db  8, 8, 8, 9, 8, 8, 8, 8, 8, 8, 8, 9, 8, 8, 8, 8   ; OOOMOOOOOOOMOOOO

; Tiles 3 and 4: "?" block
tile_question:
        db 11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11   ; DDDDDDDDDDDDDDDD
        db 11,10,10,10,10,10,10,10,10,10,10,10,10,10,10, 2   ; DYYYYYYYYYYYYYYK
        db 11,10, 2,10,10,10,10,10,10,10,10,10,10, 2,10, 2   ; DYKYYYYYYYYYYKYK
        db 11,10,10,10,10, 3, 3, 3, 3, 3,10,10,10,10,10, 2   ; DYYYYWWWWWYYYYYK
        db 11,10,10,10, 3, 3,11,11,11, 3, 3,10,10,10,10, 2   ; DYYYWWDDDWWYYYYK
        db 11,10,10,10, 3, 3,11,10,10, 3, 3,11,10,10,10, 2   ; DYYYWWDYYWWDYYYK
        db 11,10,10,10,10,11,11,10,10, 3, 3,11,10,10,10, 2   ; DYYYYDDYYWWDYYYK
        db 11,10,10,10,10,10,10,10, 3, 3,11,11,10,10,10, 2   ; DYYYYYYYWWDDYYYK
        db 11,10,10,10,10,10,10, 3, 3,11,11,10,10,10,10, 2   ; DYYYYYYWWDDYYYYK
        db 11,10,10,10,10,10,10, 3, 3,11,10,10,10,10,10, 2   ; DYYYYYYWWDYYYYYK
        db 11,10,10,10,10,10,10,10,11,11,10,10,10,10,10, 2   ; DYYYYYYYDDYYYYYK
        db 11,10,10,10,10,10,10, 3, 3,10,10,10,10,10,10, 2   ; DYYYYYYWWYYYYYYK
        db 11,10,10,10,10,10,10, 3, 3,11,10,10,10,10,10, 2   ; DYYYYYYWWDYYYYYK
        db 11,10, 2,10,10,10,10,10,11,11,10,10,10, 2,10, 2   ; DYKYYYYYDDYYYKYK
        db 11,10,10,10,10,10,10,10,10,10,10,10,10,10,10, 2   ; DYYYYYYYYYYYYYYK
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK

; Tile 5: empty block
tile_empty:
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK
        db  2,21, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,21, 2   ; KXNNNNNNNNNNNNXK
        db  2, 5, 2, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 2, 5, 2   ; KNKNNNNNNNNNNKNK
        times 10 db  2, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 2   ; KNNNNNNNNNNNNNNK
        db  2, 5, 2, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 2, 5, 2   ; KNKNNNNNNNNNNKNK
        db  2,21, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,21, 2   ; KXNNNNNNNNNNNNXK
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK

; Tile 6: pipe top left
tile_pipe_tl:
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK
        times 14 db  2,14,14,12,12,12,12,12,12,12,12,12,12,12,12,12   ; KLLGGGGGGGGGGGGG
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK

; Tile 7: pipe top right
tile_pipe_tr:
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK
        times 14 db 12,12,12,12,12,12,12,12,12,13,13,12,13,13,13, 2   ; GGGGGGGGGHHGHHHK
        db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK

; Tile 8: pipe body left
tile_pipe_bl:
        times 16 db  0, 0, 2,14,14,12,12,12,12,12,12,12,12,12,12,12   ; ..KLLGGGGGGGGGGG

; Tile 9: pipe body right
tile_pipe_br:
        times 16 db 12,12,12,12,12,12,12,13,13,12,13,13, 2, 0, 0, 0   ; GGGGGGGHHGHHK...

; Tile 10: stair block
tile_stair:
        db 22, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,21   ; QNNNNNNNNNNNNNNX
        db  5,22, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,21,21   ; NQNNNNNNNNNNNNXX
        db  5, 5,22, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5,21,21,21   ; NNQNNNNNNNNNNXXX
        db  5, 5, 5,22,22,22,22,22,22,22,22,22,22,21,21,21   ; NNNQQQQQQQQQQXXX
        times 8 db  5, 5, 5,22, 5, 5, 5, 5, 5, 5, 5, 5,21,21,21,21   ; NNNQNNNNNNNNXXXX
        db  5, 5, 5,21,21,21,21,21,21,21,21,21,21,21,21,21   ; NNNXXXXXXXXXXXXX
        db  5, 5,21,21,21,21,21,21,21,21,21,21,21,21,21,21   ; NNXXXXXXXXXXXXXX
        db  5,21,21,21,21,21,21,21,21,21,21,21,21,21,21,21   ; NXXXXXXXXXXXXXXX
        db 21,21,21,21,21,21,21,21,21,21,21,21,21,21,21,21   ; XXXXXXXXXXXXXXXX

; Tile 12: flag pole
tile_pole:
        times 16 db  0, 0, 0, 0, 0, 0, 0,14,13, 0, 0, 0, 0, 0, 0, 0   ; .......LH.......

; Tile 14: castle door (not solid)
tile_door:
        times 16 db  2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2   ; KKKKKKKKKKKKKKKK

; ############################################################################
;  MODULE 4 OF 8: FRAME BUFFER AND CAMERA
;  Covers manual modules 5 (Frame Buffer) and 6 (Camera and Scrolling).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 5 - FRAME BUFFER
;  The picture is drawn in a second 64000-byte segment and then copied to
;  the screen in one go, so the player never sees half a frame (no flicker).
; ============================================================================

; AllocFrameBuffer - shrink our program to 64 KB (INT 21h AH=4Ah), then ask
; DOS for 64000 bytes (INT 21h AH=48h).  The new segment goes in fb_seg.
; Out: CF = 1 if DOS has no memory.   Keeps: all registers
AllocFrameBuffer:
        push ax
        push bx
        push es
        push cs
        pop  es                     ; ES = our own segment (the PSP)
        mov  ah, 4Ah
        mov  bx, COM_PARAGRAPHS
        int  21h
        jc   .fail
        mov  ah, 48h
        mov  bx, FB_PARAGRAPHS
        int  21h
        jc   .fail
        mov  [fb_seg], ax
        clc
.fail:  pop  es                     ; POP does not change the carry flag
        pop  bx
        pop  ax
        ret

; FreeFrameBuffer - give the memory back to DOS (INT 21h AH=49h).
FreeFrameBuffer:
        push ax
        push es
        mov  ax, [fb_seg]
        or   ax, ax
        jz   .done
        mov  es, ax
        mov  ah, 49h
        int  21h
.done:  pop  es
        pop  ax
        ret

; ClearFrameBuffer - start of a frame: sky in rows 0..191, black in the last
; 8 rows.  REP STOSW writes two pixels at a time.   Keeps: all registers
ClearFrameBuffer:
        push ax
        push cx
        push di
        push es
        mov  es, [fb_seg]
        xor  di, di
        cld
        mov  ax, (C_SKY << 8) | C_SKY
        mov  cx, FB_PLAY_WORDS
        rep  stosw
        mov  ax, (C_BLACK << 8) | C_BLACK
        mov  cx, FB_STRIP_WORDS
        rep  stosw
        pop  es
        pop  di
        pop  cx
        pop  ax
        ret

; ClearScreenColour(colour) - fill the whole buffer with one colour.
ClearScreenColour:
        push bp
        mov  bp, sp
        push ax
        push cx
        push di
        push es
        mov  es, [fb_seg]
        xor  di, di
        cld
        mov  al, [bp+4]
        mov  ah, al
        mov  cx, FB_WORDS
        rep  stosw
        pop  es
        pop  di
        pop  cx
        pop  ax
        pop  bp
        ret  2

; CopyFrameBuffer - end of a frame: copy the buffer to video memory with one
; REP MOVSW (32000 words).  DS points at the buffer during the copy and is
; put back afterwards.   Keeps: all registers
CopyFrameBuffer:
        push ax
        push cx
        push si
        push di
        push ds
        push es
        mov  ax, VIDEO_SEG
        mov  es, ax
        mov  ax, [fb_seg]           ; read this before DS changes
        mov  ds, ax
        xor  si, si
        xor  di, di
        mov  cx, FB_WORDS
        cld
        rep  movsw
        pop  es
        pop  ds
        pop  di
        pop  si
        pop  cx
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 6 - CAMERA AND SCROLLING
;  Everything lives in world coordinates.  Only drawing uses
;  screen_x = world_x - camera_x.
; ============================================================================

; UpdateCamera - the camera rule of Section 5.3, once per frame after Mario
; has moved:
;   1. screen_x = mario_world_x - camera_x
;   2. if screen_x > 160 then new_camera = mario_world_x - 160
;   3. new_camera is never more than 640 (end of the level)
;   4. the camera never goes back to the left
;   5. Mario cannot walk off the left edge of the screen (speed becomes 0)
;   6. only whole pixels are used, so the picture does not shake
; Keeps: all registers
UpdateCamera:
        push ax
        push bx
        mov  bx, [mario_world_x]
        mov  ax, bx
        sub  ax, [camera_x]         ; 1
        cmp  ax, CAMERA_FOLLOW_X
        jle  .left_wall             ; 2: not past the middle yet
        mov  ax, bx
        sub  ax, CAMERA_FOLLOW_X
        cmp  ax, CAMERA_MAX         ; 3
        jle  .not_end
        mov  ax, CAMERA_MAX
.not_end:
        cmp  ax, [camera_x]         ; 4
        jle  .left_wall
        mov  [camera_x], ax
.left_wall:                         ; 5
        mov  ax, [camera_x]
        cmp  bx, ax
        jge  .done
        mov  [mario_world_x], ax
        mov  byte [mario_world_x_fr], 0
        mov  word [mario_vx], 0
.done:  pop  bx
        pop  ax
        ret

; WorldToScreen(world_x) - Out: AX = world_x - camera_x
WorldToScreen:
        push bp
        mov  bp, sp
        mov  ax, [bp+4]
        sub  ax, [camera_x]
        pop  bp
        ret  2

; IsOnScreen(screen_x) - Out: AX = 1 if -16 < screen_x < 320, else 0
IsOnScreen:
        push bp
        mov  bp, sp
        mov  ax, [bp+4]
        cmp  ax, -TILE_SIZE
        jle  .no
        cmp  ax, SCREEN_W
        jge  .no
        mov  ax, 1
        jmp  .done
.no:    xor  ax, ax
.done:  pop  bp
        ret  2

; ############################################################################
;  MODULE 5 OF 8: KEYBOARD AND TIMER INTERRUPTS
;  Covers manual modules 7 (Keyboard Interrupt) and 8 (Timer and Game Clock).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 7 - KEYBOARD INTERRUPT
;  Our own INT 09h keeps a table of which keys are held, so Right, Shift and
;  Space can all work at the same time.
; ============================================================================

; InstallKeyboard - save the old INT 09h (AH=35h) and put ours in (AH=25h).
InstallKeyboard:
        push ax
        push bx
        push dx
        push es
        mov  ax, 3509h
        int  21h                    ; ES:BX = old handler
        mov  [old_int09], bx
        mov  [old_int09+2], es
        mov  ax, 2509h
        mov  dx, KeyboardISR        ; DS:DX = our handler
        int  21h
        pop  es
        pop  dx
        pop  bx
        pop  ax
        ret

; RemoveKeyboard - put the old INT 09h back so DOS can read keys again.
RemoveKeyboard:
        push ax
        push dx
        push ds
        mov  dx, [old_int09]
        mov  ax, [old_int09+2]
        or   ax, ax
        jz   .done
        mov  ds, ax
        mov  ax, 2509h
        int  21h
.done:  pop  ds
        pop  dx
        pop  ax
        ret

; KeyboardISR - runs on every key press and release.
;  - read the scan code from port 60h
;  - E0h is only a prefix (arrow keys): ignore it
;  - bit 7 set = released: key_state = 0
;  - bit 7 clear = pressed: key_state = 1, and key_hit = 1 if it was not
;    already held (so keeping a key down does not repeat)
;  - tell the interrupt controller we are done (OUT 20h, 20h) and IRET
; Keeps: all registers (flags come back with IRET)
KeyboardISR:
        push ax
        push bx
        push ds
        push cs
        pop  ds                     ; our variables, whatever DS was
        in   al, 60h
        cmp  al, 0E0h
        je   .eoi
        mov  bl, al
        and  bx, 007Fh              ; BX = key number
        test al, 80h
        jnz  .release
        cmp  byte [key_state+bx], 0
        jne  .held
        mov  byte [key_hit+bx], 1
.held:  mov  byte [key_state+bx], 1
        jmp  .eoi
.release:
        mov  byte [key_state+bx], 0
.eoi:   mov  al, 20h
        out  20h, al
        pop  ds
        pop  bx
        pop  ax
        iret

; KeyHit(scan) - Out: AX = 1 if the key was pressed since the last call.
KeyHit:
        push bp
        mov  bp, sp
        push bx
        mov  bx, [bp+4]
        and  bx, 007Fh
        xor  ax, ax
        cli                         ; read and clear in one go
        xchg al, [key_hit+bx]
        sti
        pop  bx
        pop  bp
        ret  2

; ClearKeyHits - forget all key presses (used when the state changes).
ClearKeyHits:
        push ax
        push cx
        push di
        push es
        push ds
        pop  es
        mov  di, key_hit
        mov  cx, 128
        xor  al, al
        cld
        cli
        rep  stosb
        sti
        pop  es
        pop  di
        pop  cx
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 8 - TIMER AND GAME CLOCK
;  The timer chip is set to 30 ticks a second (the physics numbers of the
;  manual are made for about 30 fps).  The game waits for each tick, so it
;  runs at the same speed on every PC.  No delay loops.
; ============================================================================

; InstallTimer - save the old INT 08h, install TimerISR and program the PIT:
; port 43h = command (36h = channel 0, low+high byte, mode 3),
; port 40h = divisor, low byte then high byte.   Keeps: all registers
InstallTimer:
        push ax
        push bx
        push dx
        push es
        mov  ax, 3508h
        int  21h
        mov  [old_int08], bx
        mov  [old_int08+2], es
        cli
        mov  ax, 2508h
        mov  dx, TimerISR
        int  21h
        mov  al, 36h
        out  43h, al
        mov  ax, PIT_DIVISOR
        out  40h, al
        mov  al, ah
        out  40h, al
        sti
        pop  es
        pop  dx
        pop  bx
        pop  ax
        ret

; RemoveTimer - back to 18.2 Hz (divisor 0 = 65536) and the old INT 08h.
RemoveTimer:
        push ax
        push dx
        push ds
        cli
        mov  al, 36h
        out  43h, al
        xor  al, al
        out  40h, al
        out  40h, al
        mov  dx, [old_int08]
        mov  ax, [old_int08+2]
        or   ax, ax
        jz   .done
        mov  ds, ax
        mov  ax, 2508h
        int  21h
.done:  sti
        pop  ds
        pop  dx
        pop  ax
        ret

; TimerISR - 30 times a second: tick_count + 1.  We also add our divisor to
; pit_accum; when it overflows, a normal 18.2 Hz BIOS tick has passed and
; we jump to the old handler (it keeps the DOS clock right and sends the
; EOI).  Otherwise we send the EOI ourselves.   Keeps: all registers
TimerISR:
        push ax
        push ds
        push cs
        pop  ds
        inc  word [tick_count]
        add  word [pit_accum], PIT_DIVISOR
        jc   .chain
        mov  al, 20h
        out  20h, al
        pop  ds
        pop  ax
        iret
.chain: pop  ds
        pop  ax
        jmp  far [cs:old_int08]

; WaitTick - frame step 1: sleep (HLT) until the next timer tick.
WaitTick:
        push ax
.wait:  mov  ax, [tick_count]
        cmp  ax, [last_tick]
        jne  .ticked
        sti
        hlt
        jmp  .wait
.ticked:
        mov  [last_tick], ax
        pop  ax
        ret

; StartClock - 300 seconds at the start of every life.
StartClock:
        mov  word [time_left], START_TIME
        mov  word [clock_ticks], 0
        ; fall through: start counting from now

; ResumeClock - forget the ticks that passed while the clock was frozen.
ResumeClock:
        push ax
        mov  ax, [tick_count]
        mov  [clock_last_tick], ax
        pop  ax
        ret

; UpdateClock - called only while PLAYING, so the clock stops when paused,
; dying or after the flag.  Adds the ticks since the last call and takes
; one second off the time for every 30 ticks.   Keeps: all registers
UpdateClock:
        push ax
        mov  ax, [tick_count]
        sub  ax, [clock_last_tick]
        add  [clock_ticks], ax
        mov  ax, [tick_count]
        mov  [clock_last_tick], ax
.second:
        cmp  word [clock_ticks], TICKS_PER_SEC
        jb   .done
        sub  word [clock_ticks], TICKS_PER_SEC
        cmp  word [time_left], 0
        je   .done
        dec  word [time_left]
        jmp  .second
.done:  pop  ax
        ret

; ############################################################################
;  MODULE 6 OF 8: PLAYER MOVEMENT AND COLLISION
;  Covers manual modules 9 (Player Movement and Physics) and 10 (Collision Detection).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 9 - PLAYER MOVEMENT AND PHYSICS (8.8 fixed point)
; ============================================================================

; ReadPlayerInput - frame step 2: copy the keys Mario needs.
ReadPlayerInput:
        push ax
        mov  al, [key_state+SC_LEFT]
        mov  [in_left], al
        mov  al, [key_state+SC_RIGHT]
        mov  [in_right], al
        mov  al, [key_state+SC_LSHIFT]
        mov  [in_run], al
        mov  al, [key_state+SC_SPACE]
        mov  [in_jump_held], al
        push SC_SPACE
        call KeyHit
        mov  [in_jump_pressed], al
        pop  ax
        ret

; ApplyVelocity(addr_whole, addr_frac, speed) - position += speed.
; The fraction byte gets the low byte of the speed (this may carry); the
; whole word gets the high byte of the speed (sign extended with CBW) plus
; that carry (ADC).   Keeps: all registers
ApplyVelocity:
        push bp
        mov  bp, sp
        push ax
        push bx
        push si
        mov  bx, [bp+4]             ; -> whole pixels
        mov  si, [bp+6]             ; -> fraction
        mov  ax, [bp+8]             ; speed
        add  [si], al
        mov  al, ah
        cbw                         ; CBW does not touch the carry flag
        adc  [bx], ax
        pop  si
        pop  bx
        pop  ax
        pop  bp
        ret  6

; ResetMario - Small Mario standing at the start of the level.
ResetMario:
        mov  word [mario_world_x], MARIO_START_X
        mov  byte [mario_world_x_fr], 0
        mov  word [mario_world_y], MARIO_START_Y
        mov  byte [mario_world_y_fr], 0
        mov  word [mario_vx], 0
        mov  word [mario_vy], 0
        mov  word [mario_height], SMALL_H
        mov  byte [form], FORM_SMALL
        mov  byte [hp], 1
        mov  byte [on_ground], 1
        mov  byte [jumping], 0
        mov  word [invuln_timer], 0
        mov  byte [stomp_chain], 0
        mov  byte [facing], FACE_RIGHT
        mov  byte [pose], POSE_STAND
        mov  byte [mario_hidden], 0
        mov  byte [in_jump_pressed], 0
        ret

; SetForm(form) - Small (16 px) <-> Super (32 px), keeping his feet where
; they are: new top = feet - new height.   Keeps: all registers
SetForm:
        push bp
        mov  bp, sp
        push ax
        push bx
        mov  bx, [mario_world_y]
        add  bx, [mario_height]     ; BX = feet
        mov  ax, [bp+4]
        mov  [form], al
        mov  ax, SMALL_H
        cmp  byte [form], FORM_SUPER
        jne  .h
        mov  ax, SUPER_H
.h:     mov  [mario_height], ax
        sub  bx, ax
        mov  [mario_world_y], bx
        pop  bx
        pop  ax
        pop  bp
        ret  2

; UpdateMario - frame step 3:
;   a) remember last frame's feet (for the stomp test)
;   b) walk / run / brake / friction / speed limit
;   c) start a jump (only on the ground), shorter jump if Space is let go
;   d) gravity, never faster than MAX_FALL
;   e) move left/right, then up/down, with tile collision
;   f) pick the picture: stand, walk (two frames, legs move) or jump
; Keeps: all registers (BX = speed limit, CX = minus speed limit)
UpdateMario:
        push ax
        push bx
        push cx
        push dx
        mov  ax, [mario_world_y]    ; a)
        add  ax, [mario_height]
        mov  [prev_feet], ax
        mov  bx, MAX_WALK           ; b) walk limit, or run limit with Shift
        cmp  byte [in_run], 0
        je   .limit
        mov  bx, MAX_RUN
.limit: mov  cx, bx
        neg  cx
        mov  ax, [mario_vx]
        mov  dl, [in_right]
        cmp  dl, [in_left]
        je   .friction              ; both keys or none: slow down
        or   dl, dl
        jz   .go_left
        mov  byte [facing], FACE_RIGHT
        cmp  ax, bx
        jg   .slow_down             ; Shift let go while running fast
        add  ax, WALK_ACCEL         ; (also brakes when moving left)
        cmp  ax, bx
        jle  .store
        mov  ax, bx
        jmp  .store
.go_left:
        mov  byte [facing], FACE_LEFT
        cmp  ax, cx
        jl   .slow_down
        sub  ax, WALK_ACCEL
        cmp  ax, cx
        jge  .store
        mov  ax, cx
        jmp  .store
.slow_down:                         ; above the limit: friction brings the
        cmp  ax, 0                  ; speed back towards the limit
        jl   .sd_neg
        sub  ax, FRICTION
        cmp  ax, bx
        jge  .store
        mov  ax, bx
        jmp  .store
.sd_neg:
        add  ax, FRICTION
        cmp  ax, cx
        jle  .store
        mov  ax, cx
        jmp  .store
.friction:                          ; no key: friction towards 0 (he slides)
        cmp  ax, 0
        je   .store
        jl   .f_neg
        sub  ax, FRICTION
        jge  .store
        xor  ax, ax
        jmp  .store
.f_neg: add  ax, FRICTION
        jle  .store
        xor  ax, ax
.store: mov  [mario_vx], ax
        cmp  byte [in_jump_pressed], 0  ; c) jump only from the ground
        je   .no_jump
        cmp  byte [on_ground], 1
        jne  .no_jump
        mov  word [mario_vy], JUMP_SPEED
        mov  byte [on_ground], 0
        mov  byte [jumping], 1
.no_jump:
        mov  ax, [mario_vy]
        cmp  ax, 0
        jl   .rising
        mov  byte [jumping], 0      ; falling: the jump is over
        jmp  .gravity
.rising:                            ; Space let go while still going up fast:
        cmp  byte [jumping], 0      ; cut the jump short (stomp bounces are
        je   .gravity               ; never cut)
        cmp  byte [in_jump_held], 0
        jne  .gravity
        cmp  ax, JUMP_CUT
        jge  .gravity
        mov  word [mario_vy], JUMP_CUT
.gravity:                           ; d)
        mov  ax, [mario_vy]
        add  ax, GRAVITY
        cmp  ax, MAX_FALL
        jle  .vy_ok
        mov  ax, MAX_FALL
.vy_ok: mov  [mario_vy], ax
        call MoveMarioHorizontal    ; e)
        call MoveMarioVertical
        mov  byte [pose], POSE_JUMP ; f)
        cmp  byte [on_ground], 1
        jne  .done
        mov  byte [pose], POSE_STAND
        cmp  word [mario_vx], 0
        je   .done
        inc  byte [walk_anim]       ; walking: swap the two leg pictures
        mov  byte [pose], POSE_RUN  ; every 4 frames
        test byte [walk_anim], 4
        jz   .done
        mov  byte [pose], POSE_RUN2
.done:  pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

mario_sprites:                      ; [form*4 + pose]
        dw spr_small_stand, spr_small_run, spr_small_run2, spr_small_jump
        dw spr_super_stand, spr_super_run, spr_super_run2, spr_super_jump

; DrawMario - picture for his form and pose, mirrored when he faces left,
; tall when Super, blinking while invulnerable.   Keeps: all registers
DrawMario:
        push ax
        push bx
        push cx
        cmp  byte [mario_hidden], 0
        jne  .done
        mov  bl, [form]
        xor  bh, bh
        shl  bx, 2                  ; form*4
        mov  al, [pose]
        xor  ah, ah
        add  bx, ax
        shl  bx, 1                  ; word table
        mov  bx, [mario_sprites+bx]
        xor  cx, cx
        cmp  byte [facing], FACE_LEFT
        jne  .f1
        or   cx, SPR_MIRROR
.f1:    cmp  byte [form], FORM_SUPER
        jne  .f2
        or   cx, SPR_TALL
.f2:    cmp  word [invuln_timer], 0
        je   .f3
        or   cx, SPR_BLINK
.f3:    push cx
        push bx
        push word [mario_world_y]
        push word [mario_world_x]
        call WorldToScreen
        push ax
        call DrawSprite
.done:  pop  cx
        pop  bx
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 10 - COLLISION DETECTION
;  Mario moves left/right first, then up/down, never more than 4 px a frame,
;  and is pushed out of any solid tile he moved into.
;  His hitbox: x+2 .. x+13 and y .. y+height-1.
; ============================================================================

; SolidSide(px) - any solid tile at x = px along Mario's body?  We test the
; top, top+15 and the bottom: every tile touching his body has one of them.
; Out: AX = 1 / 0.   Keeps: everything except AX
SolidSide:
        push bp
        mov  bp, sp
        push bx
        mov  bx, [mario_world_y]
        push bx
        push word [bp+4]
        call SolidAt
        or   ax, ax
        jnz  .done
        add  bx, 15
        push bx
        push word [bp+4]
        call SolidAt
        or   ax, ax
        jnz  .done
        mov  bx, [mario_world_y]
        add  bx, [mario_height]
        dec  bx
        push bx
        push word [bp+4]
        call SolidAt
.done:  pop  bx
        pop  bp
        ret  2

; MoveMarioHorizontal - x += vx, keep him inside 0..944, and if the tile in
; front of him is solid, put him against it and stop him.
; Keeps: all registers
MoveMarioHorizontal:
        push ax
        push bx
        push word [mario_vx]
        push mario_world_x_fr
        push mario_world_x
        call ApplyVelocity
        cmp  word [mario_world_x], 0
        jge  .not_left
        mov  word [mario_world_x], 0
        jmp  .stop
.not_left:
        cmp  word [mario_world_x], MARIO_MAX_X
        jle  .walls
        mov  word [mario_world_x], MARIO_MAX_X
.stop:  mov  byte [mario_world_x_fr], 0
        mov  word [mario_vx], 0
        jmp  .done
.walls: mov  ax, [mario_vx]
        cmp  ax, 0
        je   .done
        jl   .left
        mov  bx, [mario_world_x]    ; moving right: test the right edge
        add  bx, HB_RIGHT
        push bx
        call SolidSide
        or   ax, ax
        jz   .done
        and  bx, 0FFF0h             ; left side of the wall tile
        sub  bx, HB_RIGHT+1
        mov  [mario_world_x], bx
        jmp  .stop
.left:  mov  bx, [mario_world_x]    ; moving left: test the left edge
        add  bx, HB_LEFT
        push bx
        call SolidSide
        or   ax, ax
        jz   .done
        and  bx, 0FFF0h
        add  bx, TILE_SIZE-HB_LEFT
        mov  [mario_world_x], bx
        jmp  .stop
.done:  pop  bx
        pop  ax
        ret

; MoveMarioVertical - y += vy, then
;   going up:   head in a solid tile -> put him just under it, vy = 0, and
;               remember the tile (the one above the middle of his head if
;               that one is solid) for the block step.
;   going down: tile under his feet solid -> stand on it, vy = 0,
;               on_ground = 1, stomp_chain = 0.  We test the pixel just
;               under the feet, so standing still also counts.
; Keeps: all registers (BX = y tested, CX/DX = left/right of hitbox)
MoveMarioVertical:
        push ax
        push bx
        push cx
        push dx
        push word [mario_vy]
        push mario_world_y_fr
        push mario_world_y
        call ApplyVelocity
        mov  cx, [mario_world_x]
        add  cx, HB_LEFT
        mov  dx, [mario_world_x]
        add  dx, HB_RIGHT
        cmp  word [mario_vy], 0
        jge  .falling
        mov  byte [on_ground], 0    ; ---- going up ----
        mov  bx, [mario_world_y]
        push bx
        push cx
        call SolidAt
        or   ax, ax
        jz   .try_right
        mov  ax, cx                 ; AX = x of the corner that hit
        jmp  .head_hit
.try_right:
        push bx
        push dx
        call SolidAt
        or   ax, ax
        jz   .done
        mov  ax, dx
.head_hit:
        push ax
        mov  ax, [mario_world_x]
        add  ax, HB_CENTRE
        push bx
        push ax
        call SolidAt                ; is the tile above the middle solid?
        or   ax, ax
        pop  ax
        jz   .use_corner
        mov  ax, [mario_world_x]
        add  ax, HB_CENTRE
.use_corner:
        shr  ax, 4
        mov  [block_hit_col], ax
        mov  ax, bx
        shr  ax, 4
        mov  [block_hit_row], ax
        inc  ax
        shl  ax, 4                  ; first row under the block
        mov  [mario_world_y], ax
        mov  byte [mario_world_y_fr], 0
        mov  word [mario_vy], 0
        jmp  .done
.falling:                           ; ---- going down ----
        mov  bx, [mario_world_y]
        add  bx, [mario_height]     ; pixel row under his feet
        push bx
        push cx
        call SolidAt
        or   ax, ax
        jnz  .land
        push bx
        push dx
        call SolidAt
        or   ax, ax
        jnz  .land
        mov  byte [on_ground], 0
        jmp  .done
.land:  and  bx, 0FFF0h
        sub  bx, [mario_height]
        mov  [mario_world_y], bx
        mov  byte [mario_world_y_fr], 0
        mov  word [mario_vy], 0
        mov  byte [on_ground], 1
        mov  byte [stomp_chain], 0
.done:  pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

; RectOverlap(l1, t1, r1, b1, l2, t2, r2, b2) - do two boxes overlap?
; Out: AX = 1 if l1 <= r2 and l2 <= r1 and t1 <= b2 and t2 <= b1.
RectOverlap:
        push bp
        mov  bp, sp
        mov  ax, [bp+4]
        cmp  ax, [bp+16]
        jg   .no
        mov  ax, [bp+12]
        cmp  ax, [bp+8]
        jg   .no
        mov  ax, [bp+6]
        cmp  ax, [bp+18]
        jg   .no
        mov  ax, [bp+14]
        cmp  ax, [bp+10]
        jg   .no
        mov  ax, 1
        jmp  .done
.no:    xor  ax, ax
.done:  pop  bp
        ret  16

; MarioOverlaps(record) - does Mario's hitbox touch this 16x16 enemy/item?
; Out: AX = 1 / 0.   Keeps: everything except AX
MarioOverlaps:
        push bp
        mov  bp, sp
        push bx
        push si
        mov  si, [bp+4]
        mov  bx, [si+EN_Y]          ; box 2 = the entity
        add  bx, 15
        push bx
        mov  bx, [si+EN_X]
        add  bx, 15
        push bx
        push word [si+EN_Y]
        push word [si+EN_X]
        mov  bx, [mario_world_y]    ; box 1 = Mario's hitbox
        add  bx, [mario_height]
        dec  bx
        push bx
        mov  bx, [mario_world_x]
        add  bx, HB_RIGHT
        push bx
        push word [mario_world_y]
        mov  bx, [mario_world_x]
        add  bx, HB_LEFT
        push bx
        call RectOverlap
        pop  si
        pop  bx
        pop  bp
        ret  2

; IsStomp(enemy_y, falling) - stomp = Mario is moving down AND last frame his
; feet were above the middle of the enemy.  Out: AX = 1 stomp, 0 side hit.
IsStomp:
        push bp
        mov  bp, sp
        cmp  word [bp+6], 0
        je   .no
        mov  ax, [bp+4]
        add  ax, 8
        cmp  [prev_feet], ax
        jg   .no
        mov  ax, 1
        jmp  .done
.no:    xor  ax, ax
.done:  pop  bp
        ret  4

; CheckPit - Out: AX = 1 when the top of Mario is below the map (y >= 192).
CheckPit:
        xor  ax, ax
        cmp  word [mario_world_y], PLAY_H
        jl   .done
        mov  ax, 1
.done:  ret

; CheckFlagPole - Out: AX = 1 when Mario's hitbox is in the pole's column.
CheckFlagPole:
        push bx
        xor  ax, ax
        mov  bx, [mario_world_x]
        add  bx, HB_RIGHT
        cmp  bx, FLAG_POLE_X
        jl   .done
        mov  bx, [mario_world_x]
        add  bx, HB_LEFT
        cmp  bx, FLAG_POLE_X+TILE_SIZE-1
        jg   .done
        mov  ax, 1
.done:  pop  bx
        ret

; ############################################################################
;  MODULE 7 OF 8: ENEMIES, BLOCKS AND ITEMS
;  Covers manual modules 11 (Enemies and Shells) and 12 (Blocks, Coins and Power-ups).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 11 - ENEMIES AND SHELLS
;  Every enemy is a 16-byte record in enemy_table (type, state, x, y, speed,
;  direction, timer ...).  We go through the table with [si+EN_X] etc.
; ============================================================================

; Start positions: 4 Goombas and 2 Koopas, copied into enemy_table by
; ResetEnemies.  Each record is:  db type, state
;                                 dw x, 0 (the two fractions), y, speed
;                                 db direction, timer, 0, 0 (falling speed),
;                                    on ground, spare
enemy_start:
        ; Goomba, column 13 (before pipe 1)
        db EN_GOOMBA, ES_WAITING
        dw 208, 0, 144, GOOMBA_SPEED
        db DIR_LEFT, 0, 0, 0, 1, 0
        ; Goomba, column 31 - two side by side
        db EN_GOOMBA, ES_WAITING
        dw 496, 0, 144, GOOMBA_SPEED
        db DIR_LEFT, 0, 0, 0, 1, 0
        ; Goomba, column 32   for the stomp chain
        db EN_GOOMBA, ES_WAITING
        dw 512, 0, 144, GOOMBA_SPEED
        db DIR_LEFT, 0, 0, 0, 1, 0
        ; Goomba, column 43 (for the shell test)
        db EN_GOOMBA, ES_WAITING
        dw 688, 0, 144, GOOMBA_SPEED
        db DIR_LEFT, 0, 0, 0, 1, 0
        ; Koopa on the ground, column 37
        db EN_KOOPA, ES_WAITING
        dw 592, 0, 144, KOOPA_SPEED
        db DIR_LEFT, 0, 0, 0, 1, 0
        ; Koopa on the brick platform, column 39
        db EN_KOOPA, ES_WAITING
        dw 624, 0, 96, KOOPA_SPEED
        db DIR_LEFT, 0, 0, 0, 1, 0
        times 2*ENTITY_SIZE db 0    ; two empty slots
enemy_start_end:

; ResetEnemies - all enemies back to their start (REP MOVSB).
ResetEnemies:
        push cx
        push si
        push di
        push es
        push ds
        pop  es
        mov  si, enemy_start
        mov  di, enemy_table
        mov  cx, enemy_start_end-enemy_start
        cld
        rep  movsb
        pop  es
        pop  di
        pop  si
        pop  cx
        ret

; EntityVelocity(record) - Out: AX = +speed (facing right) or -speed.
EntityVelocity:
        push bp
        mov  bp, sp
        push si
        mov  si, [bp+4]
        mov  ax, [si+EN_SPEED]
        cmp  byte [si+EN_DIR], DIR_LEFT
        jne  .done
        neg  ax
.done:  pop  si
        pop  bp
        ret  2

; EntityMoveX(record, speed) - move sideways; if the front edge is in a
; solid tile, put the entity back against the wall.
; Out: AX = 1 if it hit a wall.   Keeps: everything except AX
EntityMoveX:
        push bp
        mov  bp, sp
        push bx
        push si
        mov  si, [bp+4]
        push word [bp+6]
        lea  ax, [si+EN_XFR]
        push ax
        lea  ax, [si+EN_X]
        push ax
        call ApplyVelocity
        mov  bx, [si+EN_X]          ; BX = front edge
        cmp  word [bp+6], 0
        jle  .probe
        add  bx, 15
.probe: push word [si+EN_Y]
        push bx
        call SolidAt
        or   ax, ax
        jnz  .wall
        mov  ax, [si+EN_Y]
        add  ax, 15
        push ax
        push bx
        call SolidAt
        or   ax, ax
        jz   .done
.wall:  and  bx, 0FFF0h
        cmp  word [bp+6], 0
        jle  .w_left
        sub  bx, TILE_SIZE
        jmp  .set
.w_left:
        add  bx, TILE_SIZE
.set:   mov  [si+EN_X], bx
        mov  byte [si+EN_XFR], 0
        mov  ax, 1
.done:  pop  si
        pop  bx
        pop  bp
        ret  4

; EntityFall(record) - gravity: vy += 0.25 (max 4), y += vy, and stand on a
; solid tile if there is one under it.   Keeps: all registers
EntityFall:
        push bp
        mov  bp, sp
        push ax
        push bx
        push si
        mov  si, [bp+4]
        mov  ax, [si+EN_VY]
        add  ax, GRAVITY
        cmp  ax, MAX_FALL
        jle  .vy_ok
        mov  ax, MAX_FALL
.vy_ok: mov  [si+EN_VY], ax
        push ax
        lea  ax, [si+EN_YFR]
        push ax
        lea  ax, [si+EN_Y]
        push ax
        call ApplyVelocity
        mov  bx, [si+EN_Y]
        add  bx, 16                 ; row under its feet
        mov  ax, [si+EN_X]
        add  ax, 2
        push bx
        push ax
        call SolidAt
        or   ax, ax
        jnz  .land
        mov  ax, [si+EN_X]
        add  ax, 13
        push bx
        push ax
        call SolidAt
        or   ax, ax
        jnz  .land
        mov  byte [si+EN_GROUND], 0
        jmp  .done
.land:  and  bx, 0FFF0h
        sub  bx, 16
        mov  [si+EN_Y], bx
        mov  byte [si+EN_YFR], 0
        mov  word [si+EN_VY], 0
        mov  byte [si+EN_GROUND], 1
.done:  pop  si
        pop  bx
        pop  ax
        pop  bp
        ret  2

; EntitiesOverlap(record1, record2) - Out: AX = 1 if two 16x16 boxes touch.
EntitiesOverlap:
        push bp
        mov  bp, sp
        push bx
        push si
        push di
        mov  si, [bp+4]
        mov  di, [bp+6]
        mov  bx, [di+EN_Y]
        add  bx, 15
        push bx
        mov  bx, [di+EN_X]
        add  bx, 15
        push bx
        push word [di+EN_Y]
        push word [di+EN_X]
        mov  bx, [si+EN_Y]
        add  bx, 15
        push bx
        mov  bx, [si+EN_X]
        add  bx, 15
        push bx
        push word [si+EN_Y]
        push word [si+EN_X]
        call RectOverlap
        pop  di
        pop  si
        pop  bx
        pop  bp
        ret  4

; CountActiveEnemies - Out: AX = enemies in play (not waiting, not gone).
CountActiveEnemies:
        push cx
        push si
        xor  ax, ax
        mov  si, enemy_table
        mov  cx, MAX_ENEMIES
.next:  cmp  byte [si+EN_TYPE], EN_NONE
        je   .skip
        cmp  byte [si+EN_STATE], ES_WAITING
        je   .skip
        cmp  byte [si+EN_STATE], ES_GONE
        je   .skip
        inc  ax
.skip:  add  si, ENTITY_SIZE
        loop .next
        pop  si
        pop  cx
        ret

; EnemyBumpOthers(record) - a walking enemy that touches another enemy
; (waiting, walking or a still shell) turns to walk away from it.
; Keeps: all registers
EnemyBumpOthers:
        push bp
        mov  bp, sp
        push ax
        push cx
        push si
        push di
        mov  si, [bp+4]
        mov  di, enemy_table
        mov  cx, MAX_ENEMIES
.next:  cmp  di, si
        je   .skip
        cmp  byte [di+EN_TYPE], EN_NONE
        je   .skip
        cmp  byte [di+EN_STATE], ES_WALKING
        jbe  .test                  ; waiting (0) or walking (1)
        cmp  byte [di+EN_STATE], ES_SHELL
        jne  .skip
.test:  push di
        push si
        call EntitiesOverlap
        or   ax, ax
        jz   .skip
        mov  byte [si+EN_DIR], DIR_RIGHT
        mov  ax, [di+EN_X]
        cmp  ax, [si+EN_X]
        jle  .skip
        mov  byte [si+EN_DIR], DIR_LEFT  ; the other one is on the right
.skip:  add  di, ENTITY_SIZE
        loop .next
        pop  di
        pop  si
        pop  cx
        pop  ax
        pop  bp
        ret  2

; EnemyWalk(record) - one step of a Goomba or Koopa: turn at walls, a Koopa
; also turns at the edge of a platform (a Goomba walks off and falls),
; turn at other enemies, then gravity.
; Keeps: all registers (BX:DL = old x, to undo a step at an edge)
EnemyWalk:
        push bp
        mov  bp, sp
        push ax
        push bx
        push cx
        push dx
        push si
        mov  si, [bp+4]
        mov  bx, [si+EN_X]
        mov  dl, [si+EN_XFR]
        push si
        call EntityVelocity
        mov  cx, ax                 ; CX = speed with direction
        push cx
        push si
        call EntityMoveX
        or   ax, ax
        jnz  .turn
        cmp  byte [si+EN_TYPE], EN_KOOPA
        jne  .bump
        cmp  byte [si+EN_GROUND], 1
        jne  .bump
        mov  ax, [si+EN_X]          ; is there floor under the front foot?
        cmp  cx, 0
        jle  .foot
        add  ax, 15
.foot:  push bx
        mov  bx, [si+EN_Y]
        add  bx, 16
        push bx
        push ax
        call SolidAt
        pop  bx
        or   ax, ax
        jnz  .bump
        mov  [si+EN_X], bx          ; no floor: step back ...
        mov  [si+EN_XFR], dl
.turn:  xor  byte [si+EN_DIR], 1    ; ... and turn round
.bump:  push si
        call EnemyBumpOthers
        push si
        call EntityFall
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        pop  bp
        ret  2

; ShellHitsEnemies(shell) - a sliding shell removes every enemy it touches,
; +500 points each.
ShellHitsEnemies:
        push bp
        mov  bp, sp
        push ax
        push cx
        push si
        push di
        mov  si, [bp+4]
        mov  di, enemy_table
        mov  cx, MAX_ENEMIES
.next:  cmp  di, si
        je   .skip
        cmp  byte [di+EN_TYPE], EN_NONE
        je   .skip
        cmp  byte [di+EN_STATE], ES_FLAT
        je   .skip
        cmp  byte [di+EN_STATE], ES_GONE
        je   .skip
        push di
        push si
        call EntitiesOverlap
        or   ax, ax
        jz   .skip
        mov  byte [di+EN_STATE], ES_GONE
        push 500
        call AddScore
.skip:  add  di, ENTITY_SIZE
        loop .next
        pop  di
        pop  si
        pop  cx
        pop  ax
        pop  bp
        ret  2

; UpdateEnemies - frame step 4.  For each record (SI = enemy_table + i*16):
;   waiting: start walking when within one tile of the screen (max 8 active)
;   walking: EnemyWalk
;   flat:    removed after about 1 s
;   shell:   still shell, only falls
;   sliding: 3 px a frame, bounces off walls, kills enemies, falls
; Anything that falls below the map or is 32 px left of the screen is gone.
; Keeps: all registers
UpdateEnemies:
        push ax
        push bx
        push si
        xor  bx, bx                 ; BX = record number
.next:  mov  si, bx
        shl  si, 4
        add  si, enemy_table
        mov  al, [si+EN_STATE]
        cmp  byte [si+EN_TYPE], EN_NONE
        je   .skip_far
        cmp  al, ES_WAITING
        je   .waiting
        cmp  al, ES_WALKING
        je   .walking
        cmp  al, ES_FLAT
        je   .flat
        cmp  al, ES_SHELL
        je   .shell
        cmp  al, ES_SLIDING
        je   .sliding
.skip_far:
        jmp  .skip
.waiting:
        mov  ax, [camera_x]
        add  ax, ACTIVATE_MARGIN
        cmp  [si+EN_X], ax
        jge  .skip_far
        call CountActiveEnemies
        cmp  ax, MAX_ACTIVE
        jae  .skip_far
        mov  byte [si+EN_STATE], ES_WALKING
        jmp  .skip
.walking:
        push si
        call EnemyWalk
        jmp  .remove_test
.flat:  dec  byte [si+EN_TIMER]
        jnz  .skip_far
        mov  byte [si+EN_STATE], ES_GONE
        jmp  .skip
.shell: cmp  byte [si+EN_TIMER], 0  ; timer = grace frames after a kick/stop
        je   .shell_fall
        dec  byte [si+EN_TIMER]
.shell_fall:
        push si
        call EntityFall
        jmp  .remove_test
.sliding:
        cmp  byte [si+EN_TIMER], 0
        je   .slide
        dec  byte [si+EN_TIMER]
.slide: push si
        call EntityVelocity
        push ax
        push si
        call EntityMoveX
        or   ax, ax
        jz   .slide_hit
        xor  byte [si+EN_DIR], 1    ; bounce off the wall
.slide_hit:
        push si
        call ShellHitsEnemies
        push si
        call EntityFall
.remove_test:
        cmp  word [si+EN_Y], PLAY_H
        jge  .remove
        mov  ax, [camera_x]
        sub  ax, LEFT_BEHIND
        cmp  [si+EN_X], ax
        jge  .skip
.remove:
        mov  byte [si+EN_STATE], ES_GONE
.skip:  inc  bx
        cmp  bx, MAX_ENEMIES
        jae  .end
        jmp  .next
.end:   pop  si
        pop  bx
        pop  ax
        ret

; StompScore - stomp chain points: 100, 200, 400 ... 8000 from the word
; table stomp_points (index = stomps since he last stood on the ground),
; the 11th stomp and later give a life.   Keeps: all registers
StompScore:
        push bx
        mov  bl, [stomp_chain]
        xor  bh, bh
        cmp  bx, 10
        jae  .one_up
        shl  bx, 1
        push word [stomp_points+bx]
        call AddScore
        inc  byte [stomp_chain]
        jmp  .done
.one_up:
        push SCORE_1UP
        call AddScore
.done:  pop  bx
        ret

; MarioBounce - after a stomp: up at 3 px a frame, higher if Space is held.
MarioBounce:
        mov  word [mario_vy], STOMP_BOUNCE
        mov  byte [jumping], 0
        cmp  byte [in_jump_held], 0
        je   .done
        mov  word [mario_vy], STOMP_BOUNCE_HI
        mov  byte [jumping], 1
.done:  mov  byte [on_ground], 0
        ret

; KickShell(shell) - a still shell slides away from Mario at 3 px a frame,
; +400.  For 8 frames it ignores Mario so the kick cannot hurt him.
; Keeps: all registers
KickShell:
        push bp
        mov  bp, sp
        push ax
        push si
        mov  si, [bp+4]
        mov  byte [si+EN_DIR], DIR_LEFT
        mov  ax, [mario_world_x]
        cmp  ax, [si+EN_X]
        jge  .go                    ; Mario on the right: slide left
        mov  byte [si+EN_DIR], DIR_RIGHT
.go:    mov  byte [si+EN_STATE], ES_SLIDING
        mov  word [si+EN_SPEED], SHELL_SPEED
        mov  byte [si+EN_TIMER], KICK_GRACE
        push 400
        call AddScore
        pop  si
        pop  ax
        pop  bp
        ret  2

; HurtMario - Mario touched an enemy (Section 5.7):
;   blinking -> nothing; Super -> Small, HP 1, 2 s blinking; Small -> dies.
HurtMario:
        cmp  word [invuln_timer], 0
        jne  .done
        cmp  byte [form], FORM_SUPER
        jne  .dies
        push FORM_SMALL
        call SetForm
        mov  byte [hp], 1
        mov  word [invuln_timer], INVULN_TICKS
        jmp  .done
.dies:  mov  byte [hp], 0
        mov  byte [death_cause], DEATH_ENEMY
.done:  ret

; ResolveMarioEnemies - frame step 5.  For each enemy touching Mario:
;   walking enemy: stomp -> Goomba flat / Koopa becomes a shell, chain
;                  points, bounce.  Side hit -> HurtMario.
;   still shell:   kicked (+400), never hurts.
;   sliding shell: stomp -> it stops (chain points, bounce). Side hit hurts.
; "Moving down" is decided once at the start (BX), so two enemies stomped in
; the same frame both count as stomps.   Keeps: all registers
ResolveMarioEnemies:
        push ax
        push bx
        push cx
        push si
        xor  bx, bx
        cmp  word [mario_vy], 0
        jle  .known
        mov  bx, 1
.known: mov  si, enemy_table
        mov  cx, MAX_ENEMIES
.next:  cmp  byte [si+EN_TYPE], EN_NONE
        je   .skip_far
        cmp  byte [si+EN_STATE], ES_WALKING
        je   .check
        cmp  byte [si+EN_STATE], ES_SHELL
        je   .check
        cmp  byte [si+EN_STATE], ES_SLIDING
        je   .check
.skip_far:
        jmp  .skip
.check: push si
        call MarioOverlaps
        or   ax, ax
        jz   .skip_far
        push bx
        push word [si+EN_Y]
        call IsStomp                ; AX = 1 stomp, 0 side hit
        cmp  byte [si+EN_STATE], ES_SHELL
        je   .still_shell
        cmp  byte [si+EN_STATE], ES_SLIDING
        je   .sliding_shell
        or   ax, ax                 ; ---- walking enemy ----
        jz   .hurt
        mov  byte [si+EN_STATE], ES_FLAT
        mov  byte [si+EN_TIMER], FLAT_TICKS
        cmp  byte [si+EN_TYPE], EN_GOOMBA
        je   .stomped
        mov  byte [si+EN_STATE], ES_SHELL
        mov  byte [si+EN_TIMER], KICK_GRACE
.stomped:
        call StompScore
        call MarioBounce
        jmp  .skip
.hurt:  call HurtMario
        jmp  .skip
.still_shell:
        cmp  byte [si+EN_TIMER], 0
        jne  .skip                  ; grace frames
        push si
        call KickShell
        or   ax, ax
        jz   .skip
        call MarioBounce            ; kicked it from above: bounce too
        jmp  .skip
.sliding_shell:
        cmp  byte [si+EN_TIMER], 0
        jne  .skip
        or   ax, ax
        jz   .hurt
        mov  byte [si+EN_STATE], ES_SHELL
        mov  byte [si+EN_TIMER], KICK_GRACE
        call StompScore
        call MarioBounce
.skip:  add  si, ENTITY_SIZE
        dec  cx
        jz   .end
        jmp  .next
.end:   pop  si
        pop  cx
        pop  bx
        pop  ax
        ret

; DrawEnemies - draw every enemy on the screen: Goomba, flat Goomba, Koopa
; (mirrored when it walks right) or shell.   Keeps: all registers
DrawEnemies:
        push ax
        push bx
        push cx
        push dx
        push si
        mov  si, enemy_table
        mov  cx, MAX_ENEMIES
.next:  cmp  byte [si+EN_TYPE], EN_NONE
        je   .skip
        mov  al, [si+EN_STATE]
        cmp  al, ES_GONE
        je   .skip
        xor  dx, dx                 ; flags
        mov  bx, spr_goomba
        cmp  byte [si+EN_TYPE], EN_GOOMBA
        jne  .koopa
        cmp  al, ES_FLAT
        jne  .draw
        mov  bx, spr_goomba_flat
        jmp  .draw
.koopa: mov  bx, spr_shell
        cmp  al, ES_SHELL
        jae  .draw                  ; shell or sliding shell
        mov  bx, spr_koopa
        cmp  byte [si+EN_DIR], DIR_RIGHT
        jne  .draw
        mov  dx, SPR_MIRROR
.draw:  push word [si+EN_X]
        call WorldToScreen
        push ax
        call IsOnScreen
        or   ax, ax
        jz   .skip
        push dx
        push bx
        push word [si+EN_Y]
        push word [si+EN_X]
        call WorldToScreen
        push ax
        call DrawSprite
.skip:  add  si, ENTITY_SIZE
        loop .next
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 12 - BLOCKS, COINS AND POWER-UPS
;  Only work_map is changed here; orig_map stays as it was.
; ============================================================================

; ResetItems - remove all mushrooms and coin pops (REP STOSB with zeros).
ResetItems:
        push ax
        push cx
        push di
        push es
        push ds
        pop  es
        mov  di, item_table
        mov  cx, MAX_ITEMS*ENTITY_SIZE
        xor  al, al
        cld
        rep  stosb
        pop  es
        pop  di
        pop  cx
        pop  ax
        ret

; AddCoin - coins + 1; at 100 coins back to 0 and one extra life.
AddCoin:
        inc  word [coins]
        cmp  word [coins], 100
        jb   .done
        mov  word [coins], 0
        push SCORE_1UP
        call AddScore
.done:  ret

; SpawnItem(type, x, y) - put a mushroom or a coin pop in a free item slot.
; Keeps: all registers
SpawnItem:
        push bp
        mov  bp, sp
        push ax
        push cx
        push si
        mov  si, item_table
        mov  cx, MAX_ITEMS
.find:  cmp  byte [si+EN_TYPE], IT_NONE
        je   .found
        add  si, ENTITY_SIZE
        loop .find
        jmp  .done                  ; no free slot
.found: mov  al, [bp+4]
        mov  [si+EN_TYPE], al
        mov  ax, [bp+6]
        mov  [si+EN_X], ax
        mov  ax, [bp+8]
        mov  [si+EN_Y], ax
        mov  word [si+EN_XFR], 0    ; both fraction bytes
        mov  word [si+EN_SPEED], MUSHROOM_SPEED
        mov  byte [si+EN_DIR], DIR_RIGHT
        mov  byte [si+EN_TIMER], COINPOP_TICKS
        mov  word [si+EN_VY], 0
        mov  byte [si+EN_GROUND], 0
        cmp  byte [bp+4], IT_COINPOP
        jne  .done
        mov  word [si+EN_VY], COINPOP_SPEED
.done:  pop  si
        pop  cx
        pop  ax
        pop  bp
        ret  6

; ProcessBlockHit - frame step 5.  If Mario's head hit a tile this frame:
;   brick:          Small -> nothing, Super -> broken (sky), +50
;   "?" with coin:  becomes empty, coin pops out, +200, coins + 1
;   "?" mushroom:   becomes empty, a mushroom appears on top
; Keeps: all registers (BX = column, CX = row, DX = x of the block)
ProcessBlockHit:
        push ax
        push bx
        push cx
        push dx
        mov  bx, [block_hit_col]
        cmp  bx, 0FFFFh
        je   .done
        mov  word [block_hit_col], 0FFFFh
        mov  cx, [block_hit_row]
        mov  dx, bx
        shl  dx, 4
        mov  ax, cx
        shl  ax, 4
        push ax
        push dx
        call GetTile
        cmp  ax, T_BRICK
        je   .brick
        cmp  ax, T_QCOIN
        je   .qblock
        cmp  ax, T_QMUSH
        je   .qblock
        jmp  .done
.brick: cmp  byte [form], FORM_SUPER
        jne  .done
        push T_SKY
        push cx
        push bx
        call SetTile
        push 50
        call AddScore
        jmp  .done
.qblock:
        push T_EMPTY                ; AX keeps the block type
        push cx
        push bx
        call SetTile                ; each "?" block works only once
        mov  bx, cx
        shl  bx, 4
        sub  bx, TILE_SIZE          ; BX = y just above the block
        push bx                     ; inputs for SpawnItem: y, x, type
        push dx
        cmp  ax, T_QCOIN
        jne  .mushroom
        push IT_COINPOP
        call SpawnItem
        push 200
        call AddScore
        call AddCoin
        jmp  .done
.mushroom:
        push IT_MUSHROOM
        call SpawnItem
.done:  pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

; CoinAt(px, py) - if there is a coin tile here: take it (+200, coins + 1).
CoinAt:
        push bp
        mov  bp, sp
        push ax
        push bx
        push word [bp+6]
        push word [bp+4]
        call GetTile
        cmp  ax, T_COIN
        jne  .done
        push T_SKY
        mov  bx, [bp+6]
        shr  bx, 4
        push bx
        mov  bx, [bp+4]
        shr  bx, 4
        push bx
        call SetTile
        push 200
        call AddScore
        call AddCoin
.done:  pop  bx
        pop  ax
        pop  bp
        ret  4

; CollectMapCoins - coins are not solid; Mario takes every coin his hitbox
; touches.  We test both sides of the hitbox at the top, top+15 and bottom.
; Keeps: all registers
CollectMapCoins:
        push ax
        push bx
        push cx
        push dx
        mov  cx, [mario_world_x]
        add  cx, HB_LEFT
        mov  dx, [mario_world_x]
        add  dx, HB_RIGHT
        mov  bx, [mario_world_y]    ; BX = height being tested
        mov  ax, 3                  ; AX = 3 heights: top, top+15, bottom
.height:
        push bx
        push cx
        call CoinAt
        push bx
        push dx
        call CoinAt
        add  bx, 15                 ; next: top+15, then the bottom
        cmp  ax, 2
        jne  .next
        mov  bx, [mario_world_y]
        add  bx, [mario_height]
        dec  bx
.next:  dec  ax
        jnz  .height
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret

; UpdateItems - frame step 4 for items.
;   mushroom: 1 px a frame, turns at walls, falls; gone in a pit or when it
;             leaves the screen on the left
;   coin pop: goes up for 10 frames, then gone
; Keeps: all registers
UpdateItems:
        push ax
        push cx
        push si
        mov  si, item_table
        mov  cx, MAX_ITEMS
.next:  cmp  byte [si+EN_TYPE], IT_MUSHROOM
        je   .mushroom
        cmp  byte [si+EN_TYPE], IT_COINPOP
        jne  .skip
        push word [si+EN_VY]        ; coin pop
        lea  ax, [si+EN_YFR]
        push ax
        lea  ax, [si+EN_Y]
        push ax
        call ApplyVelocity
        dec  byte [si+EN_TIMER]
        jnz  .skip
        jmp  .remove
.mushroom:
        push si
        call EntityVelocity
        push ax
        push si
        call EntityMoveX
        or   ax, ax
        jz   .fall
        xor  byte [si+EN_DIR], 1
.fall:  push si
        call EntityFall
        cmp  word [si+EN_Y], PLAY_H
        jge  .remove
        mov  ax, [si+EN_X]
        add  ax, TILE_SIZE
        cmp  ax, [camera_x]
        jg   .skip
.remove:
        mov  byte [si+EN_TYPE], IT_NONE
.skip:  add  si, ENTITY_SIZE
        loop .next
        pop  si
        pop  cx
        pop  ax
        ret

; ResolveMarioItems - Mario touches a mushroom: +1000, Small becomes Super
; (HP 2, feet stay); already Super = points only.   Keeps: all registers
ResolveMarioItems:
        push ax
        push cx
        push si
        mov  si, item_table
        mov  cx, MAX_ITEMS
.next:  cmp  byte [si+EN_TYPE], IT_MUSHROOM
        jne  .skip
        push si
        call MarioOverlaps
        or   ax, ax
        jz   .skip
        mov  byte [si+EN_TYPE], IT_NONE
        push 1000
        call AddScore
        cmp  byte [form], FORM_SUPER
        je   .skip
        push FORM_SUPER
        call SetForm
        mov  byte [hp], 2
.skip:  add  si, ENTITY_SIZE
        loop .next
        pop  si
        pop  cx
        pop  ax
        ret

; DrawItems - draw mushrooms and coin pops that are on the screen.
DrawItems:
        push ax
        push bx
        push cx
        push si
        mov  si, item_table
        mov  cx, MAX_ITEMS
.next:  mov  bx, spr_mushroom
        cmp  byte [si+EN_TYPE], IT_MUSHROOM
        je   .draw
        mov  bx, spr_coin
        cmp  byte [si+EN_TYPE], IT_COINPOP
        jne  .skip
.draw:  push word [si+EN_X]
        call WorldToScreen
        push ax
        call IsOnScreen
        or   ax, ax
        jz   .skip
        push 0
        push bx
        push word [si+EN_Y]
        push word [si+EN_X]
        call WorldToScreen
        push ax
        call DrawSprite
.skip:  add  si, ENTITY_SIZE
        loop .next
        pop  si
        pop  cx
        pop  bx
        pop  ax
        ret

; ############################################################################
;  MODULE 8 OF 8: HUD, GAME STATES, WIN AND LOSE
;  Covers manual modules 13 (Score, Health, Lives and HUD), 14 (Game States, Screens and Menus)
;  and 15 (Win, Lose, Restart and Clean Exit).
; ############################################################################

; ============================================================================
;  MANUAL MODULE 13 - SCORE, HEALTH, LIVES AND HUD
; ============================================================================

; Our 8x8 font, ASCII 32 (space) to 92.  8 bytes per letter, one byte per
; row, left pixel = bit 7.  '[' is a full heart, '\' an empty heart and
; '*' a small x.
font_data:
        times 8 db 0                                          ; 32 space
        db 10h,10h,10h,10h,10h,00h,10h,00h   ; 33  !
        times 8 db 0                                          ; 34 (not used)
        times 8 db 0                                          ; 35 (not used)
        times 8 db 0                                          ; 36 (not used)
        times 8 db 0                                          ; 37 (not used)
        times 8 db 0                                          ; 38 (not used)
        db 10h,10h,00h,00h,00h,00h,00h,00h   ; 39  '
        db 08h,10h,20h,20h,20h,10h,08h,00h   ; 40  (
        db 20h,10h,08h,08h,08h,10h,20h,00h   ; 41  )
        db 00h,00h,44h,28h,10h,28h,44h,00h   ; 42  small x
        db 00h,10h,10h,7Ch,10h,10h,00h,00h   ; 43  +
        db 00h,00h,00h,00h,30h,10h,20h,00h   ; 44  ,
        db 00h,00h,00h,7Ch,00h,00h,00h,00h   ; 45  -
        db 00h,00h,00h,00h,00h,30h,30h,00h   ; 46  .
        db 04h,04h,08h,10h,20h,40h,40h,00h   ; 47  /
        db 38h,44h,4Ch,54h,64h,44h,38h,00h   ; 48  0
        db 10h,30h,10h,10h,10h,10h,38h,00h   ; 49  1
        db 38h,44h,04h,08h,10h,20h,7Ch,00h   ; 50  2
        db 7Ch,08h,10h,08h,04h,44h,38h,00h   ; 51  3
        db 08h,18h,28h,48h,7Ch,08h,08h,00h   ; 52  4
        db 7Ch,40h,78h,04h,04h,44h,38h,00h   ; 53  5
        db 18h,20h,40h,78h,44h,44h,38h,00h   ; 54  6
        db 7Ch,04h,08h,10h,20h,20h,20h,00h   ; 55  7
        db 38h,44h,44h,38h,44h,44h,38h,00h   ; 56  8
        db 38h,44h,44h,3Ch,04h,08h,30h,00h   ; 57  9
        db 00h,30h,30h,00h,30h,30h,00h,00h   ; 58  :
        times 8 db 0                                          ; 59 (not used)
        db 04h,08h,10h,20h,10h,08h,04h,00h   ; 60  <
        db 00h,00h,7Ch,00h,7Ch,00h,00h,00h   ; 61  =
        db 40h,20h,10h,08h,10h,20h,40h,00h   ; 62  >
        db 38h,44h,04h,08h,10h,00h,10h,00h   ; 63  ?
        times 8 db 0                                          ; 64 (not used)
        db 38h,44h,44h,7Ch,44h,44h,44h,00h   ; 65  A
        db 78h,44h,44h,78h,44h,44h,78h,00h   ; 66  B
        db 38h,44h,40h,40h,40h,44h,38h,00h   ; 67  C
        db 78h,44h,44h,44h,44h,44h,78h,00h   ; 68  D
        db 7Ch,40h,40h,78h,40h,40h,7Ch,00h   ; 69  E
        db 7Ch,40h,40h,78h,40h,40h,40h,00h   ; 70  F
        db 38h,44h,40h,5Ch,44h,44h,3Ch,00h   ; 71  G
        db 44h,44h,44h,7Ch,44h,44h,44h,00h   ; 72  H
        db 38h,10h,10h,10h,10h,10h,38h,00h   ; 73  I
        db 1Ch,08h,08h,08h,48h,48h,30h,00h   ; 74  J
        db 44h,48h,50h,60h,50h,48h,44h,00h   ; 75  K
        db 40h,40h,40h,40h,40h,40h,7Ch,00h   ; 76  L
        db 44h,6Ch,54h,54h,44h,44h,44h,00h   ; 77  M
        db 44h,64h,54h,4Ch,44h,44h,44h,00h   ; 78  N
        db 38h,44h,44h,44h,44h,44h,38h,00h   ; 79  O
        db 78h,44h,44h,78h,40h,40h,40h,00h   ; 80  P
        db 38h,44h,44h,44h,54h,48h,34h,00h   ; 81  Q
        db 78h,44h,44h,78h,50h,48h,44h,00h   ; 82  R
        db 3Ch,40h,40h,38h,04h,04h,78h,00h   ; 83  S
        db 7Ch,10h,10h,10h,10h,10h,10h,00h   ; 84  T
        db 44h,44h,44h,44h,44h,44h,38h,00h   ; 85  U
        db 44h,44h,44h,44h,44h,28h,10h,00h   ; 86  V
        db 44h,44h,44h,54h,54h,6Ch,44h,00h   ; 87  W
        db 44h,44h,28h,10h,28h,44h,44h,00h   ; 88  X
        db 44h,44h,28h,10h,10h,10h,10h,00h   ; 89  Y
        db 7Ch,04h,08h,10h,20h,40h,7Ch,00h   ; 90  Z
        db 6Ch,0FEh,0FEh,0FEh,7Ch,38h,10h,00h   ; 91  filled heart
        db 6Ch,92h,82h,82h,44h,28h,10h,00h   ; 92  empty heart
FONT_FIRST      equ 32
FONT_LAST       equ 92

; AddScore(points) - every point and every extra life goes through here.
; Points are added to the 32-bit score with ADD + ADC and the score never
; goes above 999,999 (000F423Fh).  AddScore(SCORE_1UP) gives a life instead
; (never more than 99).   Keeps: all registers
AddScore:
        push bp
        mov  bp, sp
        push ax
        mov  ax, [bp+4]
        cmp  ax, SCORE_1UP
        jne  .points
        cmp  word [lives], MAX_LIVES
        jae  .done
        inc  word [lives]
        jmp  .done
.points:
        add  [score_lo], ax
        adc  word [score_hi], 0     ; carry goes into the high word
        cmp  word [score_hi], 000Fh
        jb   .done
        ja   .clamp
        cmp  word [score_lo], 423Fh
        jbe  .done
.clamp: mov  word [score_hi], 000Fh
        mov  word [score_lo], 423Fh
.done:  pop  ax
        pop  bp
        ret  2

; DrawChar(x, y, char, colour, scale) - one letter of our font.
; Each row byte is shifted left; every 1 bit that falls into the carry is a
; pixel.  Scale 1 writes straight into the buffer (must be fully on the
; screen); a bigger scale draws each pixel as a scale x scale FillRect.
; Keeps: all registers
DrawChar:
        push bp
        mov  bp, sp
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        push es
        mov  si, [bp+8]
        cmp  si, FONT_FIRST
        jb   .no_char
        cmp  si, FONT_LAST
        jbe  .ok
.no_char:
        jmp  .done
.ok:    sub  si, FONT_FIRST
        shl  si, 3
        add  si, font_data          ; SI -> first row of the letter
        mov  di, [bp+12]            ; DI = scale
        cmp  di, 1
        jne  .big
        mov  es, [fb_seg]           ; ---- scale 1 ----
        mov  ax, [bp+6]
        mov  di, ax
        shl  di, 8
        shl  ax, 6
        add  di, ax
        add  di, [bp+4]             ; DI = y*320 + x
        mov  ah, [bp+10]            ; AH = colour
        mov  dx, 8
.frow:  mov  al, [si]
        mov  cx, 8
        mov  bx, di
.fcol:  shl  al, 1
        jnc  .fnext
        mov  [es:bx], ah
.fnext: inc  bx
        loop .fcol
        inc  si
        add  di, SCREEN_W
        dec  dx
        jnz  .frow
        jmp  .done
.big:   mov  dx, [bp+6]             ; ---- bigger: DX = y of the row ----
        mov  ch, 8                  ; CH = rows left
.brow:  mov  al, [si]
        mov  bx, [bp+4]             ; BX = x of the pixel
        mov  cl, 8                  ; CL = pixels left in the row
.bcol:  shl  al, 1
        jnc  .bnext
        push word [bp+10]
        push di
        push di
        push dx
        push bx
        call FillRect
.bnext: add  bx, di
        dec  cl
        jnz  .bcol
        inc  si
        add  dx, di
        dec  ch
        jnz  .brow
.done:  pop  es
        pop  di
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        pop  bp
        ret  10

; DrawText(x, y, string, colour, scale) - a 0-ended string.
DrawText:
        push bp
        mov  bp, sp
        push ax
        push bx
        push cx
        push si
        mov  si, [bp+8]
        mov  bx, [bp+4]
        mov  cx, [bp+12]
        shl  cx, 3                  ; letter width = 8 * scale
.next:  mov  al, [si]
        or   al, al
        jz   .done
        xor  ah, ah
        push word [bp+12]
        push word [bp+10]
        push ax
        push word [bp+6]
        push bx
        call DrawChar
        add  bx, cx
        inc  si
        jmp  .next
.done:  pop  si
        pop  cx
        pop  bx
        pop  ax
        pop  bp
        ret  10

; DrawTextList(list) - draw a list of fixed texts.  Each entry is
; "dw string, x, y, colour, scale"; the list ends with dw 0.
DrawTextList:
        push bp
        mov  bp, sp
        push si
        mov  si, [bp+4]
.next:  cmp  word [si], 0
        je   .done
        push word [si+8]            ; scale
        push word [si+6]            ; colour
        push word [si]              ; string
        push word [si+4]            ; y
        push word [si+2]            ; x
        call DrawText
        add  si, 10                 ; next entry
        jmp  .next
.done:  pop  si
        pop  bp
        ret  2

; PrintNumber(x, y, low, high, digits, colour) - a 32-bit number in decimal,
; with leading zeros up to "digits".  We divide by 10 again and again (high
; word first, its remainder goes on into the low word) and PUSH each
; remainder; POPping them gives the digits left to right.
; Keeps: all registers (SI:DI = number, BX = 10, CX = digit count)
PrintNumber:
        push bp
        mov  bp, sp
        push ax
        push bx
        push cx
        push dx
        push si
        push di
        mov  di, [bp+8]
        mov  si, [bp+10]
        mov  bx, 10
        xor  cx, cx
.divide:
        xor  dx, dx
        mov  ax, si
        div  bx
        mov  si, ax
        mov  ax, di
        div  bx
        mov  di, ax
        push dx                     ; one digit
        inc  cx
        mov  ax, si
        or   ax, di
        jnz  .divide
.pad:   cmp  cx, [bp+12]
        jae  .print
        push 0
        inc  cx
        jmp  .pad
.print: mov  bx, [bp+4]
.out:   pop  ax
        add  ax, '0'
        push 1
        push word [bp+14]
        push ax
        push word [bp+6]
        push bx
        call DrawChar
        add  bx, 8
        loop .out
        pop  di
        pop  si
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        pop  bp
        ret  12

; DrawHUD - the top 16-pixel strip, drawn every frame (it does not scroll):
; SCORE 6 digits, COINS x + 2 digits, WORLD 1-1, TIME 3 digits, LIVES x + n,
; HP two hearts (Small: 1 full + 1 empty, Super: 2 full).
; Keeps: all registers
DrawHUD:
        push ax
        push 1
        push C_WHITE
        push str_hud                ; all the labels in one line
        push 0
        push 8
        call DrawText
        push C_WHITE                ; score
        push 6
        push word [score_hi]
        push word [score_lo]
        push 8
        push 8
        call PrintNumber
        push 1                      ; coins
        push C_WHITE
        push str_x
        push 8
        push 72
        call DrawText
        push C_WHITE
        push 2
        push 0
        push word [coins]
        push 8
        push 80
        call PrintNumber
        push 1                      ; world
        push C_WHITE
        push str_world_no
        push 8
        push 136
        call DrawText
        push C_WHITE                ; time
        push 3
        push 0
        push word [time_left]
        push 8
        push 184
        call PrintNumber
        push 1                      ; lives
        push C_WHITE
        push str_x
        push 8
        push 224
        call DrawText
        push C_WHITE
        push 1
        push 0
        push word [lives]
        push 8
        push 232
        call PrintNumber
        push 1                      ; hearts
        push C_RED
        push str_heart_full
        push 8
        push 280
        call DrawText
        mov  ax, str_heart_empty
        cmp  byte [hp], 2
        jb   .second
        mov  ax, str_heart_full
.second:
        push 1
        push C_RED
        push ax
        push 8
        push 292
        call DrawText
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 14 - GAME STATES, SCREENS AND MENUS
;  game_state holds the state number.  The main loop calls the handler of
;  that state through the jump table state_table.  Each handler does one
;  frame: read keys, update, draw into the buffer, copy it to the screen.
; ============================================================================

state_table:
        dw StateTitle, StatePlaying, StatePaused, StateDying, StateLifeLost
        dw StateWinSeq, StateLevelDone, StateGameOver, StateExit
        dw StateColourTest

; Fixed texts of each screen, drawn by DrawTextList.
; Each line: string, x, y, colour, scale.  A 0 ends the list.
title_texts:
        dw str_title1, 28, 18, C_RED, 3
        dw str_title2, 112, 46, C_GOLD, 2
        dw str_course, 84, 140, C_WHITE, 1
        dw str_team1, 76, 156, C_WHITE, 1
        dw str_team2, 68, 168, C_WHITE, 1
        dw str_team3, 80, 180, C_WHITE, 1
        dw 0

paused_texts:
        dw str_paused, 112, 84, C_YELLOW, 2
        dw 0

lifelost_texts:
        dw str_world_full, 88, 70, C_WHITE, 2
        dw str_x, 152, 104, C_WHITE, 2
        dw 0

leveldone_texts:
        dw str_level_done, 40, 28, C_YELLOW, 2
        dw str_score, 40, 64, C_WHITE, 1
        dw str_coins, 40, 80, C_WHITE, 1
        dw str_time_left, 40, 96, C_WHITE, 1
        dw str_time_bonus, 40, 112, C_WHITE, 1
        dw str_x50, 168, 112, C_WHITE, 1
        dw str_final_score, 40, 136, C_YELLOW, 1
        dw str_press_enter, 116, 160, C_LGRAY, 1
        dw 0

gameover_texts:
        dw str_game_over, 52, 50, C_RED, 3
        dw str_final_score, 88, 100, C_WHITE, 1
        dw str_press_enter, 116, 140, C_LGRAY, 1
        dw 0

; RunState - call the handler of the current state: CALL [state_table+2*n].
RunState:
        push bx
        mov  bx, [game_state]
        shl  bx, 1
        call [state_table+bx]
        pop  bx
        ret

; ChangeState(state) - go to another state, restart its timer and forget
; old key presses (so one Enter is not used twice).
ChangeState:
        push bp
        mov  bp, sp
        push ax
        mov  ax, [bp+4]
        mov  [game_state], ax
        mov  word [state_timer], 0
        call ClearKeyHits
        pop  ax
        pop  bp
        ret  2

; DrawFlag - the flag on the left of the pole, at height flag_y.
DrawFlag:
        push ax
        push FLAG_POLE_X-9
        call WorldToScreen
        push 0
        push spr_flag
        push word [flag_y]
        push ax
        call DrawSprite             ; DrawSprite cuts it if it is off screen
        pop  ax
        ret

; DrawPlayfield - frame step 9: sky, map, flag, items, enemies, Mario, HUD.
DrawPlayfield:
        call ClearFrameBuffer
        call DrawMap
        call DrawFlag
        call DrawItems
        call DrawEnemies
        call DrawMario
        call DrawHUD
        ret

; StateTitle - Up/Down move the highlight, Enter on START GAME starts a new
; game, Enter on EXIT or Esc quits, C shows the colour test.
StateTitle:
        push ax
        push bx
        push SC_UP
        call KeyHit
        or   ax, ax
        jz   .no_up
        mov  word [menu_sel], 0
.no_up: push SC_DOWN
        call KeyHit
        or   ax, ax
        jz   .no_down
        mov  word [menu_sel], 1
.no_down:
        mov  bx, ST_EXIT
        push SC_ESC
        call KeyHit
        or   ax, ax
        jnz  .change
        mov  bx, ST_COLOURTEST
        push SC_C
        call KeyHit
        or   ax, ax
        jnz  .change
        push SC_ENTER
        call KeyHit
        or   ax, ax
        jz   .draw
        mov  bx, ST_EXIT
        cmp  word [menu_sel], 1
        je   .change
        call NewGame
        mov  bx, ST_PLAYING
.change:
        push bx
        call ChangeState
        jmp  .done
.draw:  push C_NAVY                 ; ---- draw the title screen ----
        call ClearScreenColour
        push C_GOLD
        push 192
        push 312
        push 4
        push 4
        call DrawFrameBox
        push title_texts
        call DrawTextList           ; all the fixed texts
        mov  ax, C_WHITE            ; START GAME (yellow when chosen)
        cmp  word [menu_sel], 0
        jne  .c1
        mov  ax, C_YELLOW
.c1:    push 1
        push ax
        push str_start
        push 90
        push 124
        call DrawText
        mov  ax, C_WHITE            ; EXIT
        cmp  word [menu_sel], 1
        jne  .c2
        mov  ax, C_YELLOW
.c2:    push 1
        push ax
        push str_exit
        push 106
        push 124
        call DrawText
        mov  bx, [menu_sel]         ; arrow at y = 90 + 16 * choice
        shl  bx, 4
        add  bx, 90
        push 1
        push C_YELLOW
        push str_arrow
        push bx
        push 108
        call DrawText
        call CopyFrameBuffer
.done:  pop  bx
        pop  ax
        ret

; StatePlaying - one frame in the order of Section 5.13:
;  1 wait for the tick (main loop)   2 keys          3 Mario
;  4 enemies and items               5 Mario against enemies, items, blocks
;  6 clock and blinking timer        7 death or flag  8 camera
;  9 draw                            10 copy to the screen
; Esc -> title, P -> pause, F1 / F2 are the debug keys.
StatePlaying:
        push ax
        push cx
        push SC_ESC
        call KeyHit
        or   ax, ax
        jz   .no_esc
        push ST_TITLE
        call ChangeState
        jmp  .done
.no_esc:
        push SC_P
        call KeyHit
        or   ax, ax
        jz   .no_pause
        push ST_PAUSED
        call ChangeState
        jmp  .done
.no_pause:
        push SC_F1                  ; debug: time = 5 seconds
        call KeyHit
        or   ax, ax
        jz   .no_f1
        mov  word [time_left], 5
.no_f1: push SC_F2                  ; debug: 99 more coins
        call KeyHit
        or   ax, ax
        jz   .no_f2
        mov  cx, 99
.coin:  call AddCoin
        loop .coin
.no_f2: call ReadPlayerInput        ; 2
        call UpdateMario            ; 3
        call UpdateEnemies          ; 4
        call UpdateItems
        call ResolveMarioEnemies    ; 5
        call ResolveMarioItems
        call CollectMapCoins
        call ProcessBlockHit
        call UpdateClock            ; 6
        cmp  word [invuln_timer], 0
        je   .step7
        dec  word [invuln_timer]
.step7: call CheckDeathAndFlag      ; 7
        call UpdateCamera           ; 8
        call DrawPlayfield          ; 9
        call CopyFrameBuffer        ; 10
        inc  word [frame_count]
.done:  pop  cx
        pop  ax
        ret

; StatePaused - the picture stays with "PAUSED" on it; nothing moves and
; the clock is stopped.  P = continue, Esc = title.
StatePaused:
        push ax
        push SC_P
        call KeyHit
        or   ax, ax
        jz   .no_p
        call ResumeClock            ; do not count the paused time
        push ST_PLAYING
        call ChangeState
        jmp  .done
.no_p:  push SC_ESC
        call KeyHit
        or   ax, ax
        jz   .draw
        push ST_TITLE
        call ChangeState
        jmp  .done
.draw:  call DrawPlayfield
        push C_NAVY
        push 32
        push 136
        push 76
        push 92
        call FillRect
        push C_GOLD
        push 32
        push 136
        push 76
        push 92
        call DrawFrameBox
        push paused_texts
        call DrawTextList           ; all the fixed texts
        call CopyFrameBuffer
.done:  pop  ax
        ret

; StateDying / StateWinSeq - move the animation on, draw, copy.
StateDying:
        call UpdateDeath
        call DrawPlayfield
        call CopyFrameBuffer
        ret
StateWinSeq:
        call UpdateWin
        call DrawPlayfield
        call CopyFrameBuffer
        ret

; StateLifeLost - "WORLD 1-1", a Mario picture and the lives left for about
; 2 s, then the level starts again.
StateLifeLost:
        inc  word [state_timer]
        cmp  word [state_timer], LIFELOST_TICKS
        jb   .draw
        call ResetLevel
        push ST_PLAYING
        call ChangeState
        ret
.draw:  push C_BLACK
        call ClearScreenColour
        push lifelost_texts
        call DrawTextList           ; all the fixed texts
        push 0
        push spr_small_stand
        push 104
        push 128
        call DrawSprite
        push C_WHITE
        push 1
        push 0
        push word [lives]
        push 108
        push 176
        call PrintNumber
        call CopyFrameBuffer
        ret

; StateLevelDone - score, coins, time left, time bonus and final score.
; Enter goes back to the title.
StateLevelDone:
        push ax
        push SC_ENTER
        call KeyHit
        or   ax, ax
        jz   .draw
        push ST_TITLE
        call ChangeState
        jmp  .done
.draw:  push C_NAVY
        call ClearScreenColour
        push C_GOLD
        push 168
        push 288
        push 16
        push 16
        call DrawFrameBox
        push leveldone_texts
        call DrawTextList           ; all the fixed texts
        push C_WHITE
        push 6
        push word [score_before_hi]
        push word [score_before_lo]
        push 64
        push 200
        call PrintNumber
        push C_WHITE
        push 2
        push 0
        push word [coins]
        push 80
        push 200
        call PrintNumber
        push C_WHITE
        push 3
        push 0
        push word [time_left]
        push 96
        push 200
        call PrintNumber
        push C_WHITE
        push 3
        push 0
        push word [time_left]
        push 112
        push 136
        call PrintNumber
        push C_YELLOW
        push 1
        push 0
        push word [time_bonus]
        push 112
        push 224
        call PrintNumber
        push C_YELLOW
        push 6
        push word [score_hi]
        push word [score_lo]
        push 136
        push 200
        call PrintNumber
        call CopyFrameBuffer
.done:  pop  ax
        ret

; StateGameOver - the final score; Enter goes back to the title.
StateGameOver:
        push ax
        push SC_ENTER
        call KeyHit
        or   ax, ax
        jz   .draw
        push ST_TITLE
        call ChangeState
        jmp  .done
.draw:  push C_BLACK
        call ClearScreenColour
        push C_RED
        push 168
        push 288
        push 16
        push 16
        call DrawFrameBox
        push gameover_texts
        call DrawTextList           ; all the fixed texts
        push C_YELLOW
        push 6
        push word [score_hi]
        push word [score_lo]
        push 100
        push 184
        call PrintNumber
        call CopyFrameBuffer
.done:  pop  ax
        ret

; StateExit - never runs: the main loop stops when it sees ST_EXIT.
StateExit:
        ret

; StateColourTest - debug screen of Module 2; Enter or Esc = back.
StateColourTest:
        push ax
        push cx
        push SC_ESC
        call KeyHit
        mov  cx, ax
        push SC_ENTER
        call KeyHit
        or   ax, cx                 ; Esc or Enter pressed?
        jnz  .back
        call DrawColourTest
        call CopyFrameBuffer
        jmp  .done
.back:  push ST_TITLE
        call ChangeState
.done:  pop  cx
        pop  ax
        ret

; ============================================================================
;  MANUAL MODULE 15 - WIN, LOSE, RESTART AND CLEAN EXIT
; ============================================================================

; ResetLevel - after a lost life (and at a new game): map, enemies, items,
; clock 300, camera 0, Small Mario at the start.  Score, coins and lives
; are kept.
ResetLevel:
        call ResetMap
        call ResetEnemies
        call ResetItems
        call StartClock
        mov  word [camera_x], 0
        call ResetMario
        mov  byte [death_cause], DEATH_NONE
        mov  byte [win_phase], 0
        mov  word [flag_y], FLAG_START_Y
        mov  word [block_hit_col], 0FFFFh
        mov  word [frame_count], 0
        ret

; NewGame - score 0, coins 0, lives 3, then ResetLevel.
NewGame:
        mov  word [score_lo], 0
        mov  word [score_hi], 0
        mov  word [coins], 0
        mov  word [lives], START_LIVES
        mov  word [time_bonus], 0
        call ResetLevel
        ret

; StartDeath(cause) - go to DYING (enemies, clock and keys stop, because
; only DYING runs now), show the jump picture and give a small hop up,
; except for a pit, where he just keeps falling.
StartDeath:
        push bp
        mov  bp, sp
        push ST_DYING
        call ChangeState
        mov  word [mario_vx], 0
        mov  word [invuln_timer], 0
        mov  byte [pose], POSE_JUMP
        cmp  word [bp+4], DEATH_PIT
        je   .done
        mov  word [mario_vy], DEATH_HOP
.done:  pop  bp
        ret  2

; UpdateDeath - the death animation: gravity with no collisions, so Mario
; goes up and falls off the screen.  After about 1.5 s: lives - 1, then
; LIFE LOST (lives left) or GAME OVER.   Keeps: all registers
UpdateDeath:
        push ax
        mov  ax, [mario_vy]
        add  ax, GRAVITY
        cmp  ax, MAX_FALL
        jle  .vy_ok
        mov  ax, MAX_FALL
.vy_ok: mov  [mario_vy], ax
        push ax
        push mario_world_y_fr
        push mario_world_y
        call ApplyVelocity
        inc  word [state_timer]
        cmp  word [state_timer], DEATH_TICKS
        jb   .done
        dec  word [lives]
        mov  ax, ST_LIFELOST
        cmp  word [lives], 0
        jne  .go
        mov  ax, ST_GAMEOVER
.go:    push ax
        call ChangeState
.done:  pop  ax
        ret

; StartWin - Mario touched the pole: points for the row of his feet
; (rows 2-3 = 5000, 4 = 2000, 5 = 800, 6-7 = 400, 8 = 100), then the WIN
; SEQUENCE starts (clock and keys stop).   Keeps: all registers
StartWin:
        push bx
        mov  bx, [mario_world_y]
        add  bx, [mario_height]
        dec  bx                     ; BX = his lowest pixel row
        cmp  bx, 0
        jge  .row
        xor  bx, bx
.row:   shr  bx, 4                  ; map row
        cmp  bx, FLAG_BOTTOM_ROW
        jbe  .row_ok
        mov  bx, FLAG_BOTTOM_ROW
.row_ok:
        shl  bx, 1
        push word [flag_row_points+bx]
        call AddScore
        push ST_WINSEQ
        call ChangeState
        mov  byte [win_phase], 0
        mov  word [mario_vx], 0
        mov  word [mario_vy], 0
        mov  word [invuln_timer], 0
        mov  byte [facing], FACE_RIGHT
        mov  byte [pose], POSE_JUMP
        mov  word [mario_world_x], FLAG_POLE_X-9   ; hold on to the pole
        pop  bx
        ret

; UpdateWin - phase 0: Mario and the flag slide down the pole (about 1 s).
; Phase 1: Mario walks to the castle door and goes in (about 1 s).  Then
; the time left x 50 is added and LEVEL COMPLETE is shown.
; Keeps: all registers
UpdateWin:
        push ax
        push bx
        push dx
        inc  word [state_timer]
        cmp  byte [win_phase], 0
        jne  .walk
        mov  bx, GROUND_TOP_Y       ; ---- slide ----
        sub  bx, [mario_height]     ; BX = y with his feet on the ground
        mov  ax, [mario_world_y]
        add  ax, 4
        cmp  ax, bx
        jle  .y_ok
        mov  ax, bx
.y_ok:  mov  [mario_world_y], ax
        cmp  word [flag_y], FLAG_END_Y
        jae  .flag_down
        add  word [flag_y], 4
.flag_down:
        cmp  word [state_timer], SLIDE_TICKS
        jb   .done
        mov  byte [win_phase], 1    ; hop to the right side of the pole
        mov  word [state_timer], 0
        mov  word [mario_world_x], FLAG_POLE_X+TILE_SIZE
        mov  [mario_world_y], bx
        jmp  .done
.walk:  cmp  byte [mario_hidden], 0 ; ---- walk to the door ----
        jne  .walked
        add  word [mario_world_x], 2
        inc  byte [walk_anim]       ; legs move while he walks
        mov  byte [pose], POSE_RUN
        test byte [walk_anim], 4
        jz   .at_door
        mov  byte [pose], POSE_RUN2
.at_door:
        cmp  word [mario_world_x], CASTLE_DOOR_X
        jl   .walked
        mov  byte [mario_hidden], 1 ; he is inside
.walked:
        cmp  word [state_timer], WALK_TICKS
        jb   .done
        mov  ax, [score_lo]         ; remember the score before the bonus
        mov  [score_before_lo], ax
        mov  ax, [score_hi]
        mov  [score_before_hi], ax
        mov  ax, [time_left]
        mov  bx, 50
        mul  bx                     ; AX = time left * 50 (max 15000)
        mov  [time_bonus], ax
        push ax
        call AddScore
        push ST_LEVELDONE
        call ChangeState
.done:  pop  dx
        pop  bx
        pop  ax
        ret

; CheckDeathAndFlag - frame step 7: hurt to death by an enemy, fell in a
; pit, clock at 0, or touched the flag pole?   Keeps: all registers
CheckDeathAndFlag:
        push ax
        mov  ax, DEATH_ENEMY
        cmp  byte [death_cause], DEATH_NONE
        jne  .die
        mov  ax, DEATH_TIME
        cmp  word [time_left], 0
        je   .die
        call CheckPit
        or   ax, ax
        mov  ax, DEATH_PIT
        jnz  .die
        call CheckFlagPole
        or   ax, ax
        jz   .done
        call StartWin
        jmp  .done
.die:   push ax
        call StartDeath
.done:  pop  ax
        ret

; ShutdownProgram - the only way out: timer and keyboard handlers back,
; frame buffer freed, text mode, exit to DOS (INT 21h AH=4Ch).
ShutdownProgram:
        call RemoveTimer
        call RemoveKeyboard
        call FreeFrameBuffer
        call SetTextMode
        mov  ax, 4C00h
        int  21h

program_end:
