# Cement tile, 1.2 m across: a Moorish trellis, pigment worn matt by feet, hairline joints
worn = 0.4         # how far feet have paled the pattern
@pixel(units=4, out="f height id")
def pattern(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    d = abs(cos(6.2832 * px) + cos(6.2832 * py)) * 0.5
    e = abs(sin(6.2832 * px) * sin(6.2832 * py))
    f = 1 * (abs(d - 0.32) < 0.09)
    f = max(f, 2 * (d > 0.86))
    e = 0.5 - max(abs(px), abs(py))
    return f, smoothstep(e, 0.004, 0.016), 1 + i + 4 * j
p    = pattern()
r    = tile_random(p.id, seed=2).value
d    = fine_detail(id=p.id, size=0.05, specks=0.4, pits=0.3, cracks=0.2, seed=3)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=4).smoothstep(0.38, 0.68)
ink  = ramp((p.f / 2).clamp(), [(0, "#cfe0dc"), (0.3, "#1f5a66"), (0.8, "#c8963c")], interpolation="constant") * (0.55 + 0.8 * d.tone + 0.12 * r)
ink  = mix(ink, "#b9b0a1", walk * worn * (0.4 + 0.6 * d.tone))
material(relief=0.0025, tile_size=1.2, base=surface(albedo=mix("#59534b", ink, p.height), roughness=mix(0.93, 0.74 - 0.22 * walk + 0.08 * d.tone, p.height), height=0.8 * p.height + 0.12 * d.height + 0.05 * r))
