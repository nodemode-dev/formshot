# Spruce, 1 m across: upright wall slats over black felt, light yellow with round knots, under clear lacquer
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
@pixel(units=16, out="height id uv")
def lay(x, y):
    i = floor(x)
    a = x - i - 0.5
    e = 0.3 - abs(a)
    return smoothstep(e, 0, 0.05), 1 + i, (a / 0.6 + 0.5, y / 16)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.5, knots=0.45, checks=0.03, direction="y", seed=2)
r, q = tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#b48a58"), (0.33, "#cfaa78"), (0.67, "#e1c497"), (1.0, "#eed8b3")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#b48a58", w.knots * 0.7), "#eed8b3", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.16 + 0.08 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
