; build with: ..\..\fasm2\fasm2.cmd -e 5 2_glfw_box.asm
;------------------------------------------------------------------------------
; fasm 64-bit / Windows / GLFW 3.x / OpenGL 3.3 core
; - Creates a window and context
; - Loads GL 3.x entry points via glfwGetProcAddress
; - Compiles shaders that do 3D rotation + perspective
; - Sets up VAO/VBO/EBO for an indexed cube
; - Enables depth test
; - Per-frame uTime and uAspect uniforms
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

;------------------------------ GL/GLFW consts --------------------------------
GL_COLOR_BUFFER_BIT	= 0x00004000
GL_DEPTH_BUFFER_BIT	= 0x00000100
GL_TRIANGLES		= 0x0004
GL_FLOAT		= 0x1406
GL_UNSIGNED_SHORT	= 0x1403
GL_ARRAY_BUFFER		= 0x8892
GL_ELEMENT_ARRAY_BUFFER	= 0x8893
GL_STATIC_DRAW		= 0x88E4
GL_VERTEX_SHADER	= 0x8B31
GL_FRAGMENT_SHADER	= 0x8B30
GL_COMPILE_STATUS	= 0x8B81
GL_LINK_STATUS		= 0x8B82
GL_DEPTH_TEST		= 0x0B71
GL_CULL_FACE		= 0x0B44
GL_BACK			= 0x0405
GL_CCW			= 0x0901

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
	glDrawArrays,\
	glDrawElements

	define CONTEXT_AWARE_FUNCTION_ENTRIES _
end iterate

;------------------------------ Data ------------------------------------------
section '.data' data readable writeable

vs_src db \
'#version 330 core',10,\
'layout(location=0) in vec3 aPos;',10,\
'layout(location=1) in vec3 aCol;',10,\
'out vec3 vCol;',10,\
'uniform float uTime;',10,\
'uniform float uAspect;',10,\
'mat4 persp(float fov, float a, float zn, float zf){',10,\
'	float f = 1.0/tan(fov*0.5);',10,\
'	return mat4(',10,\
'		vec4(f/a,0,0,0),',10,\
'		vec4(0,f,0,0),',10,\
'		vec4(0,0,(zf+zn)/(zn-zf),-1),',10,\
'		vec4(0,0,(2.0*zf*zn)/(zn-zf),0));',10,\
'}',10,\
'void main(){',10,\
'	float c=cos(uTime), s=sin(uTime);',10,\
'	mat3 Rx = mat3(1,0,0, 0,c,-s, 0,s,c);',10,\
'	mat3 Ry = mat3(c,0,s, 0,1,0, -s,0,c);',10,\
'	vec3 p = Ry*(Rx*aPos);',10,\
'	vec4 pos = vec4(p,1.0);',10,\
'	pos.z -= 3.0;',10,\
'	mat4 P = persp(radians(60.0), uAspect, 0.1, 10.0);',10,\
'	gl_Position = P * pos;',10,\
'	vCol = aCol;',10,\
'}',0

fs_src db \
'#version 330 core',10,\
'in vec3 vCol;',10,\
'out vec4 FragColor;',10,\
'void main(){ FragColor = vec4(vCol,1.0); }',0

GLOBSTR.here
align 4

; Cube vertices: 8 * (pos.xyz + col.rgb) = 8 * 6 floats
; side = 1 centered at origin
vertices:
	;     x     y     z	r    g    b
	dd  -0.5, -0.5,  0.5,  1.0, 0.2, 0.2	; 0
	dd   0.5, -0.5,  0.5,  0.2, 1.0, 0.2	; 1
	dd   0.5,  0.5,  0.5,  0.2, 0.2, 1.0	; 2
	dd  -0.5,  0.5,  0.5,  1.0, 1.0, 0.2	; 3
	dd  -0.5, -0.5, -0.5,  1.0, 0.2, 1.0	; 4
	dd   0.5, -0.5, -0.5,  0.2, 1.0, 1.0	; 5
	dd   0.5,  0.5, -0.5,  1.0, 0.6, 0.2	; 6
	dd  -0.5,  0.5, -0.5,  0.2, 0.6, 1.0	; 7

; Indices: 12 triangles -> 36 uint16
indices dw \
	0,1,2,	2,3,0,\	; front
	1,5,6,	6,2,1,\	; right
	7,6,5,	5,4,7,\	; back
	4,0,3,	3,7,4,\	; left
	4,5,1,	1,0,4,\	; bottom
	3,2,6,	6,7,3	; top

vs_id		dd ?
fs_id		dd ?
program		dd ?
vao		dd ?
vbo		dd ?
ebo		dd ?
uTimeLoc	dd ?
uAspectLoc	dd ?
fb_w		dd ?
fb_h		dd ?
tmpi		dd ?

