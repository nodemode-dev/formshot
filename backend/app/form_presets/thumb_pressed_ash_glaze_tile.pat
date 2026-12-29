# Thumb-pressed ash glaze tile, 60 cm across: rows of thumb marks in soft clay, runny olive ash glaze gathers in every dent
pooling = 0.65      # how dark the glaze lies in the hollows
vary    = 0.3      # how much one tile differs from the next
@pixel(units=3, out="height id lift")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    b = 0
    for m in range(9):
        a, c = (m % 3 + 0.5) / 3 - 0.5, (floor(m / 3) + 0.5) / 3 - 0.5
        k = m + 9 * (i + 3 * j)
        g = 0.5 * (rnd(k, 1, 101) - 0.5) + 0.5
        u, v = px - a - 0.05 * (rnd(k, 2, 101) - 0.5), py - c - 0.05 * (rnd(k, 3, 101) - 0.5)
        u, v = u * cos(g) + v * sin(g), v * cos(g) - u * sin(g)
        b = max(b, smoothstep(hypot(u / 0.115, v / 0.15), 1.05, 0.25))
    lift = 0.85 - 0.75 * b
    return smoothstep(e, 0.008, 0.078), 1 + i + 3 * j, lift
t    = lay()
r    = tile_random(t.id, seed=429).value
flow = fbm(freq=9, octaves=6, gain=0.62, seed=707)
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.25, seed=761)
face = t.height.smoothstep(0.05, 0.45)
shape = 0.25 * t.height + 1.0 * t.lift * face
low  = (1 - cavity(shape, radius=0.02, strength=16)).clamp()
top  = curvature(shape, radius=0.005, strength=8).convex.clamp()
glaze = ramp((0.5 + vary * (r - 0.5) + 0.7 * (flow - 0.5)).clamp(), [(0.0, "#7d7a45"), (0.5, "#949058"), (1.0, "#aba672")]) * (0.8 + 0.4 * d.tone)
glaze = mix("#4a5a38", glaze, t.lift.smoothstep(0.1, 0.7))
glaze = mix(glaze, "#8a5f3a", warp(aniso_noise(scale=(50, 8), octaves=5, seed=531), amount=0.02, freq=7, seed=532).smoothstep(0.55, 0.8) * 0.45)
glaze = mix(glaze, "#3b4326", (low * pooling).clamp(0, 0.85))
glaze = mix(glaze, "#c9b083", top * 0.5)
joint = mix("#8d8779", "#b3ac9d", d.tint)
material(relief=0.022, tile_size=0.6, base=surface(albedo=mix(joint, glaze, face),
    roughness=mix(0.9, 0.1 + 0.1 * flow + 0.08 * d.tone, face), height=shape + 0.02 * flow + 0.012 * d.height))
