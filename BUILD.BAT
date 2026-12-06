@echo off
rem Build SUPER MARIO ENGINE (run inside DOSBox, NASM must be on the path)
nasm -f bin mario.asm -o MARIO.COM -l MARIO.LST
if errorlevel 1 goto failed
echo Build OK: MARIO.COM
goto end
:failed
echo Build FAILED
:end
