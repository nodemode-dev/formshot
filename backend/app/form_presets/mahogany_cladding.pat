# Mahogany, 1.6 m across: matchboard with a round bead at every joint, deep red with ribbon stripes, left bare
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=11, out="height id uv")
def lay(x, y):
    i = floor(x)
    a = x - i
    return max(smoothstep(min(a - 0.16, 1 - a), 0, 0.04), 0.8 * sqrt(max(1 - ((a - 0.08) / 0.07) ** 2, 0))), 1 + i, (a, y / 11)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=6, ring_warp=0.35, fiber_scale=240, fiber_strength=0.45, knots=0, checks=0.03, direction="y", seed=7)
r, q = tile_random(t.id, seed=8).value, tile_random(t.id, seed=9).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=10).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#4a1f16"), (0.33, "#642d1f"), (0.67, "#7f3e2a"), (1.0, "#975339")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#4a1f16", w.knots * 0.7), "#975339", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.018, tile_size=1.6, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.78 + 0.1 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
