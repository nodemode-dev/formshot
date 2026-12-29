# Sea-foam glazed tile, 40 cm across: fat upright round-ended sticks, every other one dropped by half, fine crackle under the gloss
vary  = 0.5        # how much one tile differs from the next
crack = 0.5        # strength of the crackle
@pixel(units=20, out="height id uv")
def lay(x, y):
    i = floor(x)
    v = y / 10 + 0.5 * (i % 2)
    j = floor(v)
    a, b = x - i - 0.5, 10 * (v - j) - 5
    e = -box(a, b, 0.45, 4.92, 0.44)
    return smoothstep(e, 0, 0.06) * (0.4 + 0.6 * sqrt(max(1 - (a / 0.46) ** 2, 0))), 1 + i + 20 * (j % 2), (a + 0.5, b / 10 + 0.5)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#7aaea1"), (0.33, "#8dbfb2"), (0.67, "#a5d0c4"), (1.0, "#bfe0d6")]) * (0.8 + 0.4 * d.tone)
net  = fractures(mode="network", scale=28, width=0.0014, wiggle=0.25, branches=0.2, rough=0.1, seed=6).depth
glaze = mix(glaze, "#5c4a3a", net.smoothstep(0.15, 0.55) * crack)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.014, tile_size=0.4, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face - 0.02 * net))
