; ..\..\fasm2\fasm2.cmd -e 5 0_glfw.asm
format PE64 NX GUI 5.0
entry start

include 'win64a.inc'
include '../conio/globstr.inc'
GLOBSTR.reuse := 1
macro fastcall?.inline_string var
	local data
	data GLOBSTR var,0
	redefine var data
end macro


section '.data' data readable writeable
	hWindow dq ? ; GLFWwindow *
	GLOBSTR.here


section '.text' code readable executable

start:
	push rax ; align stack

	invoke glfwInit
	test eax, eax
	jz .quit

	invoke glfwCreateWindow,800,600,'glfw + fasm2',0,0
	test rax, rax
        jz .term
	mov [hWindow], rax

	invoke glfwMakeContextCurrent,[hWindow]
;	invoke glfwSwapInterval,1

.loop:	invoke glClearColor,\
		float dword 0.0,\	; red
		float dword 0.6,\	; green
		float dword 0.8,\	; blue
		float dword 1.0		; alpha
	invoke glClear,0x00004000 ; GL_COLOR_BUFFER_BIT

	invoke glfwSwapBuffers,[hWindow]
	invoke glfwPollEvents
	invoke glfwWindowShouldClose,[hWindow]
	test eax, eax
	jz .loop

.term:	invoke glfwTerminate
.quit:	invoke ExitProcess,0
	jmp $


section '.idata' import data readable writeable
library	glfw3,'glfw3.dll',\
	kernel32,'kernel32.dll',\
	opengl32,'opengl32.dll'

import glfw3,\
	glfwCreateWindow,'glfwCreateWindow',\
	glfwInit,'glfwInit',\
	glfwMakeContextCurrent,'glfwMakeContextCurrent',\
	glfwPollEvents,'glfwPollEvents',\
	glfwSwapBuffers,'glfwSwapBuffers',\
	glfwTerminate,'glfwTerminate',\
	glfwWindowShouldClose,'glfwWindowShouldClose'

import  kernel32,\
        ExitProcess,'ExitProcess'

import opengl32,\
	glClear,'glClear',\
	glClearColor,'glClearColor'
