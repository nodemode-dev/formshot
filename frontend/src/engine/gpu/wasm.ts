import { t } from '../../i18n';

export interface WasmScene {
  revision(): number;
  size(): Uint32Array;
  counts(): string;
  free(): void;
}

export interface WasmSession {
  dispatch(name: string, argsJson: string): string;
  revision(): number;
  load_project(bytes: Uint8Array): string;
  load_model(bytes: Uint8Array, name: string): string;
  mirror_has(key: string, revision: number): boolean;
  mirror_mesh(key: string, revision: number, positions: Float32Array, normals: Float32Array, indices: Uint32Array): void;
  mirror_apply(listingJson: string, summaryJson: string): string;
  scene(): WasmScene;
  textures(): string;
  take_embedded(path: string): Uint8Array;
  put_texture(path: string, colourSpace: string, mipmaps: boolean, packed: Uint8Array): void;
  fail_texture(path: string, colourSpace: string, mipmaps: boolean, reason: string): void;
  decode_texture(path: string, colourSpace: string, mipmaps: boolean, bytes: Uint8Array): string | undefined;
  free(): void;
}

export interface WasmViewport {
  frame(): boolean;
  set_scene(scene: WasmScene): string;
  set_camera(scene: WasmScene): void;
  interaction(active: boolean): void;
  resize(width: number, height: number): void;
  set_target(samples: number): void;
  stop(): void;
  resume(): void;
  refusals(): string;
  status(): string;
  read_picture(): Promise<Uint8Array>;
  picture_size(): Uint32Array;
  set_pass_samples?(samples: number): void;
  self_check?(scene: WasmScene, width: number, height: number, samples: number): Promise<Float32Array>;
  free(): void;
}

export interface WasmCpuCheck {
  step(samples: number): number;
  finished(): boolean;
  seconds(): number;
  compare(gpu: Float32Array): string;
  free(): void;
}

export interface WasmEngine {
  CpuCheck?: new (scene: WasmScene, width: number, height: number, samples: number) => WasmCpuCheck;
  scene_check_class?(scene: WasmScene): string;
  version(): string;
  catalogue(): string;
  Session: new () => WasmSession;
  create_viewport(canvas: HTMLCanvasElement, scene: WasmScene, maxSide: number): Promise<WasmViewport>;
  scene_refusals(scene: WasmScene): string;
  decode_texture(bytes: Uint8Array, path: string, colourSpace: string, mipmaps: boolean): Uint8Array;
  compiled(): WebAssembly.Module | null;
}

interface WasmModule extends Omit<WasmEngine, 'compiled'> {
  default: (input?: unknown) => Promise<unknown>;
}

const found = import.meta.glob<WasmModule>('../pkg/fsh_wasm.js');
const binary = import.meta.glob<string>('../pkg/fsh_wasm_bg.wasm', { query: '?url', import: 'default' });

async function compile(): Promise<WebAssembly.Module | null> {
  const url = Object.values(binary)[0];
  if (!url) return null;
  try {
    const res = await fetch(await url());
    if (!res.ok) return null;
    return await WebAssembly.compile(await res.arrayBuffer());
  } catch {
    return null;
  }
}
let loading: Promise<WasmEngine> | null = null;

export function packagePresent(): boolean {
  return Object.keys(found).length > 0;
}

export function loadEngine(): Promise<WasmEngine> {
  if (loading) return loading;
  const load = Object.values(found)[0];
  if (!load) return Promise.reject(new Error(t('The browser engine package is not built (run ./formshot engine wasm)')));
  loading = load().then(async (mod) => {
    const module = await compile();
    await mod.default(module ? { module_or_path: module } : undefined);
    const engine: WasmEngine = { ...mod, compiled: () => module };
    return engine;
  });
  loading.catch(() => { loading = null; });
  return loading;
}
