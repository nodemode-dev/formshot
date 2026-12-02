const HEAD = '#version 300 es\nprecision highp float;\nprecision highp int;\n';

const TONE = `
vec3 toDisplay(vec3 c) {
  c = c / (1.0 + c * 0.18);
  c = clamp(c, 0.0, 1.0);
  return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
vec3 toLinear(vec3 c) {
  return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
`;

export const MESH_VS = `${HEAD}
layout(location = 0) in vec3 aPos;
layout(location = 1) in vec3 aNormal;
uniform mat4 uViewProj;
uniform mat4 uModel;
uniform mat3 uNormalMat;
out vec3 vWorld;
out vec3 vNormal;
void main() {
  vec4 w = uModel * vec4(aPos, 1.0);
  vWorld = w.xyz;
  vNormal = uNormalMat * aNormal;
  gl_Position = uViewProj * w;
}`;

export const SURFACE_FS = `${HEAD}
in vec3 vWorld;
in vec3 vNormal;
uniform vec3 uEye;
uniform vec3 uColor;
uniform float uMetal;
uniform float uRough;
uniform int uMode;
uniform vec3 uCamRight;
uniform vec3 uCamUp;
uniform vec3 uCamBack;
out vec4 outColor;
${TONE}
float lobe(vec3 d, vec3 l, float width, float rough) {
  float w = width + rough * rough * 1.6;
  return exp((dot(d, normalize(l)) - 1.0) / w);
}
vec3 studio(vec3 d, float rough) {
  float y = d.y;
  vec3 floorCol = vec3(0.045, 0.045, 0.05);
  vec3 horizon = vec3(0.32, 0.33, 0.35);
  vec3 sky = vec3(0.55, 0.56, 0.6);
  float soft = 0.25 + rough * 0.6;
  vec3 c = mix(floorCol, horizon, smoothstep(-0.25 - soft * 0.3, 0.05 + soft * 0.2, y));
  c = mix(c, sky, smoothstep(0.15, 0.9 + soft * 0.3, y));
  c += vec3(5.5, 5.4, 5.2) * lobe(d, vec3(-0.55, 0.75, 0.45), 0.018, rough);
  c += vec3(2.2, 2.3, 2.5) * lobe(d, vec3(0.75, 0.35, 0.35), 0.03, rough);
  c += vec3(2.6, 2.6, 2.6) * lobe(d, vec3(0.1, 0.45, -0.9), 0.02, rough);
  c += vec3(0.9) * lobe(d, vec3(0.0, 1.0, 0.0), 0.12, rough);
  return c;
}
vec2 envBrdf(float nv, float rough) {
  vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
  vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
  vec4 r = rough * c0 + c1;
  float a004 = min(r.x * r.x, exp2(-9.28 * nv)) * r.x + r.y;
  return vec2(-1.04, 1.04) * a004 + r.zw;
}
void main() {
  vec3 n = normalize(vNormal);
  vec3 v = normalize(uEye - vWorld);
  if (!gl_FrontFacing) n = -n;
  vec3 base = toLinear(uColor);
  vec3 col;
  if (uMode == 0) {
    vec3 key = normalize(-0.45 * uCamRight + 0.75 * uCamUp + 0.55 * uCamBack);
    vec3 fill = normalize(0.7 * uCamRight + 0.1 * uCamUp + 0.6 * uCamBack);
    float k = max(dot(n, key), 0.0);
    float f = max(dot(n, fill), 0.0);
    float hemi = 0.5 + 0.5 * n.y;
    float rim = pow(1.0 - max(dot(n, v), 0.0), 3.0);
    col = base * (0.95 * k + 0.28 * f + mix(0.12, 0.3, hemi)) + vec3(0.05) * rim;
  } else {
    float rough = clamp(uRough, 0.03, 1.0);
    float nv = clamp(dot(n, v), 1e-3, 1.0);
    vec3 f0 = mix(vec3(0.04), base, uMetal);
    vec2 ab = envBrdf(nv, rough);
    vec3 spec = studio(reflect(-v, n), rough) * (f0 * ab.x + ab.y);
    vec3 diff = studio(n, 1.0) * base * (1.0 - uMetal) * 0.75;
    col = diff + spec;
  }
  outColor = vec4(toDisplay(col), 1.0);
}`;

