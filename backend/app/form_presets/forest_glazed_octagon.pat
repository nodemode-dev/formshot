# Forest green glazed tile, 80 cm across: octagons turned on their corner, tiny dots between, glaze that ran in streaks
vary  = 0.5        # how much one tile differs from the next
runs  = 0.6        # streaks in the glaze
@pixel(units=5, out="height id uv")
def lay(x, y):
    x, y = x + y, x - y
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    c = 1 - abs(a) - abs(b) - 0.2
    e = min(0.5 - max(abs(a), abs(b)), c * 0.7071)
    if c < 0:
        ci, cj = floor(x + 0.5) % 5, floor(y + 0.5) % 5
        return smoothstep(-c * 0.7071, 0.012, 0.012 + 0.018), 1000 + ci + 5 * cj, (0.5, 0.5)
    return smoothstep(e, 0.012, 0.012 + 0.018), 1 + i + 5 * j, (a + 0.5, b + 0.5)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#102a1f"), (0.33, "#17382a"), (0.67, "#22503c"), (1.0, "#346b52")]) * (0.8 + 0.4 * d.tone)
drip = warp(aniso_noise(scale=(60, 6), octaves=5, gain=0.65, seed=6), amount=0.012, freq=10, seed=7)
glaze = mix(glaze, "#346b52", drip.smoothstep(0.5, 0.75) * runs)
glaze = mix(glaze, "#102a1f", drip.smoothstep(0.45, 0.25) * runs * 0.7)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face + 0.05 * drip * face))
