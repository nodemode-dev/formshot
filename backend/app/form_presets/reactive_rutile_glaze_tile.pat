# Reactive glaze tile, 70 cm across: finger-ridged slabs where blue glaze breaks to rust and cream on every edge, stoneware kiln
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    lift = 0.45 + 0.3 * sin((py + 0.03 * sin(px * 9 + 7 * rnd(i, j, 95))) * 56) * smoothstep(e, 0.02, 0.1) + 0.2 * smoothstep(e, 0.0, 0.12)
    return smoothstep(e, 0.008, 0.038), 1 + i + 4 * j, lift
t    = lay()
r    = tile_random(t.id, seed=424).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=642)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=60)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#24405c"), (0.5, "#33607c"), (1.0, "#5d8a99")]) * (0.8 + 0.4 * d.tone)
run  = warp(aniso_noise(scale=(70, 7), octaves=6, gain=0.65, seed=511), amount=0.02, freq=8, seed=512)
glaze = mix(glaze, "#b9b7a0", run.smoothstep(0.52, 0.78) * 0.8)
glaze = mix(glaze, "#8a4a26", (top * 1.6 + 0.5 * (1 - t.height)).clamp(0, 1) * run.smoothstep(0.3, 0.55))
glaze = mix(glaze, "#152436", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#c9a37a", top * 0.0)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.009, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.14 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
