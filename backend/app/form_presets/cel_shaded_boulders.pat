# Inked boulders, 2 m across: faceted rocks with thick black outlines, three flat greys for light, middle and shade, short hatch marks
@pixel(units=5, out="d id dx dy")
def cel(x, y):
    near, bx, by, me = 9, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 5, j % 5
            px, py = i + 0 + 1 * rnd(u, v, 541) - x, j + 0 + 1 * rnd(u, v, 542) - y
            if hypot(px, py) < near:
                near, bx, by, me = hypot(px, py), px, py, 1 + u + 5 * v
    d = 9
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            px, py = i + 0 + 1 * rnd(u, v, 541) - x, j + 0 + 1 * rnd(u, v, 542) - y
            f = hypot(px - bx, py - by)
            if f > 0.0001:
                d = min(d, ((px + bx) * (px - bx) + (py + by) * (py - by)) / (2 * f))
    return d, me, -bx, -by
ink  = 0.5         # weight of the outline
c    = cel()
@pixel(units=5, out="d fold_")
def facet(x, y):
    me = c.id
    a = 6.2832 * rnd(me, 1, 543)
    best, two = 9, 9
    for k in range(5):
        b = a + 1.2566 * k + 0.7 * (rnd(me, k, 544) - 0.5)
        v = 0.5 + 0.35 * rnd(me, k, 545) - (cos(b) * c.dx + sin(b) * c.dy) * (0.7 + 0.7 * rnd(me, k, 546))
        if v < best:
            best, two = v, best
        elif v < two:
            two = v
    return min(best, 0.62), two - best
f    = facet()
hh   = f.d * c.d.smoothstep(0, 0.12)
lit  = (hh - hh.offset(shift=(0.004, 0.006))) * 9 + 0.5
brush = warp(fbm(freq=10, octaves=3, gain=0.45, seed=547), amount=0.03, freq=8, seed=548)
r    = tile_random(c.id, seed=549).value
tone = ramp(lit + 0.12 * (brush - 0.5), [(0, "#5d6a80"), (0.46, "#8f9cab"), (0.56, "#c8cfd0")], interpolation="constant")
tone = tone * mix("#f0dcc8", "#dfe8f0", r)
hat  = waves(shape="triangle", freq=(38, 38)).smoothstep(0.66, 0.74) * lit.smoothstep(0.42, 0.36) * brush.smoothstep(0.48, 0.52)
out_ = (0.02 + 0.05 * ink - c.d + 0.03 * (brush - 0.5)).smoothstep(0, 0.012)
inl  = (0.012 + 0.03 * ink - f.fold_).smoothstep(0, 0.015) * c.d.smoothstep(0.08, 0.14) * brush.smoothstep(0.42, 0.47) * (0.6 - f.d).smoothstep(0, 0.02)
material(relief=0.09, tile_size=2.0, base=surface(albedo=mix(tone, "#22222a", max(out_, max(inl, hat * 0.9))), roughness=0.8, height=1.2 * hh - 0.1 * out_))
