# Cursed roots, 1.2 m across: gnarled black roots knotted over each other on ash soil, thorns and knuckles, sick green light underneath
light = 0.5        # light from below
@helper
def root(x, y, k):
    c = 0.75 * k + 0.85 * noise(x, y, 2.6, 1.8, 991 + 7 * k) + 0.3 * noise(x, y, 0.9, 0.8, 992 + 7 * k)
    return c
@pixel(units=6, out="height id a gr")
def roots(x, y):
    best, me, aa, gg = 0, 0, 9, 0
    for k in range(8):
        w = 0.1 + 0.26 * rnd(k, 1, 993) ** 1.5 + 0.07 * noise(x, y, 0.7, 0.7, 994 + k)
        p, q = x, y
        if k % 2 == 1:
            p, q = y, x
        c = p - root(x, y, k)
        c -= 6 * round(c / 6)
        d = c / w
        z = 0.35 + 0.28 * noise(x, y, 2.2, 2.2, 1003 + k) + 0.05 * k / 8
        if abs(d) < 1:
            g = 0.5 + 0.5 * sin(d * 7 + 2 * noise(x, y, 0.3, 0.9, 1015 + k))
            hh = z + 1.15 * w * sqrt(1 - d * d) + 0.02 * g
            if hh > best:
                best, me, aa, gg = hh, 1 + k, abs(d), g
        elif best == 0:
            aa = min(aa, abs(d))
    return best, me, aa, gg
s    = roots()
on   = s.height.smoothstep(0.05, 0.1)
d    = fine_detail(size=0.02, specks=0.4, pits=0.5, cracks=0.3, seed=1021)
kn   = scatter(density=on, count=260, shape="pebble", size=0.022, scale=(0.3, 1), softness=1, seed=1022)
soil = rocks(size=0.02, smallest=0.003, seed=1023)
r    = tile_random(s.id, seed=1024).value
bark = mix("#2b2628", "#5d5153", (0.55 * d.tone + 0.25 * s.gr + 0.2 * r).clamp())
bark = mix(bark, "#85787a", s.gr.smoothstep(0.85, 1) * 0.35)
under = (1 - s.a.smoothstep(1.0, 2.0)) * (1 - on)
ash  = mix("#4a4746", "#6f6a66", d.tone)
material(relief=0.08, tile_size=1.2, base=surface(albedo=mix(mix(ash, "#7faa3a", under * 0.35), bark, on), roughness=0.72 + 0.14 * d.tone, height=mix(0.14 * soil.height, s.height + 0.1 * kn.height + 0.03 * d.height, on), emissive="#7dff2a" * under.pow(2) * light * 1.5))
