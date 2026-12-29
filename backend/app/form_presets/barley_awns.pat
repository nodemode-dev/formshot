# Barley field, 50 cm across: nodding two-rowed ears with long silky whiskers that all stream the same way in the wind
wind = 0.6         # how evenly it is combed
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein awn")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_awn = 0
    aa = 0
    for lay in range(7):
        s = 5031 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -0.5 + (3.2 - 2.6 * wind) * (rnd(a, b, s + 3) - 0.5), 1.0 + 0.15 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.25 * (rnd(a, b, s + 6) - 0.3) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        e = 0
                        sd = 1 if v > 0 else 0
                        if q < 0.52:
                            k = q * 26 - 2.4 * av + 0.5 * sd
                            g = k - floor(k)
                            wd = 0.085 * smoothstep(q, 0.03, 0.12) * smoothstep(q, 0.54, 0.4)
                            e = min((wd - av) * 5, 0.52 - abs(g - 0.5))
                            zz = 0.14 * (1 - (av / 0.09) ** 2) + 0.07 * sin(3.14 * g)
                            w = smoothstep(abs(g - 0.5), 0.35, 0.5)
                        fanw = 0.34 * (q - 0.1)
                        kk = v / max(fanw, 0.02) * 6
                        aw = abs(kk - round(kk)) * fanw / 6
                        if q > 0.16 and av < fanw and aw < 0.0085 * (1.15 - q) + 0.002 and q < 0.98 - 0.1 * rnd(round(kk) + 20, a, 5035) and e <= 0:
                            e, w, zz = 0.02, 0, 0.12
                            aa = 1
                        else:
                            aa = 0
                        if e > 0:
                            z = 0.1 + 0.12 * lay + 0.7 * 0.12 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_awn = aa
    return best, me, ve, q_awn
f    = foliage()
r, s = tile_random(f.id, seed=5051).value, tile_random(f.id, seed=5052).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5053)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5054)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#9a8a42"), (0.5, "#c2ab5e"), (1, "#ddcd8e")]), mix("#d3c48a", "#ece0b4", s), f.awn)
col  = mix(col, "#7a6430", f.vein * 0.5) * (0.35 + 0.7 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2f2a18", "#6a5f35", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.05 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
