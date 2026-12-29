# Custard apple, 12 cm across: pale green knobs packed like the scales of a fat cone, powdery bloom on top and dark lines between
spots = 0.35       # black marks of ripeness
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id r")
def scale_rows(x, y):
    best, me = 0, 0
    q_r = 0
    yy = y * 1.2
    for k in range(4):
        j = floor(yy) + k - 2
        off = 0.5 * ((j + 24) % 2)
        for m in range(2):
            i = floor(x - off) + m
            a, b = (i + 20) % 5, (j + 24) % 6
            dx, dy = x - i - off, yy - j - 0.5
            r1, r2 = rnd(a, b, 5861), rnd(a, b, 5862)
            e, z = 0, 0
            r = hypot(dx / 0.56, (dy + 0.02) / 0.68)
            r = r + 0.03 * noise(x, y, 0.3, 0.3, 5863)
            e = 1 - r
            z = 0.85 * (1 - r ** 1.9) + 0.1 * dy + 0.1 * r1
            if e > 0 and z > best:
                best, me = z, 1 + a + 5 * b
                q_r = r
    return best, me, q_r
s    = scale_rows()
r    = tile_random(s.id, seed=5865).value
soft = fbm(freq=7, octaves=6, gain=0.62, seed=5866)
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.25, seed=5867)
pore = worley(scale=60, bend=0.5, seed=5868).border.smoothstep(0, 0.35)
body = mix(mix("#7f9f55", "#a9bf78", r), "#cdd8b8", (1 - s.r).smoothstep(0.1, 0.8) * soft.smoothstep(0.35, 0.6) * 0.8) * (0.4 + 0.45 * (1 - s.r).smoothstep(0, 0.5) + 0.12 * pore + 0.35 * d.tone)
mark = colonies(size=0.03, levels=3, amount=0.05 + 0.6 * spots, edge=0.7, seed=5869)
col  = mix(mix(body, "#4a3a2a", mark.mask * 0.8), "#c9b06a", s.r.smoothstep(0.88, 1.0) * 0.25)
material(relief=0.1 * (0.5 + depth), tile_size=0.12, base=surface(albedo=mix("#3f4a26", col, s.h.smoothstep(0.02, 0.22)), roughness=0.62, height=s.h + 0.02 * pore + 0.015 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
