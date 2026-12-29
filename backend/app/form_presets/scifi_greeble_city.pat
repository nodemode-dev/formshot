# Greeble trench, 3 m across: dense blocks, ducts, stacked boxes and slots of every size on a grey machine deck, a few sand and rust ones
busy = 0.6         # how crowded it is
@pixel(units=8, out="height id rm")
def greeb(x, y):
    best, me, rr = 0.1, 0, 0.2
    for s in range(4):
        c = 4 / 2 ** s
        for k in range(2):
            ox, oy = 0.37 * c * k, 0.61 * c * k
            i, j = floor((x + ox) / c), floor((y + oy) / c)
            n = 8 / c
            a, b = i % n, j % n
            q = 10 * s + 30 * k
            if rnd(a, b, 1201 + q) < 0.35 + 0.5 * busy:
                px, py = x + ox - (i + 0.5) * c, y + oy - (j + 0.5) * c
                w, z = c * (0.18 + 0.28 * rnd(a, b, 1202 + q)), c * (0.18 + 0.28 * rnd(a, b, 1203 + q))
                e = min(w - abs(px), z - abs(py))
                if e > 0:
                    t = rnd(a, b, 1204 + q)
                    hh = (0.62 - 0.1 * s) * (0.35 + 0.65 * rnd(a, b, 1205 + q)) + 0.16 * s
                    hh -= 0.04 * smoothstep(e, 0.05, 0.0)
                    if t < 0.3:
                        f = px / c * 9
                        hh -= 0.1 * smoothstep(abs(f - floor(f) - 0.5), 0.22, 0.3) * (e > 0.05 * c)
                    elif t < 0.45:
                        hh += 0.08 * smoothstep(e, 0.08 * c, 0.1 * c)
                    elif t < 0.6 and w < z:
                        hh += 0.4 * w * (sqrt(max(1 - (px / w) ** 2, 0)) - 0.5)
                    if hh > best:
                        best, me, rr = hh, 1 + a + 16 * b + 300 * s + 2000 * k, e
    return best, me, rr
s    = greeb()
r    = tile_random(s.id, seed=1206).value
d    = fine_detail(id=s.id, size=0.02, specks=0.3, pits=0.2, seed=1207)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=1208)
occ  = cavity(s.height, radius=0.02, strength=4)
col  = ramp(r, [(0, "#8b9094"), (0.3, "#a2a6a8"), (0.55, "#70767c"), (0.8, "#b3a488"), (0.93, "#9a5a3c")], interpolation="constant") * (0.65 + 0.6 * d.tone)
wear_ = (0.05 - s.rm).smoothstep(0, 0.03) * soft.smoothstep(0.45, 0.6)
material(relief=0.05, tile_size=3.0, base=surface(albedo=mix(mix("#33363a", col, occ.smoothstep(0.35, 0.95)), "#c4c6c4", wear_ * 0.6), roughness=0.46 + 0.18 * d.tone + 0.12 * (1 - occ), height=s.height + 0.008 * d.height))
