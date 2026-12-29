# Elm, 1.4 m across: chevron floor blocks that meet in straight seams, wild swirling grain, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=8, out="height id uv")
def lay(x, y):
    c = floor(x)
    u = x - c
    s = u
    if c % 2 > 0.5:
        s = 1 - u
    v = (y + s * 0.75) * 2
    j = floor(v)
    f = v - j
    e = min(min(u, 1 - u), min(f, 1 - f) * 0.4)
    return smoothstep(e, 0.0042, 0.0042 + 0.012), 1 + c + 8 * ((j + 4 * 8) % (2 * 8)), (s, f)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=11, ring_warp=0.55, fiber_scale=240, fiber_strength=0.6, knots=0.06, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#6d4a2e"), (0.33, "#8c6643"), (0.67, "#a8825b"), (1.0, "#c09d75")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#6d4a2e", w.knots * 0.7), "#c09d75", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.4, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.32 + 0.15 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