align 8
p_vs_src	dq vs_src
p_fs_src	dq fs_src
hWindow		dq ? ; GLFWwindow*

irpv CAFE,CONTEXT_AWARE_FUNCTION_ENTRIES
	CAFE dq ?
end irpv

;------------------------------ Code ------------------------------------------
section '.text' code readable executable

FramebufferSizeCallback:
; RCX : GLFWwindow*
; EDX : width
; R8D : height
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

	invoke glfwCreateWindow, 512,512, 'fasm2 + glfw + cube', 0,0
	test rax, rax
	jz .term
	mov [hWindow], rax

	invoke glfwMakeContextCurrent, [hWindow]
	invoke glfwSwapInterval, 1

	invoke glViewport, 0,0, 512,512
	invoke glfwSetFramebufferSizeCallback, [hWindow],\
		addr FramebufferSizeCallback

; --- load GL entry points via glfwGetProcAddress ---

	irpv CAFE,CONTEXT_AWARE_FUNCTION_ENTRIES
		invoke glfwGetProcAddress, `CAFE
		mov [CAFE], rax
	end irpv

; --- pipeline: shaders -> program ---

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
	invoke glAttachShader,[program],[vs_id]
	invoke glAttachShader,[program],[fs_id]
	invoke glLinkProgram,[program]
	invoke glDeleteShader,[vs_id]
	invoke glDeleteShader,[fs_id]
	invoke glUseProgram,[program]

	invoke glGetUniformLocation,[program],'uTime'
	mov [uTimeLoc], eax
	invoke glGetUniformLocation,[program],'uAspect'
	mov [uAspectLoc], eax

; --- VAO / VBO / EBO ---

	invoke glGenVertexArrays,1,addr vao
	invoke glBindVertexArray,[vao]

	invoke glGenBuffers,1,addr vbo
	invoke glBindBuffer,GL_ARRAY_BUFFER,[vbo]
	; 8 verts * 6 floats * 4 = 192 bytes
	invoke glBufferData,GL_ARRAY_BUFFER,192,addr vertices,GL_STATIC_DRAW

	invoke glGenBuffers,1,addr ebo
	invoke glBindBuffer,GL_ELEMENT_ARRAY_BUFFER,[ebo]
	; 36 indices * 2 bytes = 72 bytes
	invoke glBufferData,GL_ELEMENT_ARRAY_BUFFER,72,addr indices,GL_STATIC_DRAW

	; layout(location=0) vec3 aPos
	invoke glVertexAttribPointer,0,3,GL_FLOAT,0,24,0
	invoke glEnableVertexAttribArray,0

	; layout(location=1) vec3 aCol
	invoke glVertexAttribPointer,1,3,GL_FLOAT,0,24,12
	invoke glEnableVertexAttribArray,1

	; depth test
	invoke glEnable,GL_DEPTH_TEST

	; back-face culling (performance optimization)
	invoke glEnable,GL_CULL_FACE
	invoke glCullFace,GL_BACK
	invoke glFrontFace,GL_CCW

.loop:	invoke glfwGetTime
	cvtsd2ss xmm1, xmm0
	invoke glUniform1f,[uTimeLoc],float xmm1

	; get fb size, update uAspect - keep the box looking boxy
	invoke glfwGetFramebufferSize,[hWindow],addr fb_w,addr fb_h
	mov eax, [fb_w]
	cvtsi2ss xmm1, eax
	mov eax, [fb_h]
	cvtsi2ss xmm0, eax
	divss xmm1, xmm0
	invoke glUniform1f,[uAspectLoc],float xmm1

	; clear color + depth
	invoke glClearColor,float dword 0.02,float dword 0.02,float dword 0.04,float dword 1.0
	invoke glClear, GL_COLOR_BUFFER_BIT or GL_DEPTH_BUFFER_BIT

	; draw indexed cube
	invoke glDrawElements, GL_TRIANGLES, 36, GL_UNSIGNED_SHORT, 0

	invoke glfwSwapBuffers,[hWindow]
	invoke glfwPollEvents
	invoke glfwWindowShouldClose,[hWindow]
	test eax, eax
	jz .loop

.term:	invoke glfwTerminate
.quit:	invoke ExitProcess,0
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
	glfwTerminate,'glfwTerminate',\
	glfwGetProcAddress,'glfwGetProcAddress',\
	glfwGetTime,'glfwGetTime',\
	glfwSetFramebufferSizeCallback,'glfwSetFramebufferSizeCallback',\
	glfwGetFramebufferSize,'glfwGetFramebufferSize'

import opengl32,\
	glClear,'glClear',\
	glClearColor,'glClearColor',\
	glViewport,'glViewport',\
	glEnable,'glEnable',\
	glCullFace,'glCullFace',\
	glFrontFace,'glFrontFace'
