# Folded relief tile, 90 cm across: zigzag folds like creased paper in blush matt porcelain, valleys and ridges in strict rows
pooling = 0.35      # how dark the glaze lies in the hollows
vary    = 0.15      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 4, floor(y) % 4
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    u = 2 * x + 0.5 * abs(2 * (y - floor(y)) - 1) * 1.1
    f = u - floor(u)
    lift = 1 - abs(2 * f - 1)
    lift = 0.8 * lift + 0.2 * abs(2 * (y - floor(y)) - 1)
    return smoothstep(e, 0.003, 0.011), 1 + i + 4 * j, lift
t    = lay()
r    = tile_random(t.id, seed=807).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=689)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=427)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#cfa598"), (0.5, "#d9b5a8"), (1.0, "#e0c4b8")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#94665a", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#d9cfb8", top * 0.2)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.035, tile_size=0.9, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.5 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
