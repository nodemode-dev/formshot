# Durian husk, 20 cm across: olive and gold armour of thick pyramid spines, each with fine ridges and a dark sharp point
ripe = 0.5         # from green to gold
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=8, out="h id rel side")
def spines(x, y):
    n1, n2, who, ax, ay = 9, 9, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 8) % 8, (j + 8) % 8
            dx, dy = x - i - 0.5 * (j % 2) * 0.8 - 0.3 - 0.35 * rnd(a, b, 5831), y - j - 0.3 - 0.35 * rnd(a, b, 5832)
            r = hypot(dx, dy)
            if r < n1:
                n2, n1, who, ax, ay = n1, r, 1 + a + 8 * b, dx, dy
            elif r < n2:
                n2 = r
    rel = clamp(1 - n1 / max(0.5 * (n1 + n2), 0.001), 0, 1)
    th = atan2(ay, ax)
    f6 = abs(sin(2.5 * th + who))
    return rel ** 1.15 * (0.85 + 0.3 * rnd(who, 1, 5833)) * (0.86 + 0.14 * f6), who, rel, f6
s    = spines()
r    = tile_random(s.id, seed=5835).value
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.25, cracks=0.2, seed=5836)
soft = fbm(freq=3, octaves=5, seed=5837)
body = mix(mix("#5f6f2f", "#879248", r), mix("#a38a3c", "#c9ae5c", r), (ripe * 1.3 - 0.4 + 0.8 * (soft - 0.2)).clamp())
col  = mix(mix("#5a4a24", body, s.rel.smoothstep(0.0, 0.3)), "#4b3520", s.rel.smoothstep(0.78, 0.95) * 0.85) * (0.62 + 0.4 * d.tone + 0.25 * s.side)
material(relief=0.13 * (0.5 + depth), tile_size=0.2, base=surface(albedo=col, roughness=0.6 + 0.12 * d.tone, height=s.h + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
