# Mahogany, 1 m across: fat upright half-round reeds with two thin ones between, deep red with ribbon stripes, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=16, out="height id uv")
def lay(x, y):
    k, p = floor(x / 8), x % 8
    c, w, n = 0, 1, 0
    if p >= 0:
        c, w, n = 1.5, 3, 0
    if p >= 3:
        c, w, n = 3.5, 1, 1
    if p >= 4:
        c, w, n = 4.5, 1, 2
    if p >= 5:
        c, w, n = 6.5, 3, 3
    a = p - c
    return sqrt(max(1 - (a / (w / 2 - 0.05)) ** 2, 0)) * (0.55 + 0.15 * w), 1 + k * 4 + n, (a / w + 0.5, y / 16)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=6, ring_warp=0.35, fiber_scale=240, fiber_strength=0.45, knots=0, checks=0.03, direction="y", seed=5)
r, q = tile_random(t.id, seed=6).value, tile_random(t.id, seed=7).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=8).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#4a1f16"), (0.33, "#642d1f"), (0.67, "#7f3e2a"), (1.0, "#975339")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#4a1f16", w.knots * 0.7), "#975339", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
