# Persimmon bark, 40 cm across: dark bark cracked into small square blocks in rows like the back of an alligator, orange deep in the cracks

orange = 0.5       # orange in the cracks
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=10, out="d id")
def blocks(x, y):
    px = x + 0.34 * fbm(x, y, 2.2, 2.6, 731, 5)
    py = y + 0.34 * fbm(x, y, 2.4, 2, 732, 5)
    i = floor(px)
    a = (i + 40) % 10
    q = py * 0.8 + 0.8 * rnd(a, 0, 733)
    q = py + rnd(a, 0, 733)
    j = floor(q)
    b = (j + 40) % 10
    cut0, cut1 = 0.35 * (rnd(a, b, 734) - 0.5), 0.35 * (rnd(a, (b + 1) % 10, 734) - 0.5)
    t = q - j
    ex = min(px - i, 1 - px + i)
    ey = min(abs(t - cut0), abs(t - 1 - cut1))
    me = 1 + a + 10 * (b if t > cut0 else (b + 9) % 10)
    if t > 1 + cut1:
        me = 1 + a + 10 * ((b + 1) % 10)
    return min(ex, ey), me
b    = blocks()
r    = tile_random(b.id, seed=735).value
d    = fine_detail(id=b.id, size=0.04, specks=0.4, pits=0.5, cracks=0.6, seed=736)
f    = broken_plates(size=0.03, smallest=0.006, stretch=1.2, stray=1, amount=0.8, seed=737)
k    = (b.d + 0.05 * (d.height - 0.5)).smoothstep(0.03, 0.26)
col  = palette(id=b.id, colors=[(0, "#4d4640"), (0.4, "#645c53"), (0.8, "#7c7468"), (1, "#8a8b7a")], size=0.04, seed=738) * (0.4 + 0.3 * k + 0.7 * d.tone)
low  = mix("#2a211b", mix("#7a4522", "#a8662f", d.tint), orange * 0.8)
material(relief=0.045 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix(low, col, k.smoothstep(0.1, 0.5)), roughness=0.9, height=k * (0.7 + 0.3 * r) + 0.12 * f.height * k + 0.05 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
