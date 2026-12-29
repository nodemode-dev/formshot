# Heart pine, 1 m across: floor blocks laid in threes like basketwork, each red three with a pale sapwood stick in the middle, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=4, out="height id uv mid")
def lay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, a
    n = floor(b * 3)
    f = b * 3 - n
    e = min(min(a, 1 - a), min(f, 1 - f) / 3)
    return smoothstep(e, 0.004, 0.004 + 0.012), 1 + n + 3 * (i + 4 * j), (a, f), n % 3 > 0.5 and n % 3 < 1.5
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=12, ring_warp=0.35, fiber_scale=240, fiber_strength=0.45, knots=0.06, checks=0.03, seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#7a3f1c"), (0.33, "#a25c2a"), (0.67, "#c37d3f"), (1.0, "#d99c5c")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#7a3f1c", w.knots * 0.7), "#d99c5c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
body = mix(body, body * 0.45 + "#f0d6a4" * 0.5, t.mid)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
