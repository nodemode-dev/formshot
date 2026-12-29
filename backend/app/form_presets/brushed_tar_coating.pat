# Brushed tar, 80 cm across: hot tar mopped on in thick sweeping laps, ridges of the brush set shiny, dull dusty skin between, pinholes and grit
dust = 0.4         # grey dust on the dull parts
@pixel(units=5, out="lap bris id")
def form(x, y):
    best, br, me = 0, 0, 0
    for k in range(5):
        for n in range(5):
            i, j = floor(x) + n - 2, floor(y) + k - 2
            c = (i + 5) % 5 + 5 * ((j + 5) % 5)
            a = -0.5 + 1.3 * rnd(c, 1, 853)
            dx, dy = x - i - rnd(c, 2, 860), y - j - rnd(c, 3, 867)
            u, v = dx * cos(a) + dy * sin(a), dy * cos(a) - dx * sin(a)
            v = v + 0.16 * (rnd(c, 4, 874) - 0.5) * u * u * 2
            w = 0.36 + 0.1 * rnd(c, 5, 881)
            L = 1.35
            e = min(w - abs(v) + 0.03 * noise(x, y, 0.2, 0.2, 888), (L - abs(u)) * 0.6 + 0.1 * noise(x, y, 0.15, 0.15, 895))
            if e > 0:
                h = 0.2 + rnd(c, 6, 902)
                q = v * 26 + 9 * rnd(c, 7, 909)
                f = q - floor(q)
                z = h + 0.25 * smoothstep(e, 0, 0.05)
                if z > best:
                    best, me = z, 1 + c
                    br = (0.5 - 0.5 * cos(6.2832 * f)) * (0.3 + 0.7 * rnd(floor(q) + 60, c, 916)) + 0.7 * smoothstep(abs(e - 0.045), 0.045, 0)
    return best, br, me
m    = form()
pin  = scatter(count=500, size=0.004, scale=(0.3, 1), softness=1, seed=923).height
grit = scatter(count=200, shape="chip", size=0.006, scale=(0.3, 1), seed=930)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=937)
r    = tile_random(m.id, seed=944).value
dull = (soft + 0.3 * r - 0.62).smoothstep(0, 0.2)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=951)
h    = 0.3 * m.lap + 0.35 * m.bris
material(relief=0.02, tile_size=0.8, base=surface(albedo=mix(mix(mix("#242221", "#3b3633", 0.5 * m.bris + 0.4 * d.tone), "#8a8278", dull * dust * 0.8), "#a39a8b", grit.height.threshold(0.3) * 0.8), metallic=0, roughness=0.12 + 0.45 * dull + 0.1 * d.tone, height=h - 0.12 * pin + 0.14 * grit.height + 0.02 * d.height))
