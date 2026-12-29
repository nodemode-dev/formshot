# Wenge, 1 m across: a wide and a narrow slat in turn over black felt, almost black with fine brown lines, waxed and polished by hand
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=12, out="height id uv")
def lay(x, y):
    i = floor(x / 3)
    a = x - 3 * i
    c, r, m = 0.95, 0.72, 0
    if a > 1.95:
        c, r, m = 2.4, 0.2, 1
    return smoothstep(r - abs(a - c), 0, 0.06), 1 + 2 * i + m, ((a - c) / (2 * r) + 0.5, y / 12)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=5, ring_warp=0.35, fiber_scale=240, fiber_strength=0.8, knots=0, checks=0.03, direction="y", seed=5)
r, q = tile_random(t.id, seed=6).value, tile_random(t.id, seed=7).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=8).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#2a1e19"), (0.33, "#3a2a22"), (0.67, "#4c392f"), (1.0, "#5f493c")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#2a1e19", w.knots * 0.7), "#5f493c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.32 + 0.15 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
