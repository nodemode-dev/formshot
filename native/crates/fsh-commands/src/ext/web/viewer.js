(() => {
  'use strict';

  const D = window.FORMSHOT_DATA;
  const $ = (id) => document.getElementById(id);
  const ui = {
    stage: $('fs-stage'), canvas: $('fs-canvas'), pictures: $('fs-pictures'), picA: $('fs-picture-a'), picB: $('fs-picture-b'),
    note: $('fs-note'), reset: $('fs-reset'), sw: $('fs-switch'), show3d: $('fs-show-3d'), showPic: $('fs-show-picture'),
    current: $('fs-current'), options: $('fs-options'), message: $('fs-message'),
  };
  const setText = (el, t) => { if (el.textContent !== t) el.textContent = t; };
  const setAttr = (el, k, v) => { if (el.getAttribute(k) !== v) el.setAttribute(k, v); };
  const setHidden = (el, h) => { if (el.hidden !== h) el.hidden = h; };
  const setClass = (el, c, on) => { if (el.classList.contains(c) !== on) el.classList.toggle(c, on); };

  if (!D) {
    setText(ui.note, 'The page data is missing (data.js).');
    return;
  }

  const configs = D.configurations || [];
  const options = D.options || [];
  let current = Math.min(D.initial || 0, Math.max(configs.length - 1, 0));
  let view = D.mode === 'images' ? 'picture' : '3d';

  function b64(s) {
    const bin = atob(s);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }

  async function inflate(s) {
    const stream = new Blob([b64(s)]).stream().pipeThrough(new DecompressionStream('deflate'));
    return new Uint8Array(await new Response(stream).arrayBuffer());
  }

  function loadScript(src) {
    return new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = src;
      s.onload = resolve;
      s.onerror = () => reject(new Error(src + ' could not be read.'));
      document.head.appendChild(s);
    });
  }

  const f32 = new Float32Array(1);
  const u32 = new Uint32Array(f32.buffer);
  function half(v) {
    f32[0] = v;
    const x = u32[0];
    const s = (x >>> 16) & 0x8000;
    const e = ((x >>> 23) & 0xff) - 112;
    let m = x & 0x7fffff;
    if (e <= 0) {
      if (e < -10) return s;
      m = (m | 0x800000) >> (1 - e);
      return s | ((m + 0x1000) >> 13);
    }
    if (e >= 31) return s | 0x7bff;
    return s | Math.min((e << 10) + ((m + 0x1000) >> 13), 0x7bff);
  }

  function rgbeHalf(bytes, count) {
    const out = new Uint16Array(count * 4);
    for (let i = 0; i < count; i++) {
      const e = bytes[i * 4 + 3];
      const f = e === 0 ? 0 : Math.pow(2, e - 136);
      for (let c = 0; c < 3; c++) out[i * 4 + c] = e === 0 ? 0 : half((bytes[i * 4 + c] + 0.5) * f);
      out[i * 4 + 3] = 0x3c00;
    }
    return out;
  }

  const V = {
    sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]],
    add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]],
    mul: (a, k) => [a[0] * k, a[1] * k, a[2] * k],
    dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2],
    cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
    len: (a) => Math.hypot(a[0], a[1], a[2]),
    norm: (a) => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; },
  };

  const M = {
    mul(a, b) {
      const o = new Float32Array(16);
      for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) {
        let s = 0;
        for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k];
        o[c * 4 + r] = s;
      }
      return o;
    },
    trs(t, q, s) {
      const [x, y, z, w] = q;
      const o = new Float32Array(16);
      o[0] = (1 - 2 * (y * y + z * z)) * s[0]; o[1] = 2 * (x * y + z * w) * s[0]; o[2] = 2 * (x * z - y * w) * s[0];
      o[4] = 2 * (x * y - z * w) * s[1]; o[5] = (1 - 2 * (x * x + z * z)) * s[1]; o[6] = 2 * (y * z + x * w) * s[1];
      o[8] = 2 * (x * z + y * w) * s[2]; o[9] = 2 * (y * z - x * w) * s[2]; o[10] = (1 - 2 * (x * x + y * y)) * s[2];
      o[12] = t[0]; o[13] = t[1]; o[14] = t[2]; o[15] = 1;
      return o;
    },
    invert(m) {
      const inv = new Float32Array(16);
      const a = m;
      inv[0] = a[5] * a[10] * a[15] - a[5] * a[11] * a[14] - a[9] * a[6] * a[15] + a[9] * a[7] * a[14] + a[13] * a[6] * a[11] - a[13] * a[7] * a[10];
      inv[4] = -a[4] * a[10] * a[15] + a[4] * a[11] * a[14] + a[8] * a[6] * a[15] - a[8] * a[7] * a[14] - a[12] * a[6] * a[11] + a[12] * a[7] * a[10];
      inv[8] = a[4] * a[9] * a[15] - a[4] * a[11] * a[13] - a[8] * a[5] * a[15] + a[8] * a[7] * a[13] + a[12] * a[5] * a[11] - a[12] * a[7] * a[9];
      inv[12] = -a[4] * a[9] * a[14] + a[4] * a[10] * a[13] + a[8] * a[5] * a[14] - a[8] * a[6] * a[13] - a[12] * a[5] * a[10] + a[12] * a[6] * a[9];
      inv[1] = -a[1] * a[10] * a[15] + a[1] * a[11] * a[14] + a[9] * a[2] * a[15] - a[9] * a[3] * a[14] - a[13] * a[2] * a[11] + a[13] * a[3] * a[10];
      inv[5] = a[0] * a[10] * a[15] - a[0] * a[11] * a[14] - a[8] * a[2] * a[15] + a[8] * a[3] * a[14] + a[12] * a[2] * a[11] - a[12] * a[3] * a[10];
      inv[9] = -a[0] * a[9] * a[15] + a[0] * a[11] * a[13] + a[8] * a[1] * a[15] - a[8] * a[3] * a[13] - a[12] * a[1] * a[11] + a[12] * a[3] * a[9];
      inv[13] = a[0] * a[9] * a[14] - a[0] * a[10] * a[13] - a[8] * a[1] * a[14] + a[8] * a[2] * a[13] + a[12] * a[1] * a[10] - a[12] * a[2] * a[9];
      inv[2] = a[1] * a[6] * a[15] - a[1] * a[7] * a[14] - a[5] * a[2] * a[15] + a[5] * a[3] * a[14] + a[13] * a[2] * a[7] - a[13] * a[3] * a[6];
      inv[6] = -a[0] * a[6] * a[15] + a[0] * a[7] * a[14] + a[4] * a[2] * a[15] - a[4] * a[3] * a[14] - a[12] * a[2] * a[7] + a[12] * a[3] * a[6];
      inv[10] = a[0] * a[5] * a[15] - a[0] * a[7] * a[13] - a[4] * a[1] * a[15] + a[4] * a[3] * a[13] + a[12] * a[1] * a[7] - a[12] * a[3] * a[5];
      inv[14] = -a[0] * a[5] * a[14] + a[0] * a[6] * a[13] + a[4] * a[1] * a[14] - a[4] * a[2] * a[13] - a[12] * a[1] * a[6] + a[12] * a[2] * a[5];
      inv[3] = -a[1] * a[6] * a[11] + a[1] * a[7] * a[10] + a[5] * a[2] * a[11] - a[5] * a[3] * a[10] - a[9] * a[2] * a[7] + a[9] * a[3] * a[6];
      inv[7] = a[0] * a[6] * a[11] - a[0] * a[7] * a[10] - a[4] * a[2] * a[11] + a[4] * a[3] * a[10] + a[8] * a[2] * a[7] - a[8] * a[3] * a[6];
      inv[11] = -a[0] * a[5] * a[11] + a[0] * a[7] * a[9] + a[4] * a[1] * a[11] - a[4] * a[3] * a[9] - a[8] * a[1] * a[7] + a[8] * a[3] * a[5];
      inv[15] = a[0] * a[5] * a[10] - a[0] * a[6] * a[9] - a[4] * a[1] * a[10] + a[4] * a[2] * a[9] + a[8] * a[1] * a[6] - a[8] * a[2] * a[5];
      let det = a[0] * inv[0] + a[1] * inv[4] + a[2] * inv[8] + a[3] * inv[12];
      det = det ? 1 / det : 0;
      for (let i = 0; i < 16; i++) inv[i] *= det;
      return inv;
    },
    normal(m) {
      const i = M.invert(m);
      return new Float32Array([i[0], i[4], i[8], i[1], i[5], i[9], i[2], i[6], i[10]]);
    },
  };

  const optionIndex = new Map(options.map((o, i) => [o.id, i]));
  const chips = [];

  function nameOf(optId, choiceId) {
    const o = options[optionIndex.get(optId)];
    const c = o && o.choices.find((x) => x.id === choiceId);
    return [o ? o.name : optId, c ? c.name : choiceId];
  }

  function matches(sel, want) {
    for (const k of Object.keys(want)) if (sel[k] !== want[k]) return false;
    return true;
  }

  function findConfig(want) {
    return configs.findIndex((c) => matches(c.selection, want));
  }

  function ruleText(r) {
    const [on, onChoice] = nameOf(r.option, r.choice);
    const t = options[optionIndex.get(r.target)];
    const list = (r.choices || []).map((c) => nameOf(r.target, c)[1]).join(' or ');
    return 'When ' + on + ' is ' + onChoice + ', ' + (t ? t.name : r.target) + (r.kind === 'excludes' ? ' cannot be ' : ' must be ') + list + '.';
  }

  function buildOptions() {
    const frag = document.createDocumentFragment();
    options.forEach((o, oi) => {
      const set = document.createElement('div');
      set.className = 'fs-option';
      set.setAttribute('role', 'radiogroup');
      const label = document.createElement('p');
      label.className = 'fs-option-name';
      label.id = 'fs-option-' + oi;
      label.textContent = o.name;
      set.setAttribute('aria-labelledby', label.id);
      const row = document.createElement('div');
      row.className = 'fs-chips';
      const list = [];
      o.choices.forEach((c, ci) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'fs-chip';
        b.setAttribute('role', 'radio');
        b.setAttribute('aria-checked', 'false');
        b.tabIndex = -1;
        if (c.swatch) {
          const s = document.createElement('span');
          s.className = 'fs-swatch';
          s.style.background = c.swatch;
          b.appendChild(s);
        }
        b.appendChild(document.createTextNode(c.name));
        b.addEventListener('click', () => choose(o.id, c.id));
        b.addEventListener('keydown', (e) => {
          const step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
          if (!step) return;
          e.preventDefault();
          for (let k = 1; k <= o.choices.length; k++) {
            const j = (ci + step * k + o.choices.length * k) % o.choices.length;
            if (!list[j].disabled) {
              list[j].focus();
              choose(o.id, o.choices[j].id);
              return;
            }
          }
        });
        row.appendChild(b);
        list.push(b);
      });
      chips.push(list);
      set.appendChild(label);
      set.appendChild(row);
      frag.appendChild(set);
    });
    ui.options.appendChild(frag);
  }

  function updateOptions() {
    const sel = configs[current] ? configs[current].selection : {};
    options.forEach((o, oi) => {
      o.choices.forEach((c, ci) => {
        const b = chips[oi][ci];
        const on = sel[o.id] === c.id;
        const used = configs.some((x) => x.selection[o.id] === c.id);
        const direct = findConfig(Object.assign({}, sel, { [o.id]: c.id })) >= 0;
        setAttr(b, 'aria-checked', on ? 'true' : 'false');
        b.tabIndex = on ? 0 : -1;
        if (b.disabled !== !used) b.disabled = !used;
        setClass(b, 'fs-moves', used && !direct);
        let tip = '';
        if (!used) tip = 'No valid configuration uses this choice.';
        else if (!direct) {
          const why = (D.rules || []).filter((r) => (r.option === o.id && r.choice === c.id) || (r.target === o.id)).map(ruleText);
          tip = 'Choosing this changes other options to keep the rules.' + (why.length ? ' ' + why.join(' ') : '');
        }
        setAttr(b, 'title', tip);
      });
    });
    setText(ui.current, configs[current] ? configs[current].name : '');
  }

  function choose(optId, choiceId) {
    const sel = configs[current] ? configs[current].selection : {};
    if (sel[optId] === choiceId) return;
    let best = -1;
    let score = -1;
    configs.forEach((c, i) => {
      if (c.selection[optId] !== choiceId) return;
      let s = 0;
      for (const k of Object.keys(sel)) if (c.selection[k] === sel[k]) s++;
      if (s > score) {
        score = s;
        best = i;
      }
    });
    if (best < 0) return;
    const moved = Object.keys(sel).filter((k) => k !== optId && configs[best].selection[k] !== sel[k]);
    const chosen = nameOf(optId, choiceId)[1];
    const text = moved.map((k) => { const [o, c] = nameOf(k, configs[best].selection[k]); return o + ' to ' + c; }).join(', ');
    setText(ui.message, moved.length ? chosen + ' moved ' + text + ' to keep the rules.' : ' ');
    show(best);
  }

  function show(i) {
    current = i;
    updateOptions();
    if (viewer) viewer.configure(configs[i]);
    if (view === 'picture') showPicture(i);
  }

  let shownPic = ui.picA;
  let picToken = 0;
  const preloaded = [];

  function preloadPictures() {
    configs.forEach((c, i) => {
      if (!c.image) return;
      const im = new Image();
      im.decoding = 'async';
      im.src = c.image;
      preloaded[i] = im;
    });
  }

  async function showPicture(i) {
    const c = configs[i];
    if (!c || !c.image) return;
    const token = ++picToken;
    const back = shownPic === ui.picA ? ui.picB : ui.picA;
    if (back.getAttribute('src') !== c.image) back.src = c.image;
    back.alt = c.name;
    try {
      await back.decode();
    } catch (e) {
      if (token === picToken) setText(ui.note, 'This picture has not been rendered yet.');
      return;
    }
    if (token !== picToken) return;
    if (back !== shownPic) {
      back.classList.add('is-shown');
      shownPic.classList.remove('is-shown');
      shownPic = back;
    }
    setText(ui.note, '');
  }

  function setView(v) {
    view = v;
    setAttr(ui.show3d, 'aria-pressed', v === '3d' ? 'true' : 'false');
    setAttr(ui.showPic, 'aria-pressed', v === 'picture' ? 'true' : 'false');
    setHidden(ui.pictures, v !== 'picture');
    setClass(ui.reset, 'is-off', v !== '3d');
    if (ui.reset.disabled !== (v !== '3d')) ui.reset.disabled = v !== '3d';
    if (v === 'picture') showPicture(current);
    else if (viewer) {
      setText(ui.note, '');
      viewer.request();
    }
  }

  let viewer = null;

  const VS = `#version 300 es
layout(location=0) in vec3 a_pos;
layout(location=1) in vec3 a_nrm;
layout(location=2) in vec2 a_uv0;
layout(location=3) in vec2 a_uv1;
layout(location=4) in vec4 a_tan;
layout(location=5) in vec4 a_col;
uniform mat4 u_model;
uniform mat3 u_nmat;
uniform mat4 u_vp;
out vec3 v_pos; out vec3 v_nrm; out vec2 v_uv0; out vec2 v_uv1; out vec4 v_tan; out vec4 v_col;
void main() {
  vec4 w = u_model * vec4(a_pos, 1.0);
  v_pos = w.xyz; v_nrm = u_nmat * a_nrm; v_uv0 = a_uv0; v_uv1 = a_uv1; v_col = a_col;
  v_tan = vec4(mat3(u_model) * a_tan.xyz, a_tan.w);
  gl_Position = u_vp * w;
}`;

  const COMMON = `#version 300 es
precision highp float; precision highp int; precision highp sampler2DArray; precision highp sampler3D;
const float PI = 3.14159265;
uniform sampler3D u_lut;
uniform float u_exposure;
uniform vec3 u_lutRange;
vec3 display(vec3 c) {
  vec3 x = max(c * u_exposure, vec3(1.0e-10));
  vec3 t = clamp((log2(x / 0.18) - u_lutRange.x) / (u_lutRange.y - u_lutRange.x), 0.0, 1.0);
  return texture(u_lut, (t * (u_lutRange.z - 1.0) + 0.5) / u_lutRange.z).rgb;
}
vec2 equirect(vec3 d) { return vec2(0.5 + atan(d.x, -d.z) / (2.0 * PI), acos(clamp(d.y, -1.0, 1.0)) / PI); }
`;

  const BG_FS = COMMON + `
in vec2 v_ndc;
uniform mat4 u_inv;
uniform int u_mode;
uniform vec3 u_colour;
uniform sampler2D u_back;
uniform sampler2D u_shadow;
uniform int u_hasShadow;
uniform vec4 u_rect;
uniform float u_height;
out vec4 o;
void main() {
  vec4 a = u_inv * vec4(v_ndc, -1.0, 1.0);
  vec4 b = u_inv * vec4(v_ndc, 1.0, 1.0);
  vec3 p0 = a.xyz / a.w;
  vec3 d = normalize(b.xyz / b.w - p0);
  vec3 L = u_mode == 0 ? texture(u_back, equirect(d)).rgb : u_colour;
  float s = 1.0;
  if (u_hasShadow == 1 && d.y < -1.0e-5) {
    float t = (u_height - p0.y) / d.y;
    if (t > 0.0) {
      vec3 p = p0 + d * t;
      vec2 uv = (p.xz - u_rect.xy) / (u_rect.zw - u_rect.xy);
      if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) s = texture(u_shadow, uv).r;
    }
  }
  if (u_mode == 2) o = vec4(0.0, 0.0, 0.0, 1.0 - s);
  else o = vec4(display(L * s), 1.0);
}`;

  const BG_VS = `#version 300 es
out vec2 v_ndc;
void main() {
  vec2 p = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2)) * 2.0 - 1.0;
  v_ndc = p;
  gl_Position = vec4(p, 0.9999, 1.0);
}`;

  const PBR_FS = COMMON + `
in vec3 v_pos; in vec3 v_nrm; in vec2 v_uv0; in vec2 v_uv1; in vec4 v_tan; in vec4 v_col;
uniform vec3 u_cam;
uniform int u_flags;
uniform int u_maps;
uniform vec4 u_xf[10];
uniform vec3 u_xo[10];
uniform vec4 u_base;
uniform vec4 u_mr;
uniform vec4 u_spec;
uniform vec3 u_specColour;
uniform vec4 u_coat;
uniform vec3 u_sheen;
uniform vec4 u_att;
uniform vec4 u_emit;
uniform int u_pass;
uniform vec3 u_sh[9];
uniform int u_lampCount;
uniform vec4 u_lampP[48];
uniform vec4 u_lampN[48];
uniform vec4 u_lampC[48];
uniform sampler2DArray u_env;
uniform float u_levels;
uniform sampler2D u_brdf;
uniform sampler2D u_m0; uniform sampler2D u_m1; uniform sampler2D u_m2; uniform sampler2D u_m3; uniform sampler2D u_m4;
uniform sampler2D u_m5; uniform sampler2D u_m6; uniform sampler2D u_m7; uniform sampler2D u_m8; uniform sampler2D u_m9;
out vec4 o;
bool has(int k) { return (u_maps & (1 << k)) != 0; }
vec2 tuv(int k) {
  vec3 x = u_xo[k]; vec4 m = u_xf[k];
  vec2 uv = x.z > 0.5 ? v_uv1 : v_uv0;
  return vec2(m.x * uv.x + m.y * uv.y, m.z * uv.x + m.w * uv.y) + x.xy;
}
vec3 envSpec(vec3 d, float r) {
  vec2 uv = equirect(d);
  float l = clamp(r, 0.0, 1.0) * (u_levels - 1.0);
  float a = floor(l);
  vec3 x = texture(u_env, vec3(uv, a)).rgb;
  vec3 y = texture(u_env, vec3(uv, min(a + 1.0, u_levels - 1.0))).rgb;
  return mix(x, y, l - a);
}
vec3 irradiance(vec3 n) {
  vec3 c = u_sh[0] * 0.282095 + u_sh[1] * (0.488603 * n.y) + u_sh[2] * (0.488603 * n.z) + u_sh[3] * (0.488603 * n.x)
    + u_sh[4] * (1.092548 * n.x * n.y) + u_sh[5] * (1.092548 * n.y * n.z) + u_sh[6] * (0.315392 * (3.0 * n.z * n.z - 1.0))
    + u_sh[7] * (1.092548 * n.x * n.z) + u_sh[8] * (0.546274 * (n.x * n.x - n.y * n.y));
  return max(c, vec3(0.0));
}
vec3 lampIrradiance(vec3 p, vec3 n) {
  vec3 e = vec3(0.0);
  for (int i = 0; i < 48; i++) {
    if (i >= u_lampCount) break;
    vec4 P = u_lampP[i], D = u_lampN[i], C = u_lampC[i];
    if (P.w > 1.5) { e += C.rgb * max(dot(n, P.xyz), 0.0); continue; }
    vec3 d = P.xyz - p;
    float d2 = max(dot(d, d), 1.0e-8);
    vec3 l = d * inversesqrt(d2);
    float cp = max(dot(n, l), 0.0);
    if (P.w < 0.5) {
      float cl = -dot(D.xyz, l);
      cl = D.w > 0.5 ? abs(cl) : max(cl, 0.0);
      e += C.rgb * C.w * cl * cp / (d2 + C.w * 0.3);
    } else {
      float s = dot(D.xyz, D.xyz) > 0.5 ? smoothstep(D.w, C.w, dot(D.xyz, -l)) : 1.0;
      e += C.rgb * cp * s / d2;
    }
  }
  return e;
}
vec2 brdf(float nv, float r) { return texture(u_brdf, (vec2(nv, r) * 31.0 + 0.5) / 32.0).rg; }
float maxc(vec3 c) { return max(c.r, max(c.g, c.b)); }
void main() {
  vec3 V = normalize(u_cam - v_pos);
  vec3 dpx = dFdx(v_pos), dpy = dFdy(v_pos);
  vec3 ng = normalize(cross(dpx, dpy));
  if (dot(ng, V) < 0.0) ng = -ng;
  vec3 N = (u_flags & 1) != 0 ? normalize(v_nrm) : ng;
  if ((u_flags & 1) != 0 && !gl_FrontFacing) N = -N;
  vec2 nuv = tuv(2);
  vec2 duvx = dFdx(nuv), duvy = dFdy(nuv);
  vec4 base = u_base;
  if ((u_flags & 4) != 0) base *= v_col;
  if (has(0)) base *= texture(u_m0, tuv(0));
  if (abs(u_spec.w - 2.0) < 0.5 && base.a < u_coat.w) discard;
  float metallic = u_mr.x, rough = u_mr.y;
  if (has(1)) { vec4 t = texture(u_m1, tuv(1)); rough *= t.g; metallic *= t.b; }
  if (has(2)) {
    vec3 t = texture(u_m2, nuv).xyz * 2.0 - 1.0;
    t.xy *= u_mr.z;
    mat3 tbn;
    if ((u_flags & 2) != 0) {
      vec3 T = normalize(v_tan.xyz - N * dot(N, v_tan.xyz));
      tbn = mat3(T, cross(N, T) * v_tan.w, N);
    } else {
      vec3 p2 = cross(dpy, N), p1 = cross(N, dpx);
      vec3 T = p2 * duvx.x + p1 * duvy.x;
      vec3 B = p2 * duvx.y + p1 * duvy.y;
      float k = inversesqrt(max(max(dot(T, T), dot(B, B)), 1.0e-20));
      tbn = mat3(T * k, B * k, N);
    }
    N = normalize(tbn * t);
  }
  float ao = has(3) ? 1.0 + u_mr.w * (texture(u_m3, tuv(3)).r - 1.0) : 1.0;
  rough = clamp(rough, 0.02, 1.0);
  float nv = clamp(dot(N, V), 1.0e-4, 1.0);
  vec3 R = reflect(-V, N);
  float ior = u_spec.x;
  vec3 f0d = min(vec3(pow((ior - 1.0) / (ior + 1.0), 2.0)) * u_specColour, vec3(1.0)) * u_spec.y;
  vec2 ab = brdf(nv, rough);
  vec3 dielF = f0d * ab.x + u_spec.y * ab.y;
  vec3 metF = base.rgb * ab.x + ab.y;
  vec3 spec = envSpec(R, rough) * mix(dielF, metF, metallic);
  float trans = u_spec.z;
  if (has(5)) trans *= texture(u_m5, tuv(5)).r;
  vec3 body = base.rgb * (irradiance(N) + lampIrradiance(v_pos, N) / PI);
  vec3 sheenCol = u_sheen;
  if (has(8)) sheenCol *= texture(u_m8, tuv(8)).rgb;
  float sheenR = u_coat.z;
  if (has(9)) sheenR *= texture(u_m9, tuv(9)).a;
  float sheenE = maxc(sheenCol) > 0.0 ? mix(0.18, 0.55, pow(1.0 - nv, 2.0)) * mix(1.0, 0.75, sheenR) : 0.0;
  vec3 sheenL = sheenCol * sheenE * mix(irradiance(N), envSpec(N, 1.0), 0.5) * 1.6;
  float thin = trans * (1.0 - metallic);
  vec3 c = (1.0 - metallic) * (1.0 - maxc(dielF)) * (1.0 - maxc(sheenCol) * sheenE) * body * ao * (1.0 - thin) + spec * mix(1.0, ao, 0.5) + sheenL * ao;
  float coat = u_coat.x;
  if (has(6)) coat *= texture(u_m6, tuv(6)).r;
  if (coat > 0.0) {
    float cr = u_coat.y;
    if (has(7)) cr *= texture(u_m7, tuv(7)).g;
    cr = clamp(cr, 0.02, 1.0);
    vec3 Nc = (u_flags & 1) != 0 ? normalize(v_nrm) * (gl_FrontFacing ? 1.0 : -1.0) : ng;
    float ncv = clamp(dot(Nc, V), 1.0e-4, 1.0);
    vec2 cab = brdf(ncv, cr);
    float fc = 0.04 * cab.x + cab.y;
    c = c * (1.0 - coat * fc) + coat * envSpec(reflect(-V, Nc), cr) * fc;
  }
  vec3 em = u_emit.rgb;
  if (has(4)) em *= texture(u_m4, tuv(4)).rgb;
  c += em;
  if (u_pass > 0) {
    vec3 absorb = vec3(1.0);
    if (u_att.w > 0.0 && u_emit.w < 1.0e30) absorb = pow(max(u_att.rgb, vec3(1.0e-4)), vec3(u_att.w / u_emit.w));
    vec3 through = base.rgb * absorb * (1.0 - maxc(dielF)) * thin;
    vec3 behind = envSpec(-V, rough);
    vec3 seen = display(behind * through);
    if (u_pass == 1) o = vec4(clamp(seen / max(display(behind), vec3(1.0e-3)), 0.0, 1.0), 1.0);
    else o = vec4(max(display(behind * through + c) - seen, vec3(0.0)), 1.0);
    return;
  }
  vec3 shown = display(c);
  if (u_spec.w > 2.5) o = vec4(shown * base.a, base.a);
  else o = vec4(shown, 1.0);
}`;

  function makeViewer() {
    const gl = ui.canvas.getContext('webgl2', { antialias: true, alpha: true, premultipliedAlpha: true });
    if (!gl) throw new Error('This browser cannot show the 3D view (WebGL 2 is not available).');
    const S = window.FORMSHOT_SCENE;
    const MODELS = window.FORMSHOT_MODELS || [];
    if (!S) throw new Error('The light data is missing (scene.js).');

    function shader(type, src) {
      const s = gl.createShader(type);
      gl.shaderSource(s, src);
      gl.compileShader(s);
      if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error('Shader: ' + gl.getShaderInfoLog(s));
      return s;
    }
    function program(vs, fs) {
      const p = gl.createProgram();
      gl.attachShader(p, shader(gl.VERTEX_SHADER, vs));
      gl.attachShader(p, shader(gl.FRAGMENT_SHADER, fs));
      gl.linkProgram(p);
      if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error('Program: ' + gl.getProgramInfoLog(p));
      const u = {};
      const n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS);
      for (let i = 0; i < n; i++) {
        const info = gl.getActiveUniform(p, i);
        const name = info.name.replace(/\[0\]$/, '');
        u[name] = gl.getUniformLocation(p, info.name);
      }
      return { p, u };
    }
    const bg = program(BG_VS, BG_FS);
    const pbr = program(VS, PBR_FS);
    const bgVao = gl.createVertexArray();

    function tex2d(w, h, internal, format, type, data, filter, wrap) {
      const t = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, t);
      gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
      gl.texImage2D(gl.TEXTURE_2D, 0, internal, w, h, 0, format, type, data);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, filter);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, filter);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, wrap[0]);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, wrap[1]);
      return t;
    }
    const white = tex2d(1, 1, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255]), gl.NEAREST, [gl.REPEAT, gl.REPEAT]);

    function brdfTable() {
      const n = 32, count = 128, out = new Uint16Array(n * n * 2);
      const rad = (i) => {
        i = ((i << 16) | (i >>> 16)) >>> 0;
        i = (((i & 0x55555555) << 1) | ((i & 0xaaaaaaaa) >>> 1)) >>> 0;
        i = (((i & 0x33333333) << 2) | ((i & 0xcccccccc) >>> 2)) >>> 0;
        i = (((i & 0x0f0f0f0f) << 4) | ((i & 0xf0f0f0f0) >>> 4)) >>> 0;
        i = (((i & 0x00ff00ff) << 8) | ((i & 0xff00ff00) >>> 8)) >>> 0;
        return i / 4294967296;
      };
      for (let j = 0; j < n; j++) {
        const r = Math.max(j / (n - 1), 0.02), a = r * r, k = a / 2;
        for (let i = 0; i < n; i++) {
          const nv = Math.max(i / (n - 1), 1e-4);
          const v = [Math.sqrt(1 - nv * nv), 0, nv];
          let A = 0, B = 0;
          for (let s = 0; s < count; s++) {
            const u1 = s / count, u2 = rad(s);
            const ch = Math.sqrt((1 - u2) / (1 + (a * a - 1) * u2)), sh = Math.sqrt(1 - ch * ch), ph = 2 * Math.PI * u1;
            const h = [sh * Math.cos(ph), sh * Math.sin(ph), ch];
            const vh = V.dot(v, h);
            const l = V.sub(V.mul(h, 2 * vh), v);
            if (l[2] <= 0) continue;
            const g = (nv / (nv * (1 - k) + k)) * (l[2] / (l[2] * (1 - k) + k));
            const gv = (g * vh) / (h[2] * nv);
            const fc = Math.pow(1 - vh, 5);
            A += (1 - fc) * gv;
            B += fc * gv;
          }
          out[(j * n + i) * 2] = half(A / count);
          out[(j * n + i) * 2 + 1] = half(B / count);
        }
      }
      return tex2d(n, n, gl.RG16F, gl.RG, gl.HALF_FLOAT, out, gl.LINEAR, [gl.CLAMP_TO_EDGE, gl.CLAMP_TO_EDGE]);
    }

    const state = { ready: false, items: [], models: [], model: -1, variant: null, hidden: new Set(), shadow: null, dirty: true };
    const lampList = (D.lamps || []).slice(0, 48);
    const lamps = { count: lampList.length, p: new Float32Array(lampList.flatMap((l) => l[0])), n: new Float32Array(lampList.flatMap((l) => l[1])), c: new Float32Array(lampList.flatMap((l) => l[2])) };
    const res = {};

    async function upload() {
      const sp = S.specular;
      const spec = rgbeHalf(await inflate(sp.data), sp.width * sp.height * sp.levels);
      res.env = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D_ARRAY, res.env);
      gl.texImage3D(gl.TEXTURE_2D_ARRAY, 0, gl.RGBA16F, sp.width, sp.height, sp.levels, 0, gl.RGBA, gl.HALF_FLOAT, spec);
      gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_WRAP_S, gl.REPEAT);
      gl.texParameteri(gl.TEXTURE_2D_ARRAY, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      res.levels = sp.levels;
      if (S.background) {
        const b = S.background;
        res.back = tex2d(b.width, b.height, gl.RGBA16F, gl.RGBA, gl.HALF_FLOAT, rgbeHalf(await inflate(b.data), b.width * b.height), gl.LINEAR, [gl.REPEAT, gl.CLAMP_TO_EDGE]);
      }
      const lut = S.lut;
      res.lut = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_3D, res.lut);
      gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
      gl.texImage3D(gl.TEXTURE_3D, 0, gl.RGB8, lut.size, lut.size, lut.size, 0, gl.RGB, gl.UNSIGNED_BYTE, await inflate(lut.data));
      gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_3D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      for (const w of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T, gl.TEXTURE_WRAP_R]) gl.texParameteri(gl.TEXTURE_3D, w, gl.CLAMP_TO_EDGE);
      res.shadows = [];
      for (const s of S.shadows || []) {
        res.shadows.push({ s, t: tex2d(s.size, s.size, gl.R8, gl.RED, gl.UNSIGNED_BYTE, await inflate(s.data), gl.LINEAR, [gl.CLAMP_TO_EDGE, gl.CLAMP_TO_EDGE]) });
      }
      res.brdf = brdfTable();
    }

    function parseGlb(bytes) {
      const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
      if (bytes.byteLength < 12 || dv.getUint32(0, true) !== 0x46546c67) throw new Error('The product file is not a GLB.');
      let off = 12, json = null, bin = new Uint8Array(0);
      while (off + 8 <= bytes.byteLength) {
        const len = dv.getUint32(off, true), type = dv.getUint32(off + 4, true);
        const chunk = bytes.subarray(off + 8, off + 8 + len);
        if (type === 0x4e4f534a) json = JSON.parse(new TextDecoder().decode(chunk));
        else if (type === 0x004e4942) bin = chunk;
        off += 8 + len;
      }
      if (!json) throw new Error('The product file has no scene.');
      return { json, bin, textures: new Map() };
    }

    const SIZES = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };
    const TYPES = { 5120: Int8Array, 5121: Uint8Array, 5122: Int16Array, 5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array };

    function accessor(g, i) {
      const a = g.json.accessors[i];
      const n = SIZES[a.type], T = TYPES[a.componentType];
      const out = new T(a.count * n);
      if (a.bufferView !== undefined) {
        const bv = g.json.bufferViews[a.bufferView];
        const start = g.bin.byteOffset + (bv.byteOffset || 0) + (a.byteOffset || 0);
        const es = T.BYTES_PER_ELEMENT, stride = bv.byteStride || es * n;
        if (stride === es * n && start % es === 0) out.set(new T(g.bin.buffer, start, a.count * n));
        else {
          const src = new Uint8Array(g.bin.buffer);
          const tmp = new Uint8Array(es * n);
          const view = new T(tmp.buffer);
          for (let k = 0; k < a.count; k++) {
            tmp.set(src.subarray(start + k * stride, start + k * stride + es * n));
            out.set(view, k * n);
          }
        }
      }
      return { data: out, n, type: a.componentType, norm: !!a.normalized };
    }

    function texture(g, info, srgb) {
      if (!info || g.json.textures === undefined) return null;
      const td = g.json.textures[info.index];
      if (!td || td.source === undefined) return null;
      const key = info.index + (srgb ? 's' : 'l');
      let t = g.textures.get(key);
      if (!t) {
        t = gl.createTexture();
        gl.bindTexture(gl.TEXTURE_2D, t);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255]));
        g.textures.set(key, t);
        const img = g.json.images[td.source];
        const smp = (g.json.samplers || [])[td.sampler] || {};
        const bv = g.json.bufferViews[img.bufferView];
        const blob = new Blob([g.bin.subarray(bv.byteOffset || 0, (bv.byteOffset || 0) + bv.byteLength)], { type: img.mimeType || 'image/png' });
        const url = URL.createObjectURL(blob);
        const el = new Image();
        el.onload = () => {
          gl.bindTexture(gl.TEXTURE_2D, t);
          gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE);
          gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false);
          gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, false);
          gl.texImage2D(gl.TEXTURE_2D, 0, srgb ? gl.SRGB8_ALPHA8 : gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, el);
          gl.generateMipmap(gl.TEXTURE_2D);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, smp.minFilter === 9728 || smp.minFilter === 9729 ? smp.minFilter : gl.LINEAR_MIPMAP_LINEAR);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, smp.magFilter || gl.LINEAR);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, smp.wrapS || gl.REPEAT);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, smp.wrapT || gl.REPEAT);
          URL.revokeObjectURL(url);
          request();
        };
        el.onerror = () => URL.revokeObjectURL(url);
        el.src = url;
      }
      return t;
    }

    function map(g, info, srgb) {
      const t = texture(g, info, srgb);
      if (!t) return null;
      const x = (info.extensions && info.extensions.KHR_texture_transform) || {};
      const o = x.offset || [0, 0], s = x.scale || [1, 1], r = x.rotation || 0;
      const c = Math.cos(r), n = Math.sin(r);
      const set = x.texCoord !== undefined ? x.texCoord : info.texCoord || 0;
      return { t, xf: [c * s[0], n * s[1], -n * s[0], c * s[1]], xo: [o[0], o[1], set > 0 ? 1 : 0] };
    }

    function material(g, m) {
      m = m || {};
      const p = m.pbrMetallicRoughness || {};
      const x = m.extensions || {};
      const sp = x.KHR_materials_specular || {}, tr = x.KHR_materials_transmission || {}, vol = x.KHR_materials_volume || {};
      const cc = x.KHR_materials_clearcoat || {}, sh = x.KHR_materials_sheen || {};
      const alpha = m.alphaMode === 'MASK' ? 2 : m.alphaMode === 'BLEND' ? 3 : 0;
      const transmission = tr.transmissionFactor || 0;
      return {
        base: p.baseColorFactor || [1, 1, 1, 1],
        mr: [p.metallicFactor !== undefined ? p.metallicFactor : 1, p.roughnessFactor !== undefined ? p.roughnessFactor : 1, m.normalTexture && m.normalTexture.scale !== undefined ? m.normalTexture.scale : 1, m.occlusionTexture && m.occlusionTexture.strength !== undefined ? m.occlusionTexture.strength : 1],
        spec: [x.KHR_materials_ior ? x.KHR_materials_ior.ior : 1.5, sp.specularFactor !== undefined ? sp.specularFactor : 1, transmission, alpha],
        specColour: sp.specularColorFactor || [1, 1, 1],
        coat: [cc.clearcoatFactor || 0, cc.clearcoatRoughnessFactor || 0, sh.sheenRoughnessFactor || 0, m.alphaCutoff !== undefined ? m.alphaCutoff : 0.5],
        sheen: sh.sheenColorFactor || [0, 0, 0],
        att: [...(vol.attenuationColor || [1, 1, 1]), vol.thicknessFactor || 0],
        emit: [...(m.emissiveFactor || [0, 0, 0]).map((v) => v * (x.KHR_materials_emissive_strength ? x.KHR_materials_emissive_strength.emissiveStrength : 1)), vol.attenuationDistance || 1e31],
        double: !!m.doubleSided,
        blend: alpha === 3,
        thin: transmission > 0,
        maps: [
          map(g, p.baseColorTexture, true), map(g, p.metallicRoughnessTexture, false), map(g, m.normalTexture, false),
          map(g, m.occlusionTexture, false), map(g, m.emissiveTexture, true), map(g, tr.transmissionTexture, false),
          map(g, cc.clearcoatTexture, false), map(g, cc.clearcoatRoughnessTexture, false),
          map(g, sh.sheenColorTexture, true), map(g, sh.sheenRoughnessTexture, false),
        ],
      };
    }

    function buildModel(index) {
      const g = parseGlb(b64(MODELS[index]));
      const j = g.json;
      const materials = (j.materials || []).map((m) => material(g, m));
      const fallback = material(g, null);
      const meshes = (j.meshes || []).map((mesh) => mesh.primitives.filter((pr) => pr.mode === undefined || pr.mode === 4).map((pr) => {
        const vao = gl.createVertexArray();
        gl.bindVertexArray(vao);
        let flags = 0;
        const attr = (name, loc) => {
          if (pr.attributes[name] === undefined) return false;
          const a = accessor(g, pr.attributes[name]);
          const b = gl.createBuffer();
          gl.bindBuffer(gl.ARRAY_BUFFER, b);
          gl.bufferData(gl.ARRAY_BUFFER, a.data, gl.STATIC_DRAW);
          gl.enableVertexAttribArray(loc);
          gl.vertexAttribPointer(loc, a.n, a.type, a.norm || a.type !== 5126 && name === 'COLOR_0', 0, 0);
          return a;
        };
        const pos = attr('POSITION', 0);
        if (attr('NORMAL', 1)) flags |= 1;
        attr('TEXCOORD_0', 2);
        attr('TEXCOORD_1', 3);
        if (attr('TANGENT', 4)) flags |= 2;
        if (attr('COLOR_0', 5)) flags |= 4;
        let count = pos ? pos.data.length / 3 : 0, itype = 0;
        if (pr.indices !== undefined) {
          const ix = accessor(g, pr.indices);
          const b = gl.createBuffer();
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, b);
          gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, ix.data, gl.STATIC_DRAW);
          count = ix.data.length;
          itype = ix.type;
        }
        gl.bindVertexArray(null);
        const ext = (pr.extensions && pr.extensions.KHR_materials_variants) || {};
        const variants = new Map();
        for (const mp of ext.mappings || []) for (const v of mp.variants || []) variants.set(v, mp.material);
        return { vao, count, itype, flags, material: pr.material, variants };
      }));
      const nodes = j.nodes || [];
      const parent = new Array(nodes.length).fill(-1);
      nodes.forEach((n, i) => (n.children || []).forEach((c) => { parent[c] = i; }));
      const world = new Array(nodes.length);
      const local = (n) => n.matrix ? new Float32Array(n.matrix) : M.trs(n.translation || [0, 0, 0], n.rotation || [0, 0, 0, 1], n.scale || [1, 1, 1]);
      const walk = (i, m) => {
        world[i] = m ? M.mul(m, local(nodes[i])) : local(nodes[i]);
        (nodes[i].children || []).forEach((c) => walk(c, world[i]));
      };
      const scene = (j.scenes || [])[j.scene || 0];
      const roots = scene ? scene.nodes : nodes.map((_, i) => i).filter((i) => parent[i] < 0);
      roots.forEach((r) => walk(r, null));
      const items = [];
      nodes.forEach((n, i) => {
        if (n.mesh === undefined || !world[i]) return;
        for (const prim of meshes[n.mesh]) items.push({ node: i, world: world[i], nmat: M.normal(world[i]), prim, centre: [world[i][12], world[i][13], world[i][14]] });
      });
      return { g, items, materials, fallback, parent };
    }

    function shown(model, node) {
      for (let i = node; i >= 0; i = model.parent[i]) if (state.hidden.has(i)) return false;
      return true;
    }

    const cam = { target: [0, 0, 0], yaw: 0, pitch: 0, dist: 1, zoom: 1, home: null };
    const C = D.camera || { position: [0, 0, 3], forward: [0, 0, -1], up: [0, 1, 0], tan_x: 0.4, aspect: 1.5, orthographic: false, ortho_height: 1 };
    const B = D.bounds || { min: [-0.5, -0.5, -0.5], max: [0.5, 0.5, 0.5] };
    const centre = V.mul(V.add(B.min, B.max), 0.5);
    const radius = Math.max(V.len(V.sub(B.max, B.min)) * 0.5, 1e-3);

    function home() {
      const f = V.norm(C.forward);
      let d = V.dot(V.sub(centre, C.position), f);
      if (!(d > radius * 0.05)) d = Math.max(V.len(V.sub(centre, C.position)), radius);
      const target = V.add(C.position, V.mul(f, d));
      const back = V.sub(C.position, target);
      cam.target = target;
      cam.dist = V.len(back);
      cam.pitch = Math.asin(Math.max(-1, Math.min(1, back[1] / cam.dist)));
      cam.yaw = Math.atan2(back[0], back[2]);
      cam.zoom = 1;
      request();
    }

    function eye() {
      const cp = Math.cos(cam.pitch);
      return V.add(cam.target, V.mul([cp * Math.sin(cam.yaw), Math.sin(cam.pitch), cp * Math.cos(cam.yaw)], cam.dist));
    }

    function frame(w, h) {
      const e = eye();
      const f = V.norm(V.sub(cam.target, e));
      let r = V.cross(f, [0, 1, 0]);
      if (V.len(r) < 1e-6) r = [1, 0, 0];
      r = V.norm(r);
      const u = V.cross(r, f);
      const view = new Float32Array([r[0], u[0], -f[0], 0, r[1], u[1], -f[1], 0, r[2], u[2], -f[2], 0, -V.dot(r, e), -V.dot(u, e), V.dot(f, e), 1]);
      const aspect = w / Math.max(h, 1), docAspect = C.aspect || aspect;
      let tx, ty;
      if (C.orthographic) {
        const hh = (C.ortho_height || 1) * 0.5 * cam.zoom;
        if (aspect >= docAspect) { ty = hh; tx = hh * aspect; } else { tx = hh * docAspect; ty = tx / aspect; }
      } else if (aspect >= docAspect) {
        ty = C.tan_x / docAspect;
        tx = ty * aspect;
      } else {
        tx = C.tan_x;
        ty = tx / aspect;
      }
      const dc = V.len(V.sub(centre, e));
      const near = Math.max(dc - radius * 3, radius * 0.01, dc * 0.001);
      const far = dc + radius * 20;
      let proj;
      if (C.orthographic) proj = new Float32Array([1 / tx, 0, 0, 0, 0, 1 / ty, 0, 0, 0, 0, -2 / (far - near), 0, 0, 0, -(far + near) / (far - near), 1]);
      else proj = new Float32Array([1 / tx, 0, 0, 0, 0, 1 / ty, 0, 0, 0, 0, (far + near) / (near - far), -1, 0, 0, (2 * far * near) / (near - far), 0]);
      return { e, r, u, f, tx, ty, vp: M.mul(proj, view) };
    }

    let raf = 0;
    function request() {
      if (!raf) raf = requestAnimationFrame(draw);
    }

    function bindMaps(mat) {
      let bits = 0;
      const xf = new Float32Array(40), xo = new Float32Array(30);
      for (let k = 0; k < 10; k++) {
        const m = mat.maps[k];
        gl.activeTexture(gl.TEXTURE3 + k);
        gl.bindTexture(gl.TEXTURE_2D, m ? m.t : white);
        if (m) {
          bits |= 1 << k;
          xf.set(m.xf, k * 4);
          xo.set(m.xo, k * 3);
        } else xf.set([1, 0, 0, 1], k * 4);
      }
      gl.uniform1i(pbr.u.u_maps, bits);
      gl.uniform4fv(pbr.u.u_xf, xf);
      gl.uniform3fv(pbr.u.u_xo, xo);
    }

    function drawItem(it, model, pass) {
      const mi = state.variant !== null && it.prim.variants.has(state.variant) ? it.prim.variants.get(state.variant) : it.prim.material;
      const mat = mi !== undefined && model.materials[mi] ? model.materials[mi] : model.fallback;
      const blendPass = mat.blend || mat.thin;
      if ((pass === 0) === blendPass) return;
      if (mat.double) gl.disable(gl.CULL_FACE);
      else gl.enable(gl.CULL_FACE);
      gl.uniformMatrix4fv(pbr.u.u_model, false, it.world);
      gl.uniformMatrix3fv(pbr.u.u_nmat, false, it.nmat);
      gl.uniform1i(pbr.u.u_flags, it.prim.flags);
      gl.uniform4fv(pbr.u.u_base, mat.base);
      gl.uniform4fv(pbr.u.u_mr, mat.mr);
      gl.uniform4fv(pbr.u.u_spec, mat.spec);
      gl.uniform3fv(pbr.u.u_specColour, mat.specColour);
      gl.uniform4fv(pbr.u.u_coat, mat.coat);
      gl.uniform3fv(pbr.u.u_sheen, mat.sheen);
      gl.uniform4fv(pbr.u.u_att, mat.att);
      gl.uniform4fv(pbr.u.u_emit, mat.emit);
      bindMaps(mat);
      gl.bindVertexArray(it.prim.vao);
      const go = () => {
        if (it.prim.itype) gl.drawElements(gl.TRIANGLES, it.prim.count, it.prim.itype, 0);
        else gl.drawArrays(gl.TRIANGLES, 0, it.prim.count);
      };
      if (mat.thin) {
        gl.uniform1i(pbr.u.u_pass, 1);
        gl.blendFunc(gl.ZERO, gl.SRC_COLOR);
        go();
        gl.uniform1i(pbr.u.u_pass, 2);
        gl.blendFunc(gl.ONE, gl.ONE);
        go();
      } else {
        gl.uniform1i(pbr.u.u_pass, 0);
        if (pass === 1) gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
        go();
      }
    }

    function draw() {
      raf = 0;
      if (!state.ready) return;
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const w = Math.max(1, Math.round(ui.canvas.clientWidth * dpr));
      const h = Math.max(1, Math.round(ui.canvas.clientHeight * dpr));
      if (ui.canvas.width !== w || ui.canvas.height !== h) {
        ui.canvas.width = w;
        ui.canvas.height = h;
      }
      gl.viewport(0, 0, w, h);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      const fr = frame(w, h);
      const exposure = Math.pow(2, (D.display && D.display.exposure) || 0);
      const lutRange = [S.lut.low, S.lut.high, S.lut.size];

      gl.disable(gl.DEPTH_TEST);
      gl.disable(gl.BLEND);
      gl.useProgram(bg.p);
      const mode = { environment: 0, colour: 1, transparent: 2 }[(D.background && D.background.mode) || 'environment'];
      gl.uniformMatrix4fv(bg.u.u_inv, false, M.invert(fr.vp));
      gl.uniform1i(bg.u.u_mode, mode === 0 && !res.back ? 1 : mode);
      gl.uniform3fv(bg.u.u_colour, (D.background && D.background.colour) || [0.05, 0.05, 0.05]);
      gl.uniform1f(bg.u.u_exposure, exposure);
      gl.uniform3fv(bg.u.u_lutRange, lutRange);
      gl.activeTexture(gl.TEXTURE1);
      gl.bindTexture(gl.TEXTURE_3D, res.lut);
      gl.uniform1i(bg.u.u_lut, 1);
      gl.activeTexture(gl.TEXTURE13);
      gl.bindTexture(gl.TEXTURE_2D, res.back || white);
      gl.uniform1i(bg.u.u_back, 13);
      const sh = state.shadow !== null ? res.shadows[state.shadow] : null;
      gl.activeTexture(gl.TEXTURE14);
      gl.bindTexture(gl.TEXTURE_2D, sh ? sh.t : white);
      gl.uniform1i(bg.u.u_shadow, 14);
      gl.uniform1i(bg.u.u_hasShadow, sh ? 1 : 0);
      if (sh) {
        gl.uniform4f(bg.u.u_rect, sh.s.min[0], sh.s.min[1], sh.s.max[0], sh.s.max[1]);
        gl.uniform1f(bg.u.u_height, sh.s.height);
      }
      gl.bindVertexArray(bgVao);
      gl.drawArrays(gl.TRIANGLES, 0, 3);

      const model = state.models[state.model];
      if (model) {
        gl.enable(gl.DEPTH_TEST);
        gl.depthFunc(gl.LEQUAL);
        gl.depthMask(true);
        gl.useProgram(pbr.p);
        gl.uniformMatrix4fv(pbr.u.u_vp, false, fr.vp);
        gl.uniform3fv(pbr.u.u_cam, fr.e);
        gl.uniform1f(pbr.u.u_exposure, exposure);
        gl.uniform3fv(pbr.u.u_lutRange, lutRange);
        gl.uniform3fv(pbr.u.u_sh, S.sh);
        gl.uniform1i(pbr.u.u_lampCount, lamps.count);
        if (lamps.count) {
          gl.uniform4fv(pbr.u.u_lampP, lamps.p);
          gl.uniform4fv(pbr.u.u_lampN, lamps.n);
          gl.uniform4fv(pbr.u.u_lampC, lamps.c);
        }
        gl.uniform1f(pbr.u.u_levels, res.levels);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D_ARRAY, res.env);
        gl.uniform1i(pbr.u.u_env, 0);
        gl.uniform1i(pbr.u.u_lut, 1);
        gl.activeTexture(gl.TEXTURE2);
        gl.bindTexture(gl.TEXTURE_2D, res.brdf);
        gl.uniform1i(pbr.u.u_brdf, 2);
        for (let k = 0; k < 10; k++) gl.uniform1i(pbr.u['u_m' + k], 3 + k);
        const list = model.items.filter((it) => shown(model, it.node));
        gl.cullFace(gl.BACK);
        for (const it of list) drawItem(it, model, 0);
        const far = list.map((it) => [it, V.dot(V.sub(it.centre, fr.e), fr.f)]).sort((a, b) => b[1] - a[1]);
        gl.enable(gl.BLEND);
        gl.depthMask(false);
        for (const [it] of far) drawItem(it, model, 1);
        gl.depthMask(true);
        gl.disable(gl.BLEND);
        gl.bindVertexArray(null);
      }
      if (!state.first) {
        state.first = true;
        if (view === '3d') setText(ui.note, '');
      }
    }

    function configure(c) {
      if (!c) return;
      const m = c.model || 0;
      if (!state.models[m]) {
        try {
          state.models[m] = buildModel(m);
        } catch (e) {
          setText(ui.note, e.message);
          return;
        }
      }
      state.model = m;
      state.variant = c.variant === undefined ? null : c.variant;
      state.hidden = new Set(c.hidden || []);
      state.shadow = c.shadow === undefined || c.shadow === null ? null : c.shadow;
      request();
    }

    const pointers = new Map();
    let gesture = null;
    function panBy(dx, dy) {
      const h = ui.canvas.clientHeight || 1;
      const fr = frame(ui.canvas.clientWidth || 1, h);
      const scale = C.orthographic ? (2 * fr.ty) / h : (2 * cam.dist * fr.ty) / h;
      cam.target = V.add(cam.target, V.add(V.mul(fr.r, -dx * scale), V.mul(fr.u, dy * scale)));
    }
    function zoomBy(k) {
      if (C.orthographic) cam.zoom = Math.min(Math.max(cam.zoom * k, 0.02), 50);
      else cam.dist = Math.min(Math.max(cam.dist * k, radius * 0.05), radius * 200);
    }
    function orbitBy(dx, dy) {
      cam.yaw -= dx * 0.006;
      cam.pitch = Math.min(Math.max(cam.pitch + dy * 0.006, -1.55), 1.55);
    }
    const cv = ui.canvas;
    cv.addEventListener('contextmenu', (e) => e.preventDefault());
    cv.addEventListener('pointerdown', (e) => {
      cv.setPointerCapture(e.pointerId);
      pointers.set(e.pointerId, [e.clientX, e.clientY]);
      gesture = e.pointerType === 'mouse' && (e.button === 2 || e.button === 1 || e.shiftKey) ? 'pan' : 'orbit';
    });
    cv.addEventListener('pointermove', (e) => {
      const prev = pointers.get(e.pointerId);
      if (!prev) return;
      const now = [e.clientX, e.clientY];
      if (pointers.size >= 2) {
        const other = [...pointers.entries()].find(([id]) => id !== e.pointerId)[1];
        const d0 = Math.hypot(prev[0] - other[0], prev[1] - other[1]), d1 = Math.hypot(now[0] - other[0], now[1] - other[1]);
        if (d0 > 0 && d1 > 0) zoomBy(d0 / d1);
        panBy((now[0] - prev[0]) / 2, (now[1] - prev[1]) / 2);
      } else if (gesture === 'pan') panBy(now[0] - prev[0], now[1] - prev[1]);
      else orbitBy(now[0] - prev[0], now[1] - prev[1]);
      pointers.set(e.pointerId, now);
      request();
    });
    const up = (e) => {
      pointers.delete(e.pointerId);
      if (pointers.size === 1) gesture = 'orbit';
    };
    cv.addEventListener('pointerup', up);
    cv.addEventListener('pointercancel', up);
    cv.addEventListener('wheel', (e) => {
      e.preventDefault();
      const unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? 400 : 1;
      zoomBy(Math.exp(Math.max(-300, Math.min(300, e.deltaY * unit)) * 0.0015));
      request();
    }, { passive: false });
    cv.addEventListener('keydown', (e) => {
      const k = e.key;
      const step = 24;
      if (k === 'ArrowLeft' || k === 'ArrowRight' || k === 'ArrowUp' || k === 'ArrowDown') {
        const dx = k === 'ArrowLeft' ? -step : k === 'ArrowRight' ? step : 0;
        const dy = k === 'ArrowUp' ? -step : k === 'ArrowDown' ? step : 0;
        if (e.shiftKey) panBy(-dx, -dy);
        else orbitBy(dx, dy);
      } else if (k === '+' || k === '=') zoomBy(0.85);
      else if (k === '-' || k === '_') zoomBy(1 / 0.85);
      else if (k === 'r' || k === 'R' || k === 'Home') home();
      else return;
      e.preventDefault();
      request();
    });
    window.addEventListener('resize', request);
    if (window.ResizeObserver) new ResizeObserver(request).observe(ui.stage);
    cv.addEventListener('webglcontextlost', (e) => {
      e.preventDefault();
      setText(ui.note, 'The 3D view was lost; reload the page.');
    });

    return {
      async start() {
        await upload();
        state.ready = true;
        home();
      },
      configure,
      request,
      home,
      gl,
    };
  }

  async function start() {
    buildOptions();
    updateOptions();
    const pictures = D.mode === 'images' || D.mode === 'both';
    if (pictures) preloadPictures();
    if (D.mode === 'both') setHidden(ui.sw, false);
    ui.show3d.addEventListener('click', () => setView('3d'));
    ui.showPic.addEventListener('click', () => setView('picture'));
    if (D.mode === 'images') {
      setHidden(ui.canvas, true);
      setView('picture');
      return;
    }
    setView('3d');
    try {
      await loadScript('scene.js');
      await loadScript('product.js');
      viewer = makeViewer();
      await viewer.start();
      ui.reset.addEventListener('click', () => viewer.home());
      viewer.configure(configs[current]);
    } catch (e) {
      viewer = null;
      setText(ui.note, e && e.message ? e.message : String(e));
      if (pictures) {
        setHidden(ui.sw, true);
        setView('picture');
      }
    }
  }

  window.formshotViewer = {
    choose,
    show,
    configurations: () => configs.map((c) => c.name),
    current: () => current,
    setView,
    ready: () => !!viewer,
  };
  start();
})();
