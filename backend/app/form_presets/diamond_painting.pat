# Diamond painting, 8 cm across: square resin gems with thirteen facets pressed in tight rows, a pixel picture of petals in rose, violet and mint
gaps = 0.4         # gaps between the gems
@pixel(units=28, out="z id f t")
def gem(x, y):
    i, j = floor(x), floor(y)
    ii, jj = i % 28, j % 28
    a, b = x - i - 0.5 + 0.05 * (rnd(ii, jj, 2181) - 0.5), y - j - 0.5 + 0.05 * (rnd(ii, jj, 2182) - 0.5)
    m = max(abs(a), abs(b))
    w = 0.495 - 0.05 * gaps
    d = (abs(a) + abs(b)) * 0.7071
    k = max(m, d * 1.16)
    tb = 0.25
    s = floor(atan2(b, a) / 0.7854 + 0.5) % 8
    if d * 1.16 > m:
        s += 8
    z = min((w - m) / 0.1, 0.55) + 0.45 * smoothstep(k, w, tb)
    f = 0.5 + 0.5 * cos(s * 0.7854 + 0.4 + 2.3)
    if k < tb:
        f = 0.8
    if m > w:
        return 0, 0, 0, 0
    u, v = (i + 0.5) / 14 - floor((i + 0.5) / 14) - 0.5, (j + 0.5) / 14 - floor((j + 0.5) / 14) - 0.5
    r, t = hypot(u, v), atan2(v, u)
    p = 0.33 + 0.13 * cos(6 * t) - r
    o = floor(clamp(p * 9 + 0.5, 0, 3.99)) + 5 * (p < 0)
    if r < 0.09:
        o = 4
    return clamp(z, 0, 1), 1 + ii + 28 * jj, f, o
s    = gem()
r    = tile_random(s.id, seed=2183).value
hue  = ramp(s.t / 9, [(0, "#8a3f8e"), (0.0556, "#d04a82"), (0.1667, "#ea86a4"), (0.2778, "#f0bccc"), (0.3889, "#f0c23c"), (0.5, "#7fccb0")], interpolation="constant")
on   = s.z.smoothstep(0.02, 0.1)
material(relief=0.02, tile_size=0.08, base=surface(albedo=mix("#d8d4c8", hue * (0.6 + 0.5 * s.f + 0.12 * r), on), roughness=mix(0.7, 0.07 + 0.05 * r, on), height=mix(0.05, 0.3 + 0.6 * s.z + 0.06 * r, on)))