export const ID_FS = `${HEAD}
uniform vec4 uId;
out vec4 outColor;
void main() { outColor = uId; }`;

export const LINE_VS = `${HEAD}
layout(location = 0) in vec3 aPos;
uniform mat4 uViewProj;
uniform mat4 uModel;
void main() { gl_Position = uViewProj * uModel * vec4(aPos, 1.0); }`;

export const LINE_FS = `${HEAD}
uniform vec4 uColor;
out vec4 outColor;
void main() { outColor = vec4(uColor.rgb * uColor.a, uColor.a); }`;

export const SHADOW_VS = `${HEAD}
layout(location = 0) in vec3 aPos;
uniform mat4 uViewProj;
uniform mat4 uModel;
uniform float uGround;
uniform float uFade;
out float vLift;
void main() {
  vec4 w = uModel * vec4(aPos, 1.0);
  vLift = (w.y - uGround) / uFade;
  gl_Position = uViewProj * w;
}`;

export const SHADOW_FS = `${HEAD}
in float vLift;
out vec4 outColor;
void main() {
  float s = 1.0 - clamp(vLift, 0.0, 1.0);
  outColor = vec4(s * s, 0.0, 0.0, 1.0);
}`;

export const FULLSCREEN_VS = `${HEAD}
out vec2 vUv;
void main() {
  vec2 p = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2));
  vUv = p;
  gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}`;

export const BLUR_FS = `${HEAD}
in vec2 vUv;
uniform sampler2D uTex;
uniform vec2 uStep;
out vec4 outColor;
void main() {
  float w[5] = float[5](0.227, 0.1946, 0.1216, 0.054, 0.0162);
  float s = texture(uTex, vUv).r * w[0];
  for (int i = 1; i < 5; i++) {
    s += texture(uTex, vUv + uStep * float(i)).r * w[i];
    s += texture(uTex, vUv - uStep * float(i)).r * w[i];
  }
  outColor = vec4(s, 0.0, 0.0, 1.0);
}`;

export const GROUND_VS = `${HEAD}
layout(location = 0) in vec2 aXz;
uniform mat4 uViewProj;
uniform vec3 uCenter;
uniform float uRadius;
uniform float uGround;
out vec2 vLocal;
out vec3 vWorld;
void main() {
  vLocal = aXz;
  vec3 w = vec3(uCenter.x + aXz.x * uRadius, uGround, uCenter.z + aXz.y * uRadius);
  vWorld = w;
  gl_Position = uViewProj * vec4(w, 1.0);
}`;

export const GROUND_FS = `${HEAD}
in vec2 vLocal;
in vec3 vWorld;
uniform sampler2D uShadow;
uniform vec4 uShadowRect;
uniform vec3 uTint;
uniform float uStrength;
uniform float uHasShadow;
out vec4 outColor;
void main() {
  vec2 uv = (vWorld.xz - uShadowRect.xy) / uShadowRect.zw;
  float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
  float s = uHasShadow * inside * texture(uShadow, clamp(uv, 0.0, 1.0)).r;
  float edge = 1.0 - smoothstep(0.35, 1.0, length(vLocal));
  float a = clamp(s * uStrength, 0.0, 0.85) * edge;
  outColor = vec4(uTint * a, a);
}`;

export const OUTLINE_FS = `${HEAD}
in vec2 vUv;
uniform sampler2D uIds;
uniform vec2 uTexel;
uniform float uWidth;
uniform vec4 uColor;
out vec4 outColor;
float sel(vec2 uv) { return step(0.9, texture(uIds, uv).a); }
void main() {
  float here = sel(vUv);
  float near = 0.0;
  int r = int(ceil(uWidth));
  for (int y = -3; y <= 3; y++) {
    for (int x = -3; x <= 3; x++) {
      if (abs(x) > r || abs(y) > r) continue;
      if (float(x * x + y * y) > uWidth * uWidth + 0.5) continue;
      near = max(near, sel(vUv + vec2(float(x), float(y)) * uTexel));
    }
  }
  float edge = near * (1.0 - here);
  vec4 c = uColor * edge;
  outColor = vec4(c.rgb * c.a, c.a);
}`;
