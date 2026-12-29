# Bone wall, 1 m across: long bones packed end-on between rows of skull tops, ivory to tea brown, dust in the gaps
@pixel(units=6, out="height id marrow")
def bones(x, y):
    row = floor(y / 1.5)
    f = y - 1.5 * row
    if f < 0.62:
        i = floor(x / 0.75 + 0.5 * (row % 2))
        cx = (i + 0.5 - 0.5 * (row % 2)) * 0.75
        a, b = (x - cx) / 0.37, (f - 0.34) / 0.36
        e = 1 - a * a - b * b + 0.06 * noise(x, y, 0.2, 0.2, 3)
        if e > 0:
            sut = smoothstep(abs(a + 0.12 * sin(b * 14)), 0.05, 0.015) * 0.06
            return 0.35 + 0.6 * sqrt(e) - sut, 1 + (i + 8) % 8 + 40 * row, 0
        return 0.05, 0, 0
    best, me, mw = 0.04, 0, 0
    u, v = x / 0.3, (f - 0.62) / 0.29
    for m in range(3):
        for n in range(3):
            i, j = floor(u) + m - 1, floor(v) + n - 1
            if j >= 0 and j < 3:
                q = (i + 20) % 20
                px = (u - i - 0.5 - 0.3 * (rnd(q, j + 9 * row, 4) - 0.5)) * 0.3
                py = (v - j - 0.5 - 0.3 * (rnd(q, j + 9 * row, 5) - 0.5)) * 0.29
                an = 3 * rnd(q, j + 9 * row, 6)
                a, b = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                r1, r2 = hypot(a - 0.055, b) / 0.092, hypot(a + 0.055, b) / 0.092
                e = 1 - min(r1, r2) ** 2
                if e > 0:
                    h = 0.3 + 0.35 * rnd(q, j + 9 * row, 7) + 0.22 * sqrt(e)
                    if h > best:
                        best, me, mw = h, 200 + q + 20 * j + 60 * row, smoothstep(min(r1, r2), 0.3, 0.1) * (rnd(q, j + 9 * row, 8) > 0.6)
    return best, me, mw
b    = bones()
old  = 0.5         # brown with age
r    = tile_random(b.id, seed=1).value
d    = fine_detail(id=b.id, size=0.03, specks=0.35, pits=0.4, cracks=0.35, seed=2)
soft = fbm(freq=7, octaves=7, gain=0.65, seed=3)
bone = ramp((0.5 * r + 0.4 * soft + 0.5 * (old - 0.5)).clamp(), [(0, "#e8dcc2"), (0.4, "#cdb990"), (0.7, "#a68a5f"), (1, "#7a5f40")]) * (0.55 + 0.9 * d.tone)
gap  = b.height.smoothstep(0.32, 0.08)
material(relief=0.085, tile_size=1.0, base=surface(albedo=mix(mix(bone, "#4a3726", b.marrow * 0.7), "#2a2019", gap), roughness=0.72, height=b.height - 0.1 * b.marrow + 0.02 * d.height))
