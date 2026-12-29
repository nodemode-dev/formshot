# Olive wood, 1.2 m across: parquet floor, squares of five fingers turned against each other, yellow with dark flowing streaks, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=8, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, a
    n = floor(b * 5)
    f = b * 5 - n
    e = min(min(a, 1 - a), min(f, 1 - f) / 5)
    return smoothstep(e, 0.003, 0.003 + 0.011), 1 + n + 5 * (i + 8 * j), (a, f)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=13, ring_warp=0.55, fiber_scale=240, fiber_strength=0.3, knots=0.075, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#5c4422"), (0.33, "#86682f"), (0.67, "#b0914c"), (1.0, "#cfb573")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#5c4422", w.knots * 0.7), "#cfb573", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.32 + 0.15 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
