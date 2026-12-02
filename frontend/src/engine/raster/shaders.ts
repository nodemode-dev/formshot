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
layout(location = 2) in vec2 aUv;
layout(location = 3) in vec4 aTangent;
uniform mat4 uViewProj;
uniform mat4 uModel;
uniform mat3 uNormalMat;
out vec3 vWorld;
out vec3 vNormal;
out vec2 vUv;
out vec4 vTangent;
void main() {
  vec4 w = uModel * vec4(aPos, 1.0);
  vWorld = w.xyz;
  vNormal = uNormalMat * aNormal;
  mat3 m = mat3(uModel);
  vUv = aUv;
  vTangent = vec4(m * aTangent.xyz, (aTangent.w < 0.0 ? -1.0 : 1.0) * (determinant(m) < 0.0 ? -1.0 : 1.0));
  gl_Position = uViewProj * w;
}`;

export const SURFACE_FS = `${HEAD}
in vec3 vWorld;
in vec3 vNormal;
in vec2 vUv;
in vec4 vTangent;
uniform vec3 uEye;
uniform vec3 uColor;
uniform float uMetal;
uniform float uRough;
uniform int uMode;
uniform vec3 uCamRight;
uniform vec3 uCamUp;
uniform vec3 uCamBack;
uniform int uMaps;
uniform int uHasTangent;
uniform int uTint;
uniform vec3 uEnvTint;
uniform sampler2D uBaseMap;
uniform sampler2D uRoughMap;
uniform sampler2D uMetalMap;
uniform sampler2D uNormalMap;
out vec4 outColor;
${TONE}
const vec3 KEY_DIR = vec3(-0.55, 0.75, 0.45);
const vec3 FILL_DIR = vec3(0.75, 0.35, 0.35);
const vec3 BACK_DIR = vec3(0.1, 0.45, -0.9);
const vec3 TOP_DIR = vec3(0.0, 1.0, 0.0);
const vec3 KEY_E = vec3(2.1, 2.05, 1.95);
const vec3 FILL_E = vec3(0.55, 0.58, 0.64);
const vec3 BACK_E = vec3(0.8);
const vec3 TOP_E = vec3(0.45);
vec3 gradient(vec3 d, float soft) {
  vec3 c = mix(vec3(0.035, 0.035, 0.04), vec3(0.2, 0.205, 0.215), smoothstep(-0.3 - soft * 0.4, 0.05 + soft * 0.3, d.y));
  return mix(c, vec3(0.34, 0.345, 0.36), smoothstep(0.15, 0.9 + soft * 0.3, d.y));
}
vec3 studioIrradiance(vec3 n) {
  vec3 c = gradient(n, 1.0) * 0.9 * uEnvTint;
  c += KEY_E * max(dot(n, normalize(KEY_DIR)), 0.0) * 0.32;
  c += FILL_E * max(dot(n, normalize(FILL_DIR)), 0.0) * 0.32;
  c += BACK_E * max(dot(n, normalize(BACK_DIR)), 0.0) * 0.32;
  c += TOP_E * max(dot(n, normalize(TOP_DIR)), 0.0) * 0.32;
  return c;
}
vec2 envBrdf(float nv, float rough) {
  vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
  vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
  vec4 r = rough * c0 + c1;
  float a004 = min(r.x * r.x, exp2(-9.28 * nv)) * r.x + r.y;
  return vec2(-1.04, 1.04) * a004 + r.zw;
}
float ggx(float nh, float a) {
  float a2 = a * a;
  float d = nh * nh * (a2 - 1.0) + 1.0;
  return a2 / (3.14159265 * d * d);
}
float smithVis(float nl, float nv, float a) {
  float a2 = a * a;
  float gv = nl * sqrt(nv * nv * (1.0 - a2) + a2);
  float gl = nv * sqrt(nl * nl * (1.0 - a2) + a2);
  return 0.5 / max(gv + gl, 1e-5);
}
vec3 lightGgx(vec3 n, vec3 v, vec3 dir, vec3 e, float w0, float rough, vec3 f0) {
  vec3 l = normalize(dir);
  float nl = dot(n, l);
  if (nl <= 0.0) return vec3(0.0);
  vec3 h = normalize(v + l);
  float nh = max(dot(n, h), 0.0), nv = clamp(dot(n, v), 1e-3, 1.0), vh = max(dot(v, h), 0.0);
  float a = sqrt(rough * rough * rough * rough + 0.5 * w0);
  vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
  return e * ggx(nh, a) * smithVis(nl, nv, a) * f * nl;
}
vec3 studioGgx(vec3 n, vec3 v, float rough, vec3 f0) {
  vec3 c = lightGgx(n, v, KEY_DIR, KEY_E, 0.02, rough, f0);
  c += lightGgx(n, v, FILL_DIR, FILL_E, 0.035, rough, f0);
  c += lightGgx(n, v, BACK_DIR, BACK_E, 0.025, rough, f0);
  c += lightGgx(n, v, TOP_DIR, TOP_E, 0.1, rough, f0);
  return c;
}
mat3 tangentFrame(vec3 n) {
  if (uHasTangent == 1) {
    vec3 t = vTangent.xyz - n * dot(n, vTangent.xyz);
    float l = length(t);
    if (l > 1e-8) { t /= l; return mat3(t, vTangent.w * cross(n, t), n); }
  }
  vec3 dp1 = dFdx(vWorld), dp2 = dFdy(vWorld);
  vec2 duv1 = dFdx(vUv), duv2 = dFdy(vUv);
  vec3 dp2perp = cross(dp2, n), dp1perp = cross(n, dp1);
  vec3 t = dp2perp * duv1.x + dp1perp * duv2.x;
  vec3 b = dp2perp * duv1.y + dp1perp * duv2.y;
  float m = max(dot(t, t), dot(b, b));
  if (!(m > 1e-30)) return mat3(vec3(0.0), vec3(0.0), n);
  float s = inversesqrt(m);
  return mat3(t * s, b * s, n);
}
void main() {
  vec3 n = normalize(vNormal);
  vec3 v = normalize(uEye - vWorld);
  if (!gl_FrontFacing) n = -n;
  vec3 base = toLinear(uColor);
  float metal = uMetal;
  float roughIn = uRough;
  if (uMode != 0 && uMaps == 1) {
    vec2 st = vec2(vUv.x, 1.0 - vUv.y);
    if (uTint == 0) base = texture(uBaseMap, st).rgb;
    roughIn = texture(uRoughMap, st).r;
    metal = texture(uMetalMap, st).r;
    vec3 tn = texture(uNormalMap, st).xyz * 2.0 - 1.0;
    vec3 bent = tangentFrame(n) * tn;
    if (dot(bent, bent) > 1e-12) n = normalize(bent);
  }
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
    float rough = clamp(roughIn, 0.03, 1.0);
    float nv = clamp(dot(n, v), 1e-3, 1.0);
    vec3 f0 = mix(vec3(0.04), base, metal);
    vec2 ab = envBrdf(nv, rough);
    vec3 fresnel = f0 * ab.x + ab.y;
    vec3 spec = gradient(reflect(-v, n), rough) * uEnvTint * fresnel + studioGgx(n, v, rough, f0);
    vec3 diff = studioIrradiance(n) * base * (1.0 - metal) * (1.0 - fresnel);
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
  uv.y = 1.0 - uv.y;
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
