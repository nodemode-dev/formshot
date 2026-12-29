# Waterfall curtain, 4 m across: sheet of falling water torn into white strands and arrowheads, dark wet rock between
flow_ = 0.55       # how much water comes down
@pixel(units=8, out="w head rockh")
def fall(x, y):
    best, hd = 0, 0
    X = x + 0.16 * noise(x, y, 1.2, 2.6, 211) + 0.04 * noise(x, y, 0.3, 0.7, 212)
    for k in range(3):
        n = 8 * (k + 1) + 4 * k
        for i in range(-1, 2):
            g = floor(X * n / 8) + i
            m = g % n
            cx = (g + 0.5 + 0.6 * (rnd(m, k, 213) - 0.5)) * 8 / n
            f = y / 8 * (2 + k) + rnd(m, k, 214)
            j = floor(f)
            f -= j
            s = (0.35 + 0.65 * rnd(m, (j % (2 + k)) + 5 * k, 215)) * 8 / n
            wd = s * (0.18 + 0.62 * f) * smoothstep(f, 1.0, 0.9)
            d = abs(X - cx) / (wd + 0.001)
            z = smoothstep(d, 1, 0.25) * (0.35 + 0.65 * f)
            if z > best:
                best, hd = z, f
    return best, hd, 0
s    = fall()
fil  = warp(aniso_noise(scale=(150, 7), octaves=4, gain=0.65, seed=216), amount=0.012, freq=5, octaves=3, seed=217)
fil2 = aniso_noise(scale=(50, 5), octaves=3, gain=0.6, seed=218)
veil = (s.w * 0.55 + 0.75 * fil + 0.6 * fil2 - 0.98 + 0.55 * flow_).smoothstep(0, 0.5)
spr  = fbm(freq=70, octaves=5, gain=0.9, seed=219)
rk   = broken_plates(size=0.2, stretch=1.6, amount=0.8, small=0.5, seed=220)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, seed=221)
rock = mix("#33383a", "#565b57", d.tone) * (0.7 + 0.6 * rk.height)
rock = mix(rock, "#4c5a34", (fbm(freq=6, octaves=7, gain=0.65, seed=222) - 0.55).smoothstep(0, 0.08) * 0.6)
wh   = mix("#7fa3ad", "#f0eee8", (veil * 0.45 + 1.1 * (fil - 0.3) + 0.25 * s.w + 0.1 * spr).clamp())
material(relief=0.06, tile_size=4, base=surface(albedo=mix(rock, wh, veil), roughness=mix(0.16, 0.38, veil), height=0.4 * rk.height * (1 - veil) + 0.5 * veil * (0.5 + 0.5 * s.w) + 0.16 * fil * veil))
