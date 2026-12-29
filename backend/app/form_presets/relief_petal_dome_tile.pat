# Relief tile with four-petal domes, 70 cm across: pointed petals swell from the corners and leave a square dimple, butter yellow majolica
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    a, b = 0.5 - abs(px), 0.5 - abs(py)
    q = min(1 - hypot(a, 0.5 - b + 0.18) / 0.62, 1 - hypot(0.5 - a + 0.18, b) / 0.62)
    lift = smoothstep(max(q, 0), 0, 0.62) + 0.16 * smoothstep(hypot(px, py), 0.12, 0.02)
    return smoothstep(e, 0.008, 0.038), 1 + i + 4 * j, lift
t    = lay()
r    = tile_random(t.id, seed=564).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=126)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=608)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#c9a344"), (0.5, "#d8b75c"), (1.0, "#e3ca82")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#7a5a1c", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#f0e2b8", top * 0.3)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.035, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.08 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
