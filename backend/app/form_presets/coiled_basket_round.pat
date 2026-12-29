# Coiled basket, 50 cm across: grass coils wound outward from the centre and wrapped with sewn stitches, dark stepped star pattern, desert basketry
sheen = 0.3        # polish from use
@pixel(units=2, out="height id dark f")
def coils(x, y):
    p, q, big = x - 1, y - 1, 1
    r = hypot(p, q)
    if r > 0.985:
        p, q, big = 1 - abs(p), 1 - abs(q), 0
        r = hypot(p, q)
    a = atan2(q, p) / 6.2832 + 0.5
    n = floor(r * 17)
    b = r * 17 - n - 0.5
    lap = max(round((n + 0.5) * 5.6), 4)
    u = a * lap + 0.35 * b
    m = floor(u)
    f = u - m - 0.5
    h = sqrt(max(1 - (b / 0.52) ** 2, 0)) * (0.7 + 0.3 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    t = abs(((m + 0.5) / lap * 8) % 1 - 0.5) * 2
    s = 0
    if big > 0:
        if n > 3 and n < 9 and t < (n - 3) / 6.5:
            s = 1
        if n >= 9 and n < 14 and t < 1 - (n - 9) / 5.5 and t > 0.12:
            s = 1
        if n == 15:
            s = 1
        if n == 16:
            s = floor(m / 3) % 2
    elif n % 3 == 2:
        s = 1
    return h, 1 + n * 120 + m + 5000 * big, s, f
k    = coils()
r    = tile_random(k.id, seed=881).value
d    = fine_detail(id=k.id, size=0.02, specks=0.3, pits=0.1, seed=882)
wrap = mix(mix("#b98f55", "#e0c48c", r), mix("#3a2a22", "#5c4030", r), k.dark) * (0.5 + 0.8 * d.tone) * (0.3 + 0.7 * k.height)
material(relief=0.014, tile_size=0.5, base=surface(albedo=wrap, roughness=0.75 - 0.25 * sheen * k.height + 0.12 * d.tone, height=k.height + 0.02 * d.height))
