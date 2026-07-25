; build with: ..\..\fasm2\fasm2.cmd -e 5 1_glfw_tri.asm
;------------------------------------------------------------------------------
; fasm 64-bit / Windows / GLFW 3.x / OpenGL 3.3 core
; - Creates a window and context
; - Loads GL 3.x entry points via glfwGetProcAddress
; - Compiles minimal shaders
; - Sets up VAO/VBO for a colored triangle
; - Animates rotation using a time uniform
; - Handles resize with a framebuffer size callback (glViewport)
;------------------------------------------------------------------------------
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

;------------------------------ Constants -------------------------------------
GL_COLOR_BUFFER_BIT        = 0x00004000
GL_TRIANGLES               = 0x0004
GL_FLOAT                   = 0x1406
GL_ARRAY_BUFFER            = 0x8892
GL_STATIC_DRAW             = 0x88E4
GL_VERTEX_SHADER           = 0x8B31
GL_FRAGMENT_SHADER         = 0x8B30
GL_COMPILE_STATUS          = 0x8B81
GL_LINK_STATUS             = 0x8B82

; GLFW window hints
GLFW_CONTEXT_VERSION_MAJOR = 0x00022002
GLFW_CONTEXT_VERSION_MINOR = 0x00022003
GLFW_OPENGL_PROFILE        = 0x00022008
GLFW_OPENGL_CORE_PROFILE   = 0x00032001

iterate _,\
	glCreateShader,\
	glShaderSource,\
	glCompileShader,\
	glGetShaderiv,\
	glCreateProgram,\
	glAttachShader,\
	glLinkProgram,\
	glGetProgramiv,\
	glDeleteShader,\
	glGenVertexArrays,\
	glBindVertexArray,\
	glGenBuffers,\
	glBindBuffer,\
	glBufferData,\
	glVertexAttribPointer,\
	glEnableVertexAttribArray,\
	glUseProgram,\
	glGetUniformLocation,\
	glUniform1f,\
	glDrawArrays

	define CONTEXT_AWARE_FUNCTION_ENTRIES _
end iterate

;------------------------------ Data ------------------------------------------
section '.data' data readable writeable

; GLSL sources (null-terminated single string each)
vs_src db \
	'#version 330 core',10,\
	'layout(location=0) in vec2 aPos;',10,\
	'layout(location=1) in vec3 aCol;',10,\
	'out vec3 vCol;',10,\
	'uniform float uTime;',10,\
	'void main(){',10,\
		'float c=cos(uTime), s=sin(uTime);',10,\
		'vec2 p = vec2(c*aPos.x - s*aPos.y, s*aPos.x + c*aPos.y);',10,\
		'gl_Position = vec4(p,0.0,1.0);',10,\
		'vCol = aCol;',10,\
	'}',0

fs_src db \
	'#version 330 core',10,\
	'in vec3 vCol;',10,\
	'out vec4 FragColor;',10,\
	'void main(){ FragColor = vec4(vCol,1.0); }',0

GLOBSTR.here
align 4

; Interleaved vertex data: vec2 position + vec3 color
; 3 vertices * (2+3) floats = 15 floats = 60 bytes
vertices:
	dd  0.0,  0.5,	1.0, 0.2, 0.3
	dd -0.5, -0.5,	0.2, 1.0, 0.3
	dd  0.5, -0.5,	0.2, 0.3, 1.0

vs_id		dd ?
fs_id		dd ?
program         dd ?
vao             dd ?
vbo             dd ?
uTimeLoc        dd ?
tmpi            dd ?

align 8
p_vs_src	dq vs_src
p_fs_src	dq fs_src
hWindow		dq ? ; GLFWwindow *

irpv CAFE,CONTEXT_AWARE_FUNCTION_ENTRIES
	CAFE dq ?
end irpv

;------------------------------ Code ------------------------------------------
section '.text' code readable executable

FramebufferSizeCallback:
; RCX : GLFWwindow*
; EDX : int, width
; R8D : int, height
	enter 32, 0
	mov r9d, r8d
	mov r8d, edx
	invoke glViewport,0,0,r8d,r9d
	leave
	retn


start:	push rax

	invoke glfwInit
	test eax, eax
	jz .quit

	iterate <HINT,VALUE>,\
		GLFW_CONTEXT_VERSION_MAJOR, 3,\
		GLFW_CONTEXT_VERSION_MINOR, 3,\
		GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE

		invoke glfwWindowHint, HINT, VALUE
	end iterate

	invoke glfwCreateWindow, 800,600, 'fasm2 + glfw + gl 3.3', 0,0
	test rax, rax
	jz .term
	mov [hWindow], rax

	invoke  glfwMakeContextCurrent, [hWindow]
	invoke  glfwSwapInterval, 1

	invoke glViewport, 0,0, 800,600
	invoke glfwSetFramebufferSizeCallback, [hWindow],\
		addr FramebufferSizeCallback

