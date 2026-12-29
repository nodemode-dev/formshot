# Spruce, 1 m across: flat battens of many widths with thin black gaps, light yellow with round knots, under clear lacquer
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
@pixel(units=12, out="height id uv")
def lay(x, y):
    k, p = floor(x / 12.0), x % 12.0
    c, w, n = 0, 1, 0
    if p >= 0:
        c, w, n = 1.5, 3, 0
    if p >= 3:
        c, w, n = 3.5, 1, 1
    if p >= 4:
        c, w, n = 5.0, 2, 2
    if p >= 6:
        c, w, n = 6.4, 0.8, 3
    if p >= 6.8:
        c, w, n = 7.6, 1.6, 4
    if p >= 8.4:
        c, w, n = 8.700000000000001, 0.6, 5
    if p >= 9.0:
        c, w, n = 10.5, 3, 6
    a = p - c
    return smoothstep(w / 2 - 0.09 - abs(a), 0, 0.03), 1 + k * 7 + n, (a / w + 0.5, y / 12)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=9, ring_warp=0.35, fiber_scale=240, fiber_strength=0.5, knots=0.45, checks=0.03, direction="y", seed=5)
r, q = tile_random(t.id, seed=6).value, tile_random(t.id, seed=7).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=8).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#b48a58"), (0.33, "#cfaa78"), (0.67, "#e1c497"), (1.0, "#eed8b3")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#b48a58", w.knots * 0.7), "#eed8b3", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.16 + 0.08 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
