#version 330 core
layout(location=0) in vec3 aPos;
layout(location=1) in vec3 aCol;
out vec3 vCol;

uniform float uTime, uAspect;
uniform ivec3 uDim;
uniform vec3  uSpacing;

mat4 persp(float fov,float a,float zn,float zf){
  float f = 1.0/tan(fov*0.3);
  return mat4(
    vec4(f/a,0,0,0),
    vec4(0,f,0,0),
    vec4(0,0,(zf+zn)/(zn-zf),-1),
    vec4(0,0,(2.0*zf*zn)/(zn-zf),0));
}

mat4 lookAt(vec3 eye, vec3 center, vec3 up){
  vec3 f = normalize(center - eye);
  vec3 s = normalize(cross(f, up));
  vec3 u = cross(s, f);
  return mat4(
    vec4( s.x,  u.x, -f.x, 0.0),
    vec4( s.y,  u.y, -f.y, 0.0),
    vec4( s.z,  u.z, -f.z, 0.0),
    vec4(-dot(s,eye), -dot(u,eye), dot(f,eye), 1.0));
}

void main(){
  // decode instance → grid centered at origin
  int nx=uDim.x, ny=uDim.y, nz=uDim.z;
  int id=gl_InstanceID;
  int x=id % nx;
  int y=(id / nx) % ny;
  int z=id / (nx*ny);
  vec3 base = (vec3(x,y,z) - 0.5*(vec3(uDim)-1.0)) * uSpacing;

  // local cube rotation
  float t=uTime*0.7 + float(id)*0.0009;
  float cx=cos(t), sx=sin(t);
  float cy=cos(t*1.3), sy=sin(t*1.3);
  mat3 Rx=mat3(1,0,0, 0,cx,-sx, 0,sx,cx);
  mat3 Ry=mat3(cy,0,sy, 0,1,0, -sy,0,cy);
  vec3 p = Ry*(Rx*aPos) + base;

  // orbit camera around scene bounds
  vec3 ext = 0.5*(vec3(uDim)-1.0) * uSpacing;   // half-extent
  float R = length(ext) * 2.4;                   // stand back
  float ang = uTime*0.35;
  vec3 eye = vec3(R*cos(ang), R*0.6, R*sin(ang));
  mat4 V = lookAt(eye, vec3(0.0), vec3(0.0,1.0,0.0));
  mat4 P = persp(radians(60.0), uAspect, 0.1, 200.0);

  gl_Position = P * V * vec4(p,1.0);
  vCol = aCol;
}
