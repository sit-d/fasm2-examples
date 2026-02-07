@echo off
REM	change path to where your fasm2 is located
set path=C:\fasm\fasm2;%path%
REM	using default options where possible
del conio.exe conio.obj 2>NUL
call fasm2 conio.asm
REM	the linker warning (LNK4281) is incorrect, ASLR has no impact on FIXED objects!
link /DEFAULTLIB:WindowsApp /FIXED conio.obj