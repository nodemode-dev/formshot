# Hickory, 1.2 m across: short floor blocks in a brick bond, cream sapwood on one long side of each and brown heart on the other, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=1, out="height id uv heart")
def lay(x, y):
    j = floor(y * 8)
    u = x * 4 + 0.5 * (j % 2)
    i = floor(u)
    a, b = u - i, y * 8 - j
    e = min(min(a, 1 - a) / 4, min(b, 1 - b) / 8)
    s = rnd(i % 4, j, 2)
    h = smoothstep(b + 0.12 * (noise(x, y, 5, 5, 1) - 0.5) + 0.5 * s, 0.7, 0.78)
    if s > 0.5:
        h = 1 - smoothstep(b + 0.12 * (noise(x, y, 5, 5, 1) - 0.5), 0.35, 0.43)
    return smoothstep(e, 0.0009, 0.0034), 1 + i % 4 + 4 * j, (a, b), h
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.5, knots=0.2, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#6a4528"), (0.33, "#96693f"), (0.67, "#c09a68"), (1.0, "#e0c594")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#6a4528", w.knots * 0.7), "#e0c594", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
body = mix(mix(body, body * 0.4 + "#ecd6ae" * 0.55, 1 - t.heart), body * mix("#8a5f42", "#a87a56", w.grain) * 1.6, t.heart * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
