export class Program {
  readonly handle: WebGLProgram;
  private readonly locs = new Map<string, WebGLUniformLocation | null>();

  constructor(private readonly gl: WebGL2RenderingContext, vs: string, fs: string) {
    const p = gl.createProgram();
    if (!p) throw new Error('WebGL could not create a program');
    const v = shader(gl, gl.VERTEX_SHADER, vs);
    const f = shader(gl, gl.FRAGMENT_SHADER, fs);
    gl.attachShader(p, v);
    gl.attachShader(p, f);
    gl.linkProgram(p);
    gl.deleteShader(v);
    gl.deleteShader(f);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) {
      const log = gl.getProgramInfoLog(p) ?? '';
      gl.deleteProgram(p);
      throw new Error(`WebGL program did not link: ${log}`);
    }
    this.handle = p;
  }

  use(): this { this.gl.useProgram(this.handle); return this; }

  loc(name: string): WebGLUniformLocation | null {
    let l = this.locs.get(name);
    if (l === undefined) { l = this.gl.getUniformLocation(this.handle, name); this.locs.set(name, l); }
    return l;
  }

  mat4(name: string, m: Float32Array): this { this.gl.uniformMatrix4fv(this.loc(name), false, m); return this; }
  mat3(name: string, m: Float32Array): this { this.gl.uniformMatrix3fv(this.loc(name), false, m); return this; }
  vec2(name: string, x: number, y: number): this { this.gl.uniform2f(this.loc(name), x, y); return this; }
  vec3(name: string, v: ArrayLike<number>): this { this.gl.uniform3f(this.loc(name), v[0], v[1], v[2]); return this; }
  vec4(name: string, v: ArrayLike<number>): this { this.gl.uniform4f(this.loc(name), v[0], v[1], v[2], v[3]); return this; }
  float(name: string, v: number): this { this.gl.uniform1f(this.loc(name), v); return this; }
  int(name: string, v: number): this { this.gl.uniform1i(this.loc(name), v); return this; }
}

function shader(gl: WebGL2RenderingContext, kind: number, src: string): WebGLShader {
  const s = gl.createShader(kind);
  if (!s) throw new Error('WebGL could not create a shader');
  gl.shaderSource(s, src);
  gl.compileShader(s);
  if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) {
    const log = gl.getShaderInfoLog(s) ?? '';
    gl.deleteShader(s);
    throw new Error(`WebGL shader did not compile: ${log}`);
  }
  return s;
}

export class Target {
  framebuffer: WebGLFramebuffer | null = null;
  color: WebGLTexture | null = null;
  private colorBuffer: WebGLRenderbuffer | null = null;
  private depth: WebGLRenderbuffer | null = null;
  width = 0;
  height = 0;

  constructor(private readonly gl: WebGL2RenderingContext, readonly samples: number, readonly withDepth: boolean, readonly linear = false) {}

  resize(width: number, height: number): void {
    if (width === this.width && height === this.height && this.framebuffer) return;
    const gl = this.gl;
    this.release();
    this.width = width;
    this.height = height;
    this.framebuffer = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.framebuffer);
    if (this.samples > 1) {
      this.colorBuffer = gl.createRenderbuffer();
      gl.bindRenderbuffer(gl.RENDERBUFFER, this.colorBuffer);
      gl.renderbufferStorageMultisample(gl.RENDERBUFFER, this.samples, gl.RGBA8, width, height);
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.RENDERBUFFER, this.colorBuffer);
    } else {
      this.color = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, this.color);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, width, height, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
      const filter = this.linear ? gl.LINEAR : gl.NEAREST;
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, filter);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, filter);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, this.color, 0);
    }
    if (this.withDepth) {
      this.depth = gl.createRenderbuffer();
      gl.bindRenderbuffer(gl.RENDERBUFFER, this.depth);
      if (this.samples > 1) gl.renderbufferStorageMultisample(gl.RENDERBUFFER, this.samples, gl.DEPTH_COMPONENT24, width, height);
      else gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, width, height);
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, this.depth);
    }
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  }

  release(): void {
    const gl = this.gl;
    if (this.framebuffer) gl.deleteFramebuffer(this.framebuffer);
    if (this.color) gl.deleteTexture(this.color);
    if (this.colorBuffer) gl.deleteRenderbuffer(this.colorBuffer);
    if (this.depth) gl.deleteRenderbuffer(this.depth);
    this.framebuffer = null;
    this.color = null;
    this.colorBuffer = null;
    this.depth = null;
    this.width = 0;
    this.height = 0;
  }
}

export function maxSamples(gl: WebGL2RenderingContext, wanted: number): number {
  const max = Number(gl.getParameter(gl.MAX_SAMPLES)) || 0;
  return max >= 2 ? Math.min(wanted, max) : 1;
}
