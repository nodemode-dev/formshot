# Sawn stump, 60 cm across: growth rings round an off-centre heart, drying checks, chainsaw arcs, darker heartwood
check = 0.5        # drying cracks
@pixel(units=1, out="r a")
def rings_(x, y):
    px, py = x - 0.5, y - 0.5
    qx, qy = abs(px), abs(py)
    r = (qx ** 2.4 + qy ** 2.4) ** 0.41667
    return r * 2, atan2(py, px) / 6.2832
t    = rings_()
slow = fbm(freq=4, octaves=5, gain=0.5, seed=1)
grow = t.r + 0.07 * (slow - 0.5) + 0.006 * fbm(freq=30, octaves=4, gain=0.6, seed=2)
f    = (grow * 26 + 1.6 * fbm(freq=2, octaves=2, seed=3)).fract()
late = f.smoothstep(0.35, 0.92) * (1 - f.smoothstep(0.93, 1))
@pixel(units=1, out="split")
def checks(x, y):
    best = 0
    a = t.a + 0.006 * fbm(x, y, 0.08, 0.08, 4)
    for k in range(22):
        c = (k + 0.7 * rnd(k, 1, 5)) / 22 - 0.5
        d = abs(a - c - round(a - c)) * 6.2832 * t.r * 0.5
        lo, hi = 0.08 + 0.5 * rnd(k, 2, 5), 0.35 + 0.6 * rnd(k, 3, 5)
        w = 0.0035 * rnd(k, 4, 5) * smoothstep(t.r, lo, lo + 0.15) * smoothstep(t.r, hi, hi - 0.2)
        best = max(best, smoothstep(d, w * 1.3 + 0.0001, w * 0.5) * (w > 0.0004))
    return best
c    = checks().split * (0.3 + check)
saw  = warp(waves(shape="sine", freq=(9, 34)), amount=0.05, freq=2, octaves=1, seed=6)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=7)
heart = (0.62 - grow).smoothstep(-0.03, 0.05)
wood = mix(mix("#cfa36c", "#a06c3c", late * 0.8), mix("#a8683c", "#7a4425", late * 0.8), heart) * (0.6 + 0.8 * d.tone)
material(relief=0.006, tile_size=0.6, base=surface(albedo=mix(wood, "#1f130b", c.clamp()), roughness=0.82, height=0.7 + 0.08 * saw + 0.07 * late + 0.1 * d.height - 0.6 * c.clamp()))
