# Ash, 1.2 m across: ladder parquet, short rungs between long rails, pale with bold open grain, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=4, out="height id uv")
def lay(x, y):
    c = floor(x)
    u = x - c
    if u < 0.2:
        v = y / 2 + 0.5 * (c % 2)
        j = floor(v)
        f = v - j
        return smoothstep(min(min(u, 0.2 - u), 2 * min(f, 1 - f)), 0.0015, 0.007), 200 + c + 4 * (j % 2), (f, u * 5)
    v = y * 5
    j = floor(v)
    f, a = v - j, (u - 0.2) / 0.8
    return smoothstep(min(min(a, 1 - a) * 0.8, min(f, 1 - f) / 5), 0.0015, 0.007), 1 + c + 4 * j, (a, f)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.55, knots=0.015, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#a4835a"), (0.33, "#c4a276"), (0.67, "#dbbf95"), (1.0, "#ead4b0")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#a4835a", w.knots * 0.7), "#ead4b0", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.2, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
