# Smoked oak, 1.3 m across: herringbone floor blocks, darkened to the core by ammonia smoke, under clear lacquer
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
@pixel(units=20, out="height id uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    k = (i - j) % 10
    if k < 5:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 9 - k, x - i, i, j - 9 + k, 1
    e = min(min(a, 5 - a), min(b, 1 - b))
    return smoothstep(e, 0.012, 0.012 + 0.035), 1 + o + 2 * ((s + 20) % 20 + 20 * ((t + 20) % 20)), (a / 5, b)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.6, knots=0.15, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#33241a"), (0.33, "#4a3626"), (0.67, "#614a35"), (1.0, "#785f46")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#33241a", w.knots * 0.7), "#785f46", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.3, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.16 + 0.08 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
