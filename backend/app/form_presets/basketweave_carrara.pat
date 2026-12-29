# Marble basketweave floor, 60 cm across: pairs of honed strips turned against each other round small black dots
veins = 0.6        # grey veins in the marble
@pixel(units=12, out="height id dot uv")
def basket(x, y):
    i, j = floor(x / 2), floor(y / 2)
    px, py = x - 2 * i, y - 2 * j
    k = (i + j) % 2
    a, b = px, py
    if k > 0.5:
        a, b = py, px
    s = floor(b)
    e = min(min(a, 2 - a) - 0.27, min(b - s, s + 1 - b))
    gx, gy = (x + 1) % 2 - 1, (y + 1) % 2 - 1
    q = 0.25 - max(abs(gx), abs(gy))
    if q > -0.03 or min(a, 2 - a) < 0.27:
        inside = max(q, 0)
        if q > 0:
            return smoothstep(q, 0.01, 0.05), 900 + floor((x + 1) / 2) % 6 + 6 * (floor((y + 1) / 2) % 6), 1, (gx, gy)
        e = min(min(b - s, s + 1 - b), min(a, 2 - a) - 0.02)
    return smoothstep(e, 0.02, 0.06), 1 + s + 2 * (i + 6 * j), 0, (a / 2, b - s)
t    = basket()
r    = tile_random(t.id, seed=2).value
vein = warp(fbm(freq=6, octaves=8, gain=0.6, mode="ridged", seed=3), amount=0.05, freq=7, octaves=4, seed=4)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.1, seed=5)
white = mix(mix("#cfcdc8", "#ebe9e3", 0.6 * r + 0.4 * d.tone), "#8f9396", vein.smoothstep(0.66, 1) * veins)
black = mix("#1f1f21", "#38383a", d.tone)
joint = mix("#8d8a84", "#aeaaa2", d.tint)
material(relief=0.0025, tile_size=0.6, base=surface(albedo=mix(joint, mix(white, black, t.dot), t.height),
    roughness=mix(0.86, 0.3 + 0.12 * d.tone, t.height), height=0.9 * t.height + 0.06 * r + 0.04 * d.height))