; --- load gl entry points via glfwGetProcAddress ---

	irpv CAFE,CONTEXT_AWARE_FUNCTION_ENTRIES
		invoke glfwGetProcAddress, `CAFE
		mov [CAFE], rax
	end irpv

; --- build pipeline: shaders -> program ---

	invoke glCreateShader,GL_VERTEX_SHADER
	mov [vs_id], eax
	invoke glShaderSource,[vs_id],1,addr p_vs_src,0
	invoke glCompileShader,[vs_id]

	invoke glCreateShader,GL_FRAGMENT_SHADER
	mov [fs_id], eax
	invoke glShaderSource,[fs_id],1,addr p_fs_src,0
	invoke glCompileShader,[fs_id]

	invoke glCreateProgram
	mov [program], eax

	; attach + link

	invoke glAttachShader,[program],[vs_id]
	invoke glAttachShader,[program],[fs_id]

	invoke glLinkProgram,[program]

	invoke glDeleteShader,[vs_id]
	invoke glDeleteShader,[fs_id]

	invoke glUseProgram,[program]

	invoke glGetUniformLocation,[program],'uTime'
	mov [uTimeLoc], eax

; --- VAO/VBO and vertex format ---

	invoke glGenVertexArrays,1,addr vao
	invoke glBindVertexArray,[vao]

	invoke glGenBuffers,1,addr vbo
	invoke glBindBuffer,GL_ARRAY_BUFFER,[vbo]

	invoke glBufferData,GL_ARRAY_BUFFER,60,addr vertices,GL_STATIC_DRAW

	invoke glVertexAttribPointer,\; position
		0,\		; index, layout(location=0)
		2,\		; size(vec2)
		GL_FLOAT,\	; type
		0,\		; normalized
		20,\		; stride(bytes)
		0		; offset(bytes)
	invoke glEnableVertexAttribArray,0

	invoke glVertexAttribPointer,\; color
		1,\		; index, layout(location=1)
		3,\		; size(vec3)
		GL_FLOAT,\	; type
		0,\		; normalized
		20,\		; stride(bytes)
		8		; offset(bytes), skip vec2
	invoke glEnableVertexAttribArray,1
.loop:
	invoke glfwGetTime	; returns double in xmm0
	cvtsd2ss xmm1, xmm0	; -> float in xmm1
	invoke glUniform1f,[uTimeLoc],float xmm1

	invoke glClearColor,float dword 0.02,float dword 0.02,float dword 0.04,float dword 1.0
	invoke glClear,GL_COLOR_BUFFER_BIT

	invoke glDrawArrays,GL_TRIANGLES,0,3

	invoke  glfwSwapBuffers, [hWindow]
	invoke  glfwPollEvents
	invoke  glfwWindowShouldClose, [hWindow]
	test eax, eax
	jz .loop

.term:	invoke glfwTerminate
.quit:	invoke ExitProcess, 0
	jmp $

;------------------------------ Imports ----------------------------------------
section '.idata' import data readable writeable
library glfw3,'glfw3.dll',\
        kernel32,'kernel32.dll',\
        opengl32,'opengl32.dll'

import kernel32,\
	ExitProcess,'ExitProcess'

import glfw3,\
	glfwInit,'glfwInit',\
	glfwWindowHint,'glfwWindowHint',\
	glfwCreateWindow,'glfwCreateWindow',\
	glfwMakeContextCurrent,'glfwMakeContextCurrent',\
	glfwSwapInterval,'glfwSwapInterval',\
	glfwPollEvents,'glfwPollEvents',\
	glfwSwapBuffers,'glfwSwapBuffers',\
	glfwWindowShouldClose,'glfwWindowShouldClose',\
	glfwTerminate,'glfwTerminate',\
	glfwGetProcAddress,'glfwGetProcAddress',\
	glfwGetTime,'glfwGetTime',\
	glfwSetFramebufferSizeCallback,'glfwSetFramebufferSizeCallback'

import opengl32,\
	glClear,'glClear',\
	glClearColor,'glClearColor',\
	glViewport,'glViewport'

; References:
;	https://registry.khronos.org/OpenGL-Refpages/
;	https://www.glfw.org/docs/latest/
