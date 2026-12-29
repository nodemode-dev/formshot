# Beaver tail, 12 cm across: flat leathery scales in brick-like rows, dark grey, a stray hair at each edge
wet = 0.5          # wet shine
@pixel(units=1, out="height id edge")
def rows(x, y):
    v = y * 15 + 0.22 * noise(x, y, 0.12, 0.1, 711)
    j = floor(v)
    b = v - j
    u = x * 11 + rnd(j % 15, 1, 712) * 3 + 0.2 * noise(x, y, 0.08, 0.08, 713)
    i = floor(u)
    a = u - i
    n = i % 11
    cut = rnd(n, j % 15, 714)
    half = 1 + n + 11 * (j % 15)
    e = min(min(a, 1 - a) * 0.75, min(b, 1 - b))
    if cut > 0.6:
        e = min(e, abs(a - 0.5) * 0.75)
        half += 200 * (a > 0.5)
    e += 0.03 * noise(x, y, 0.02, 0.02, 715)
    return smoothstep(e, 0.03, 0.2) * (0.75 + 0.25 * b), half, e
s    = rows()
r    = tile_random(s.id, seed=721).value
d    = fine_detail(id=s.id, size=0.02, specks=0.4, pits=0.2, seed=722)
hair = scratches(count=260, length=(0.02, 0.045), width=0.0014, angle=90, angle_spread=30, curve=0.4, seed=723)
on   = s.height.smoothstep(0.1, 0.4)
col  = mix("#8a7a6c", mix("#3e3b3b", "#625c58", r) * (0.55 + 0.9 * d.tone), on)
material(relief=0.022, tile_size=0.12, base=surface(albedo=mix(col, "#a07a52", hair * 0.6), roughness=(0.65 - 0.4 * wet * on + 0.2 * d.tint).clamp(0.1, 1), height=s.height + 0.08 * d.height + 0.08 * hair))
