# Beech, 1.6 m across: short strips stepping sideways row by row, pinkish and even with fine flecks, under clear lacquer
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 25
    j = floor(v)
    u = x * 5 + 0.2 * (j % 5)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 5, min(b, 1 - b) / 25) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.0007, 0.0023), 1 + i % 5 + 5 * j, (a, b)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=6, ring_warp=0.35, fiber_scale=240, fiber_strength=0.3, knots=0, checks=0.03, seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#a97a54"), (0.33, "#c1946c"), (0.67, "#d3aa83"), (1.0, "#e0bd99")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#a97a54", w.knots * 0.7), "#e0bd99", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.6, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.16 + 0.08 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
