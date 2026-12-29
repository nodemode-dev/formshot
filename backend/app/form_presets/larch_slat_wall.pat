# Larch, 1 m across: thin upright laths in threes over black felt, honey-red with many small knots, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=32, out="height id uv")
def lay(x, y):
    i = floor(x)
    a = x - i - 0.5
    return smoothstep(0.3 - abs(a), 0, 0.08) * (i % 4 < 3), 1 + i, (a / 0.6 + 0.5, y / 32)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=10, ring_warp=0.35, fiber_scale=240, fiber_strength=0.6, knots=0.5, checks=0.03, direction="y", seed=5)
r, q = tile_random(t.id, seed=6).value, tile_random(t.id, seed=7).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=8).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#8f5a33"), (0.33, "#b27a49"), (0.67, "#cc9a66"), (1.0, "#deb588")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#8f5a33", w.knots * 0.7), "#deb588", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
