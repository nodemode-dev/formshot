# Heart pine, 1.4 m across: chevron floor blocks with a straight board between the bands, resin-red old timber, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=8, out="height id uv")
def lay(x, y):
    c = floor(x)
    u = x - c
    if c % 2 > 0.5:
        v = y / 4 + 0.37 * floor(c / 2)
        j = floor(v)
        f = v - j
        return smoothstep(min(min(u, 1 - u), 4 * min(f, 1 - f)), 0.0042, 0.0162), 200 + c + 8 * (j % 2), (f, u)
    s = u
    if c % 4 > 1:
        s = 1 - u
    v = (y + s * 0.75) * 2
    j = floor(v)
    f = v - j
    e = min(min(u, 1 - u), min(f, 1 - f) * 0.4)
    return smoothstep(e, 0.0042, 0.0162), 1 + c + 8 * (j % 16), (s, f)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=12, ring_warp=0.35, fiber_scale=240, fiber_strength=0.45, knots=0.06, checks=0.03, seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#7a3f1c"), (0.33, "#a25c2a"), (0.67, "#c37d3f"), (1.0, "#d99c5c")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#7a3f1c", w.knots * 0.7), "#d99c5c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.4, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
