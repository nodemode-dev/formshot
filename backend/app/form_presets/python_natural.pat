# Python skin, 30 cm across: small lapped diamonds, brown saddles edged in black on straw and cream
gloss = 0.6        # shine of the scales
@pixel(units=40, out="height id tip across")
def lapped(x, y):
    best, me, tp, ac = 0, 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - i - off - 0.5, y - j
        w = 0.5 * (1 - abs(dy - 0.55) ** 1.6 / 0.95)
        e = w - abs(dx)
        if e > 0 and dy > -0.3 and dy < 1.45:
            h = 0.3 + 0.5 * (dy + 0.3) / 1.75 + 0.2 * smoothstep(e, 0, 0.14)
            if h > best:
                best, me, tp, ac = h, 1 + (i + 40) % 40 + 40 * ((j + 40) % 40), dy, dx
    return best, me, tp, ac
s    = lapped()
r    = tile_random(s.id, seed=2).value
zone = warp(max(repeat(shape(shape="ellipse", size=(0.62, 0.8)).sdf * -1, count=2), -1), amount=0.05, freq=5, octaves=4, seed=3)
saddle = zone.smoothstep(-0.01, 0.0)
line = (0.022 - abs(zone - 0.002)).smoothstep(0, 0.008)
eye  = zone.smoothstep(0.1, 0.115)
soft = fbm(freq=7, octaves=6, gain=0.65, seed=4)
d    = fine_detail(id=s.id, size=0.01, specks=0.3, pits=0.1, seed=5)
straw = mix("#c5ad7d", "#e9dcb8", 0.6 * r + 0.4 * soft)
brown = mix("#6b4526", "#946539", 0.6 * r + 0.4 * soft)
col  = mix(mix(mix(straw, brown, saddle), "#b08a55", eye), "#211812", line) * (0.65 + 0.7 * d.tone)
material(relief=0.007, tile_size=0.3, base=surface(albedo=mix("#2a2018", col, s.height.smoothstep(0.1, 0.35)), roughness=0.6 - 0.4 * gloss + 0.14 * d.tone, height=s.height + 0.03 * d.height))
