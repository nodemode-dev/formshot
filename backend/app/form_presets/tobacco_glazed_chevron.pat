# Tobacco glazed tile, 80 cm across: in level zigzags of broad and narrow bands, glaze that ran in streaks
vary  = 0.5        # how much one tile differs from the next
runs  = 0.6        # streaks in the glaze
@pixel(units=1, out="height id uv")
def lay(x, y):
    x, y = y, x
    c = floor(x * 4)
    u = x * 4 - c
    w, s, k = 0.68, 0, 0
    s = u / 0.68
    if u > 0.68:
        w, k = 0.32, 1
        s = 1 - (u - 0.68) / 0.32
    v = (y + s * w * 0.2) * 14
    j = floor(v)
    f = v - j
    e = min(min(s, 1 - s) * w / 4, min(f, 1 - f) / 14 * 0.75)
    return smoothstep(e, 0.002, 0.0098), 1 + k + 2 * c + 8 * (j % 14), (s, f)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#472c17"), (0.33, "#5c3a20"), (0.67, "#77502e"), (1.0, "#93683f")]) * (0.8 + 0.4 * d.tone)
drip = warp(aniso_noise(scale=(60, 6), octaves=5, gain=0.65, seed=6), amount=0.012, freq=10, seed=7)
glaze = mix(glaze, "#93683f", drip.smoothstep(0.5, 0.75) * runs)
glaze = mix(glaze, "#472c17", drip.smoothstep(0.45, 0.25) * runs * 0.7)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face + 0.05 * drip * face))
