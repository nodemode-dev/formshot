# Beech, 1 m across: slats in threes, the middle one set back, pinkish and even with fine flecks, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=16, out="height id uv")
def lay(x, y):
    i = floor(x / 4)
    a = x - 4 * i
    k = floor(a)
    b = a - k - 0.5
    if k > 2:
        return 0, 0, (0.5, 0.5)
    return smoothstep(0.38 - abs(b), 0, 0.05) * (1 - 0.35 * (k == 1)), 1 + 4 * i + k, (b / 0.76 + 0.5, y / 16)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=6, ring_warp=0.35, fiber_scale=240, fiber_strength=0.3, knots=0, checks=0.03, direction="y", seed=5)
r, q = tile_random(t.id, seed=6).value, tile_random(t.id, seed=7).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=8).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#a97a54"), (0.33, "#c1946c"), (0.67, "#d3aa83"), (1.0, "#e0bd99")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#a97a54", w.knots * 0.7), "#e0bd99", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.32 + 0.15 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
