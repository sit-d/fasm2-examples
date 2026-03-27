#version 450 core
void main() {
    // Full-screen cover triangle: three vertices, no VBO needed.
    // ID 0 -> (-1, -1),  ID 1 -> (3, -1),  ID 2 -> (-1, 3)
    float x = (gl_VertexID == 1) ? 3.0 : -1.0;
    float y = (gl_VertexID == 2) ? 3.0 : -1.0;
    gl_Position = vec4(x, y, 0.0, 1.0);
}
