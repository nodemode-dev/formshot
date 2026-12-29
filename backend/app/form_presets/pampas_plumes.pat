# Pampas grass, 80 cm across: silky cream and rose-beige feather plumes leaning over one another, every one a cloud of fine hairs
rose = 0.4         # from cream to dusty rose
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=3, out="h id vein hair far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_hair = 0
    q_far = 0
    for lay in range(4):
        s = 5121 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -1.5708 + 1.8 * (rnd(a, b, s + 3) - 0.5), 1.0 + 0.15 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.5 * (rnd(a, b, s + 6) - 0.4) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        sd = 1 if v > 0 else 0
                        wide = 0.36 * smoothstep(q, 0.02, 0.3) * (1.02 - q) ** 0.55
                        fr = noise(u * 2 + 9 * rnd(a, b, s + 6), v * 2, 0.6, 0.6, 5125)
                        k = q * 11 - 3.2 * av - 2.2 * av * av + 0.5 * sd + 0.25 * fr
                        g = abs(k - round(k))
                        hz = k * 4.5 + 1.5 * fr
                        fr2 = 0.5 + 0.5 * sin(k * 7 + 3 * fr)
                        hr = 0.5 + 0.5 * sin(6.2832 * hz)
                        e = (wide * (0.55 + 0.5 * hr * (0.35 + 0.65 * fr2)) - av) * 2
                        zz = 0.36 * (1 - (av / 0.4) ** 1.5) + 0.03 * (0.5 - g) + 0.03 * hr
                        w = smoothstep(g, 0.33, 0.5)
                        if e > 0:
                            z = 0.1 + 0.18 * lay + 0.7 * 0.18 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_hair = hr
                                q_far = av
    return best, me, ve, q_hair, q_far
fz   = scratches(count=5000, length=(0.015, 0.05), width=0.0014, angle=-70, angle_spread=110, curve=0.5, seed=5135)
f    = foliage()
r, s = tile_random(f.id, seed=5141).value, tile_random(f.id, seed=5142).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5143)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5144)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#cdb891"), (0.5, "#dccdab"), (1, "#eae0c8")]), ramp(s, [(0, "#b98d84"), (0.5, "#cda69a"), (1, "#dfc3b4")]), rose) * (0.82 + 0.3 * f.hair)
col  = mix(col, "#9a7f60", f.vein * 0.15) * (0.4 + 0.65 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#f0e9d8", fz * 0.65)
base = surface(albedo=mix(mix("#3f3524", "#7a6a48", g), col, on), roughness=mix(0.92, 0.75, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.05 * fz, on))
material(relief=0.11 * (0.5 + depth), tile_size=0.8, base=base)
