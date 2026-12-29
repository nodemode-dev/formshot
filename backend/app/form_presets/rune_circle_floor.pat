# Rune circle floor, 2.4 m across: dark slabs cut with rings and marks that glow teal
glow  = 0.6        # brightness of the marks
@pixel(units=2, out="cut")
def marks(x, y):
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    r, a = hypot(px, py), (atan2(py, px) / 6.2832 + 0.5)
    best = min(min(abs(r - 0.44), abs(r - 0.33)), abs(r - 0.16))
    s = a * 18
    n = floor(s)
    f = s - n - 0.5
    rr = (r - 0.385) / 0.04
    if abs(rr) < 1:
        g = rnd(n % 18, 1, 5)
        best = min(best, abs(f) * r * 0.35 + 0.02 * (g > 0.7))
        if g < 0.45:
            best = min(best, abs(rr - 0.8 * (g * 4 - 1)) * 0.04 + 0.05 * (abs(f) > 0.28))
    t = a * 6
    ray = abs(t - round(t)) * r * 1.05
    if r > 0.16 and r < 0.33:
        best = min(best, ray)
    return smoothstep(best, 0.009, 0.004)
c    = marks()
t    = tiles(count=(2, 2), gap=0.006, bevel=0.005, height_var=0.2, seed=1)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, cracks=0.3, seed=2)
soft = fbm(freq=6, octaves=8, gain=0.66, seed=3)
col  = mix("#34363a", "#55585c", (0.5 * soft + 0.5 * d.tone)) * (0.4 + 0.6 * t.height)
material(relief=0.012, tile_size=2.4, base=surface(albedo=col, roughness=0.78, height=0.7 * t.height + 0.12 * soft + 0.08 * d.height - 0.3 * c, emissive="#3fe0c8" * (c * (0.5 + 0.8 * soft) * glow * 1.6)))
