; ============================================================================
;  SUPER MARIO ENGINE  -  EL2003 Computer Organization & Assembly Language
;  Team : 25F-3044 Abdul Rehman, 25F-3085 Mirza Asad Ali, 25F-3047 Umair Bilal
;  Build: nasm -f bin mario.asm -o MARIO.COM   (or BUILD.BAT)
;
;  VERSION 1 OF 8  -  modules 1 to 1 are done.
;  New in this version: Module 1 - Program Skeleton.
;  Procedures of later modules are empty stubs at the end of the file,
;  and a small test section shows what this module can do.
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


; ============================================================================
;  TEST CODE FOR MODULE 1 ONLY  (it is removed in module 2)
;  There are no game states, no graphics and no frame buffer yet.
;  RunState stops the main loop at once, so this version starts,
;  runs the main loop one time, prints a message and goes back to DOS.
; ============================================================================

RunState:
        mov  word [game_state], ST_EXIT
        ret

AllocFrameBuffer:                   ; real one comes in module 4
        clc
        ret

ShutdownProgram:
        mov  dx, str_test
        mov  ah, 09h
        int  21h
        mov  ax, 4C00h
        int  21h

str_test db 'Module 1 OK: skeleton assembled and ran the main loop.', 13, 10, '$'

; ============================================================================
;  EMPTY STUBS  -  these procedures are written in a later module.
;  They only let this version assemble and run; each one is replaced
;  by the real code in the module shown next to it.
; ============================================================================
SetGraphicsMode:
        ret                         ; real one in module 2
SetPalette:
        ret                         ; real one in module 2
InstallKeyboard:
        ret                         ; real one in module 5
InstallTimer:
        ret                         ; real one in module 5
WaitTick:
        ret                         ; real one in module 5
ChangeState:
        ret  2                      ; real one in module 8
