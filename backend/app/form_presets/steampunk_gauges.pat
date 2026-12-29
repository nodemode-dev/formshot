# Steampunk gauges, 1 m across: wall of round pressure dials in brass rims on dark green panel, tick marks, red zones and needles at all angles
lit  = 0.3         # glow of the dials
@pixel(units=4, out="z rim face tick red need scr")
def dials(x, y):
    i, j = floor(x), floor(y)
    k = i % 4 + 4 * (j % 4)
    px, py = x - i - 0.5, y - j - 0.5
    R = 0.3 + 0.12 * floor(3 * rnd(k, 1, 1101)) / 2
    r, a = hypot(px, py), atan2(px, -py)
    rm = smoothstep(r, R + 0.045, R + 0.035) * smoothstep(r, R - 0.012, R - 0.002)
    fc = smoothstep(r, R, R - 0.005)
    n = 10 + 5 * floor(3 * rnd(k, 2, 1101))
    s = a / 4.7124 * n
    on = abs(a) < 2.4
    big = floor(s + 0.5) % 5 == 0
    q = r / R
    tk = smoothstep(abs(s - round(s)) * 4.7124 / n * r, 0.008 + 0.004 * big, 0.004) * (q < 0.9) * (q > 0.74 - 0.1 * big) * on
    tk = max(tk, smoothstep(abs(q - 0.55), 0.018, 0.008) * on)
    z0 = 0.9 + 0.9 * rnd(k, 3, 1101)
    rd = (a > z0) * (a < 2.36) * smoothstep(abs(q - 0.64), 0.055, 0.04)
    an = -2.1 + 4.2 * rnd(k, 4, 1101)
    u, v = px * sin(an) - py * cos(an), px * cos(an) + py * sin(an)
    nd = smoothstep(abs(v), 0.013 * (1.15 - u / R) + 0.004, 0.006 * (1.15 - u / R)) * (u > -0.09) * (u < 0.78 * R)
    nd = max(nd, smoothstep(r, 0.04, 0.032))
    c = hypot(0.5 - abs(px), 0.5 - abs(py))
    sc = sqrt(max(1 - (c / 0.06) ** 2, 0))
    z = 0.4
    if fc > 0:
        z = 0.3
    zz = 0.35 + 0.6 * sqrt(max(1 - ((r - R - 0.015) / 0.032) ** 2, 0)) * (rm > 0)
    return max(z, zz * (rm > 0)) + 0.06 * nd + 0.3 * sc, rm, fc, tk, rd, nd, sc
s    = dials()
soft = fbm(freq=6, octaves=6, seed=1102)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1103)
g    = max(s.rim, s.scr.smoothstep(0, 0.1)).threshold(0.5)
face = mix("#e4d6b0", "#efe6cc", soft) * (0.92 + 0.1 * fine)
face = mix(mix(face, "#b83428", s.red), "#2a2622", max(s.tick, s.need))
wall = mix("#2f4a3e", "#456455", (0.5 * soft + 0.5 * fine))
material(relief=0.035, tile_size=1.0, base=surface(albedo=mix(mix(wall, face, s.face), mix("#c0924a", "#e2bc74", fine), g), roughness=mix(mix(0.42 + 0.15 * fine, 0.1 + 0.08 * soft, s.face), 0.24 + 0.16 * fine, g), height=s.z + 0.01 * fine, metallic=g, emissive=face * s.face * (1 - g) * lit * 0.7))
