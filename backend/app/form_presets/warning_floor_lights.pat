# Warning floor, 2 m across: black deck tiles inside chevron borders, amber arrows lit one after the other, raised grip bars, grime in the grooves
lit  = 0.6         # brightness of the arrows
@pixel(units=4, out="z chev arrow_ dk")
def warn(x, y):
    x = x + 1
    i = floor(x / 2)
    px, py = x - 2 * i - 1, y
    m = abs(px)
    z, ch, ar, dk = 0.5, 0, 0, 0
    if m > 0.72:
        q = (y + (m - 0.72) * 1.0) * 2.5
        ch = 1 + (q - floor(q) > 0.5)
        z = 0.56 - 0.2 * smoothstep(m, 0.985, 0.995) - 0.2 * smoothstep(m, 0.735, 0.725)
    else:
        j = floor(y)
        v = y - j - 0.5
        q = v + 0.55 * m - 0.12
        ar = smoothstep(abs(q), 0.115, 0.1) * smoothstep(m, 0.5, 0.485)
        rim = smoothstep(abs(q), 0.16, 0.145) * smoothstep(m, 0.55, 0.535)
        ph = 0.35 + 0.65 * ((j % 4) / 3)
        ar *= ph
        g = y * 12
        k = px * 5
        bar = smoothstep(max(abs(k - floor(k) - 0.5) * 0.5, abs((g + 1 * floor(k)) / 2 - floor((g + 1 * floor(k)) / 2) - 0.5)), 0.2, 0.16)
        z = 0.42 + 0.14 * bar * (1 - rim) + 0.02 * rim
        dk = 1 - rim
        z -= 0.2 * smoothstep(abs(abs(v) - 0.5), 0.02, 0.008)
    return z, ch, ar, dk
s    = warn()
soft = fbm(freq=5, octaves=8, gain=0.64, seed=1451)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1452)
occ  = cavity(s.z, radius=0.008, strength=6)
sc   = scratches(count=260, length=(0.02, 0.18), width=0.0013, angle_spread=80, angle=90, breakup=0.4, seed=1453)
bare = (soft + 0.4 * sc + 0.2 * fine - 0.86).smoothstep(0, 0.03).threshold(0.5) * s.chev.clamp()
yel  = mix("#e0ae28", "#2b2b2d", (s.chev - 1).clamp())
deck = mix("#35373a", "#54565a", 0.6 * soft + 0.4 * fine)
col  = mix(deck, yel, s.chev.clamp()) * (0.82 + 0.25 * fine)
col  = mix(col, "#5a5048", (1 - occ) * 0.5)
material(relief=0.016, tile_size=2.0, base=surface(albedo=mix(mix(col, "#a9acae", bare), mix("#8a5a1c", "#ffd488", s.arrow_), s.arrow_.smoothstep(0.02, 0.1)), roughness=0.5 + 0.16 * fine + 0.1 * sc - 0.14 * bare, height=s.z - 0.01 * sc - 0.02 * bare, metallic=bare, emissive="#ff9a1f" * s.arrow_.pow(1.5) * lit * 5))
