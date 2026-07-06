; build: fasm2 -e 5 diag_viewer.asm
; run:   diag_viewer.exe  (glfw3.dll must be findable)
;------------------------------------------------------------------------------
; fasm2 64-bit / Windows / GLFW 3.x / OpenGL 4.5 core
; Monitor Diagnostic Shader Viewer
;
; - Nine diagnostic fragment shaders rendered as a full-screen triangle
; - Left/Right arrows cycle shaders; 1-9 keys jump directly
; - Escape quits
; - Framebuffer resize updates the UBO resolution
;------------------------------------------------------------------------------

format PE64 NX GUI 5.0
entry start

include 'win64a.inc'
include '../../conio/globstr.inc'
GLOBSTR.reuse := 1
macro fastcall?.inline_string var
	local data
	data GLOBSTR var,0
	redefine var data
end macro

;------------------------------ GL/GLFW consts --------------------------------
GL_COLOR_BUFFER_BIT	= 0x00004000
GL_TRIANGLES		= 0x0004
GL_FLOAT		= 0x1406
GL_ARRAY_BUFFER		= 0x8892
GL_STATIC_DRAW		= 0x88E4
GL_DYNAMIC_DRAW		= 0x88E8
GL_UNIFORM_BUFFER	= 0x8A11
GL_VERTEX_SHADER	= 0x8B31
GL_FRAGMENT_SHADER	= 0x8B30
GL_COMPILE_STATUS	= 0x8B81
GL_LINK_STATUS		= 0x8B82

GLFW_CONTEXT_VERSION_MAJOR = 0x00022002
GLFW_CONTEXT_VERSION_MINOR = 0x00022003
GLFW_OPENGL_PROFILE        = 0x00022008
GLFW_OPENGL_CORE_PROFILE   = 0x00032001

GLFW_KEY_1      = 49
GLFW_KEY_ESCAPE = 256
GLFW_KEY_RIGHT  = 262
GLFW_KEY_LEFT   = 263
GLFW_PRESS      = 1

SHADER_COUNT = 9

iterate _,\
	glCreateShader,glShaderSource,glCompileShader,glGetShaderiv,\
	glAttachShader,glDeleteShader,\
	glCreateProgram,glLinkProgram,glUseProgram,glGetProgramiv,\
	glGenVertexArrays,glBindVertexArray,\
	glGenBuffers,glBindBuffer,glBufferData,glBufferSubData,\
	glBindBufferBase,\
	glDrawArrays

	if used _
		define CONTEXT_AWARE_FUNCTION_ENTRIES _
	end if
end iterate

;------------------------------ Data ------------------------------------------
section '.data' data readable writeable

; --- vertex shader (full-screen cover triangle, no VBO) ---
vs_src file 'diag_viewer.vs'
	db 0

; --- fragment shader sources (embedded from ../glsl/) ---
fs_0: file 'diag_gradient.frag'
	db 0
fs_1: file 'diag_hsv_wheel.frag'
	db 0
fs_2: file 'diag_banding.frag'
	db 0
fs_3: file 'diag_gamma_ramp.frag'
	db 0
fs_4: file 'diag_motion.frag'
	db 0
fs_5: file 'diag_strobe.frag'
	db 0
fs_6: file 'diag_subpixel.frag'
	db 0
fs_7: file 'diag_hdr_clipping.frag'
	db 0
fs_8: file 'diag_hdr_gamut.frag'
	db 0

GLOBSTR.here
align 8

; --- pointer tables ---
p_vs_src	dq vs_src
p_tmp_src	dq ?
fs_ptrs		dq fs_0, fs_1, fs_2, fs_3, fs_4, fs_5, fs_6, fs_7, fs_8

; --- window title strings ---
title_0 db 'Monitor Diagnostics [1/9] RGB Gradient',0
title_1 db 'Monitor Diagnostics [2/9] HSV Wheel',0
title_2 db 'Monitor Diagnostics [3/9] Banding Steps',0
title_3 db 'Monitor Diagnostics [4/9] Gamma Ramp',0
title_4 db 'Monitor Diagnostics [5/9] Motion Response',0
title_5 db 'Monitor Diagnostics [6/9] Strobe Flicker',0
title_6 db 'Monitor Diagnostics [7/9] Sub-pixel Grid',0
title_7 db 'Monitor Diagnostics [8/9] HDR Clipping',0
title_8 db 'Monitor Diagnostics [9/9] HDR Wide Gamut',0

