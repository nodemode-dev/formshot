# Teak, 1.3 m across: upright herringbone floor blocks, golden brown and oily, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=16, out="height id uv")
def lay(x, y):
    x, y = x + y, x - y
    i, j = floor(x), floor(y)
    k = (i - j) % 8
    if k < 4:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 7 - k, x - i, i, j - 7 + k, 1
    e = min(min(a, 4 - a), min(b, 1 - b))
    return smoothstep(e, 0.012, 0.012 + 0.035), 1 + o + 2 * ((s + 16) % 16 + 16 * ((t + 16) % 16)), (a / 4, b)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=8, ring_warp=0.35, fiber_scale=240, fiber_strength=0.5, knots=0.03, checks=0.03, seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#6b4522"), (0.33, "#8a5e32"), (0.67, "#a87a45"), (1.0, "#c2965c")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#6b4522", w.knots * 0.7), "#c2965c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.3, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
