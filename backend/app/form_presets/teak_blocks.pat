# Teak, 1.2 m across: floor blocks, each course a third further on, pegged at the ends with dark plugs, golden brown and oily, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=1, out="height id uv peg")
def lay(x, y):
    v = y * 9
    j = floor(v)
    u = x * 3 + 0.3333 * (j % 3)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 3, min(b, 1 - b) / 9) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    pa, pb = min(a, 1 - a) / 3 - 0.018, min(abs(b - 0.25), abs(b - 0.75)) / 9
    return smoothstep(e, 0.0009, 0.0034), 1 + i % 3 + 3 * j, (a, b), smoothstep(sqrt(pa * pa + pb * pb), 0.0085, 0.0072)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=8, ring_warp=0.35, fiber_scale=240, fiber_strength=0.5, knots=0.03, checks=0.03, seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#7d5a2c"), (0.33, "#a07a40"), (0.67, "#bd9856"), (1.0, "#d3b274")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#6b4522", w.knots * 0.7), "#c2965c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
body = mix(body, "#3f2c1e", t.peg)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
