# Walnuts in the shell, 20 cm across: wrinkled tan nuts with a raised seam round the middle, dimpled and grooved like little brains
wrinkles = 0.6     # depth of the wrinkles
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein seam")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_seam = 0
    for lay in range(2):
        s = 5741 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.45 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.45 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.12 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        rr = hypot(u * 1.0, v * 1.12) / 0.92
                        e = 1 - rr
                        d1, w1 = cells(u * 3 + 20 * rnd(a, b, s + 6), v * 1.7 + 20 * rnd(a, b, s + 7), 0.9, 5745)
                        gr = noise(u * 2.2 + 3 * rnd(a, b, s + 6), v * 1.0, 0.45, 0.45, 5746) + 0.5 * noise(u * 2.2 + 3 * rnd(a, b, s + 6), v, 0.2, 0.2, 5747)
                        cr = 1 - 2 * abs(gr)
                        sm = smoothstep(abs(v + 0.05 * sin(3 * u)), 0.1, 0.03)
                        w = smoothstep(cr, 0.6, 1.0) * (1 - sm)
                        zz = 0.72 * sqrt(max(1 - rr * rr, 0)) - 0.1 * wrinkles * w + 0.07 * sm
                        if e > 0:
                            z = 0.1 + 0.3 * lay + 0.7 * 0.3 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_seam = sm
    return best, me, ve, q_seam
f    = foliage()
r    = tile_random(f.id, seed=5761).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5763)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5764)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(0.6 * r + 0.4 * d.tint, [(0, "#a87f4c"), (0.5, "#c49c66"), (1, "#dcbb88")]), "#e0c493", f.seam * 0.4)
col  = mix(col, "#7a522c", f.vein * 0.75) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#241a10", "#4a3824", g), col, on), roughness=mix(0.92, 0.62, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.11, tile_size=0.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