align 8
titles	dq title_0, title_1, title_2, title_3, title_4
	dq title_5, title_6, title_7, title_8

; --- GL state ---
align 4
programs	rd SHADER_COUNT		; program IDs for the 9 shaders
current		dd 0
frame_ctr	dd 0

vs_id		dd ?
fs_id		dd ?
tmp_prog	dd ?
vao		dd ?
ubo		dd ?
fb_w		dd ?
fb_h		dd ?
tmpi		dd ?

; UBO data: matches std140 layout of Uniforms block
;   vec2  resolution  (offset 0,  8 bytes)
;   float time        (offset 8,  4 bytes)
;   uint  frame       (offset 12, 4 bytes)
align 16
ubo_data:
  .res_x	dd ?
  .res_y	dd ?
  .time		dd ?
  .frame	dd ?

; key callback temporaries (single-threaded, safe as globals)
kc_win		dq ?
kc_title	dq ?

align 8
hWindow		dq ?

irpv CAFE,CONTEXT_AWARE_FUNCTION_ENTRIES
	CAFE dq ?
end irpv

;------------------------------ Code ------------------------------------------
section '.text' code readable executable

;--- Framebuffer size callback ------------------------------------------------
FramebufferSizeCallback:
; RCX = window, EDX = width, R8D = height
	enter 32, 0
	mov [fb_w], edx
	mov [fb_h], r8d
	mov r9d, r8d
	mov r8d, edx
	invoke glViewport, 0, 0, r8d, r9d
	leave
	retn

;--- Key callback -------------------------------------------------------------
KeyCallback:
; RCX = window, EDX = key, R8D = scancode, R9D = action
	cmp r9d, GLFW_PRESS
	jne .kc_ret

	cmp edx, GLFW_KEY_ESCAPE
	je .kc_esc
	cmp edx, GLFW_KEY_RIGHT
	je .kc_right
	cmp edx, GLFW_KEY_LEFT
	je .kc_left

	; number keys 1-9 -> direct select
	lea eax, [edx - GLFW_KEY_1]
	cmp eax, SHADER_COUNT
	jae .kc_ret
	mov [current], eax
	jmp .kc_title

.kc_right:
	mov eax, [current]
	inc eax
	cmp eax, SHADER_COUNT
	jb @F
	xor eax, eax
@@:	mov [current], eax
	jmp .kc_title

.kc_left:
	mov eax, [current]
	dec eax
	jns @F
	mov eax, SHADER_COUNT - 1
@@:	mov [current], eax
	jmp .kc_title

.kc_esc:
	enter 32, 0
	invoke glfwSetWindowShouldClose, rcx, 1
	leave
	retn

.kc_title:
	; update window title and reset frame counter
	mov [kc_win], rcx
	enter 32, 0
	mov eax, [current]
	lea rcx, [titles]
	mov rax, [rcx + rax*8]
	mov [kc_title], rax
	invoke glfwSetWindowTitle, [kc_win], [kc_title]
	mov dword [frame_ctr], 0
	leave
.kc_ret:
	retn

;--- Entry point --------------------------------------------------------------
start:	push rax

	invoke glfwInit
	test eax, eax
	jz .quit

	iterate <HINT, VALUE>,\
		GLFW_CONTEXT_VERSION_MAJOR, 4,\
		GLFW_CONTEXT_VERSION_MINOR, 5,\
		GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE

		invoke glfwWindowHint, HINT, VALUE
	end iterate

	invoke glfwCreateWindow, 1280, 720,\
		'Monitor Diagnostics', 0, 0
	test rax, rax
	jz .term
	mov [hWindow], rax

	invoke glfwMakeContextCurrent, [hWindow]
	invoke glfwSwapInterval, 1

	invoke glViewport, 0, 0, 1280, 720
	mov [fb_w], 1280
	mov [fb_h], 720
	invoke glfwSetFramebufferSizeCallback, [hWindow],\
		addr FramebufferSizeCallback
	invoke glfwSetKeyCallback, [hWindow], addr KeyCallback

