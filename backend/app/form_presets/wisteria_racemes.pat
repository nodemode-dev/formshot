# Wisteria, 80 cm across: long hanging clusters of lilac pea flowers, dark at the tips and pale above, feathery young leaves between
mauve = 0.5        # from white to deep mauve
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@helper
def bunch(px, py):
    top, who = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(px / 5) + m - 1, floor(py / 10) + n - 1
            a, b = (i + 4) % 4, (j + 2) % 2
            cx, cy = 5 * (i + 0.3 + 0.4 * rnd(a, b, 5201) + 0.5 * (b % 2)), 10 * (j + 0.35 * rnd(a, b, 5202) + 0.35 * (a % 2))
            q = (py - cy) / 11
            if q > 0 and q < 1:
                wd = 2.3 * min(1, 5 * q + 0.35) * (1.02 - q) ** 0.65
                r = abs(px - cx - 0.6 * q * q * (rnd(a, b, 5203) - 0.5)) / wd
                if r < 1:
                    k = 0.25 + 0.6 * sqrt(1 - r * r) + 0.3 * rnd(a, b, 5204)
                    if k > top:
                        top, who = k, 1 + a + 4 * b + 0.99 * q
    return top, who
@pixel(units=20, out="h id vein far keel")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_far = 0
    q_keel = 0
    kl = 0
    for lay in range(2):
        s = 5211 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 80) % 20, (j + 80) % 20
                hd, hw = bunch(px - (px - i - 0.5), py - (py - j - 0.5))
                if rnd(a, b, s) < (1 if hd > 0.1 else 0):
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.3 * (rnd(a, b, s + 3) - 0.5) + 0.5 * sin(3 * i), 0.72 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        e = max(1 - hypot(u * 1.05 + 0.1, v * 1.25), 0) * 0.6
                        e2 = 1 - hypot((u - 0.42) / 0.5, v / 0.36)
                        kl = 0
                        if e2 > 0:
                            e, kl = 0.3, 1
                        w = 1 if e2 <= 0 and u > -0.1 and abs(v) < 0.3 and u < 0.12 else 0
                        zz = 0.16 * kl * sqrt(max(e2, 0)) + 0.1 * abs(v)
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz + 0.75 * hd
                            if z > best:
                                best, me, ve = z, 1 + a + 20 * b + 400 * lay, w
                                q_far = hw
                                q_keel = kl
    return best, me, ve, q_far, q_keel
w    = flowers()
wr   = tile_random(w.id, seed=5225).value
down = fract(w.far)
@pixel(units=6, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(4):
        s = 5231 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.9 * (rnd(a, b, s + 3) - 0.5), 0.9 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.3 * sin(3.1416 * clamp(q, 0, 1) ** 0.9) ** 0.75
                        e = (wide - abs(v))
                        k = q * 7 - abs(v) * 5
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.17 * lay + 0.7 * 0.17 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
    return best, me, ve
f    = foliage()
r    = tile_random(f.id, seed=5251).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5253)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5254)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#4a7430"), (0.6, "#6f9a40"), (1, "#a5bd62")])
col  = mix(col, "#c2cf98", f.vein * 0.35) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.5 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.11 * (0.5 + depth), tile_size=0.8, base=base, layers=[
    layer("racemes", surface(albedo=mix(ramp((0.35 * down + 0.3 * wr + 0.9 * mauve - 0.2 + 0.25 * w.keel).clamp(), [(0, "#e6e0ea"), (0.4, "#b9a3d8"), (0.75, "#8a6cbc"), (1, "#5d4096")]), "#e3d98a", w.vein * 0.7) * (0.55 + 0.5 * w.h.smoothstep(0.2, 1.1)), roughness=0.55, height=0.4 + 0.55 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
