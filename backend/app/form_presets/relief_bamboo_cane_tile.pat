# Bamboo cane tile, 60 cm across: glazed bamboo stems stand side by side, knots at different heights, yellow green ceramic
pooling = 0.6      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=8, out="height id lift knot")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 8, floor(y) % 8
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    v = y + 8 * rnd(i, 3, 31)
    m = floor(v / 2)
    w = v / 2 - m
    knot = smoothstep(abs(w - 0.5) , 0.06, 0.012)
    lift = (max(0, 1 - 4 * px * px)) ** 0.5 * (0.86 + 0.1 * cos(6.2831853 * w)) + 0.10 * knot - 0.12 * smoothstep(abs(w - 0.5), 0.012, 0.0)
    e = 0.5 - abs(px)
    return smoothstep(e, 0.008, 0.068), 1 + i + 8 * ((m + 32) % 4), lift, knot
t    = lay()
r    = tile_random(t.id, seed=563).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=589)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=15)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#8c9a3e"), (0.5, "#a9b255"), (1.0, "#c2c274")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#6b5a2a", 0.55 * t.knot)
glaze = mix(glaze, "#4a4f1d", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#e0dba8", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.05, tile_size=0.6, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.1 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