; --- load GL entry points via glfwGetProcAddress ---

	irpv CAFE, CONTEXT_AWARE_FUNCTION_ENTRIES
		invoke glfwGetProcAddress, `CAFE
		mov [CAFE], rax
	end irpv

; --- compile shared vertex shader ---

	invoke glCreateShader, GL_VERTEX_SHADER
	mov [vs_id], eax
	invoke glShaderSource, [vs_id], 1, addr p_vs_src, 0
	invoke glCompileShader, [vs_id]

; --- compile 9 fragment shaders into 9 programs ---

	xor esi, esi
.compile:
	invoke glCreateShader, GL_FRAGMENT_SHADER
	mov [fs_id], eax

	lea rax, [fs_ptrs]
	mov rax, [rax + rsi*8]
	mov [p_tmp_src], rax
	invoke glShaderSource, [fs_id], 1, addr p_tmp_src, 0
	invoke glCompileShader, [fs_id]

	invoke glCreateProgram
	mov [tmp_prog], eax
	lea rcx, [programs]
	mov [rcx + rsi*4], eax

	invoke glAttachShader, [tmp_prog], [vs_id]
	invoke glAttachShader, [tmp_prog], [fs_id]
	invoke glLinkProgram, [tmp_prog]
	invoke glDeleteShader, [fs_id]

	inc esi
	cmp esi, SHADER_COUNT
	jb .compile

	invoke glDeleteShader, [vs_id]

; --- empty VAO (required by core profile, no vertex attribs) ---

	invoke glGenVertexArrays, 1, addr vao
	invoke glBindVertexArray, [vao]

; --- UBO for uniforms (std140, binding = 0) ---

	invoke glGenBuffers, 1, addr ubo
	invoke glBindBuffer, GL_UNIFORM_BUFFER, [ubo]
	invoke glBufferData, GL_UNIFORM_BUFFER, 16, 0, GL_DYNAMIC_DRAW
	invoke glBindBufferBase, GL_UNIFORM_BUFFER, 0, [ubo]

; --- set initial window title ---

	lea rcx, [titles]
	mov rax, [rcx]
	mov [kc_title], rax
	invoke glfwSetWindowTitle, [hWindow], [kc_title]

; --- render loop ---

.loop:
	; time: glfwGetTime returns double in xmm0
	invoke glfwGetTime
	cvtsd2ss xmm0, xmm0
	movd [ubo_data.time], xmm0

	; resolution from current framebuffer size
	mov eax, [fb_w]
	cvtsi2ss xmm0, eax
	movd [ubo_data.res_x], xmm0
	mov eax, [fb_h]
	cvtsi2ss xmm0, eax
	movd [ubo_data.res_y], xmm0

	; frame counter
	mov eax, [frame_ctr]
	mov [ubo_data.frame], eax
	inc dword [frame_ctr]

	; upload UBO
	invoke glBufferSubData, GL_UNIFORM_BUFFER, 0, 16, addr ubo_data

	; bind the current shader program
	mov eax, [current]
	lea rcx, [programs]
	mov eax, [rcx + rax*4]
	mov [tmp_prog], eax
	invoke glUseProgram, [tmp_prog]

	; clear to black
	invoke glClearColor,\
		float dword 0.0,\
		float dword 0.0,\
		float dword 0.0,\
		float dword 1.0
	invoke glClear, GL_COLOR_BUFFER_BIT

	; draw full-screen triangle (3 verts, vertex shader generates positions)
	invoke glDrawArrays, GL_TRIANGLES, 0, 3

	invoke glfwSwapBuffers, [hWindow]
	invoke glfwPollEvents
	invoke glfwWindowShouldClose, [hWindow]
	test eax, eax
	jz .loop

.term:	invoke glfwTerminate
.quit:	invoke ExitProcess, 0
	jmp $

;------------------------------ Imports ----------------------------------------
section '.idata' import data readable writeable
library	glfw3,'glfw3.dll',\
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
	glfwSetWindowShouldClose,'glfwSetWindowShouldClose',\
	glfwTerminate,'glfwTerminate',\
	glfwGetProcAddress,'glfwGetProcAddress',\
	glfwGetTime,'glfwGetTime',\
	glfwSetFramebufferSizeCallback,'glfwSetFramebufferSizeCallback',\
	glfwSetKeyCallback,'glfwSetKeyCallback',\
	glfwSetWindowTitle,'glfwSetWindowTitle',\
	glfwGetFramebufferSize,'glfwGetFramebufferSize'

import opengl32,\
	glClear,'glClear',\
	glClearColor,'glClearColor',\
	glViewport,'glViewport'
