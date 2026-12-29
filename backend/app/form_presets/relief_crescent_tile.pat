# Relief tile with crescents, 70 cm across: curved blades rise along one side of each quarter circle and meet in rosettes, coral semi-gloss
pooling = 0.5      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=4, out="height id lift")
def lay(x, y):
    x, y = x + 0.37, y + 0.41
    i, j = floor(x) % 4, floor(y) % 4
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    e = 0.5 - max(abs(px), abs(py))
    g = floor(4 * rnd(i, j, 61))
    u, v = px + 0.5, py + 0.5
    if g % 2 == 1:
        u = 1 - u
    if g > 1:
        v = 1 - v
    q = hypot(u, v) * 3
    w = q - floor(q)
    lift = w * smoothstep(w, 1, 0.9) * (q < 3) + 0.25 * (q > 3)
    return smoothstep(e, 0.005, 0.02), 1 + i + 4 * j, lift
t    = lay()
r    = tile_random(t.id, seed=20).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=494)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=32)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.012, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#c0584a"), (0.5, "#cc6f5e"), (1.0, "#d98d7a")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#6f2a22", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#efc9b8", top * 0.35)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.035, tile_size=0.7, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.2 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
