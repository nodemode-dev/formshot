# Kapok trunk, 60 cm across: young silk-cotton trunk, grey-green and streaked, studded with fat conical thorns ringed like limpets

thorns = 0.7       # how many thorns
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="cone id ring")
def spikes(x, y):
    best, me, rg = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 6) % 6, (j + 6) % 6
            if rnd(a, b, 611) < 0.25 + 0.75 * thorns:
                dx, dy = x - i - 0.2 - 0.6 * rnd(a, b, 612), y - j - 0.2 - 0.6 * rnd(a, b, 613)
                c = 0.22 + 0.24 * rnd(a, b, 614)
                r = hypot(dx, dy * (0.8 + 0.2 * rnd(a, b, 615))) + 0.03 * noise(x, y, 0.2, 0.2, 616)
                h = 1 - hypot(dx, dy + 0.12 * (1 - r / c)) / c
                if h > best:
                    best, me, rg = h, 1 + a + 6 * b, h * c
    return best, me, rg
s    = spikes()
line = warp(aniso_noise(scale=(26, 3), octaves=5, gain=0.65, seed=617), amount=0.05, freq=3, seed=618)
soft = fbm(freq=4, octaves=6, seed=619)
rg   = (sin(s.ring * 95) * 0.5 + 0.5) * s.cone.smoothstep(0, 0.1) * (1 - s.cone.smoothstep(0.7, 0.95))
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, cracks=0.2, seed=620)
skin = mix(mix("#7f8674", "#a1a591", soft), mix("#5f7a45", "#84995f", d.tint), line.smoothstep(0.5, 0.68) * 0.8) * (0.65 + 0.65 * d.tone)
horn = mix(mix("#8b7a68", "#b7a692", d.tone), "#54463c", rg * 0.45)
on   = s.cone.smoothstep(0.03, 0.12)
tip  = s.cone.smoothstep(0.72, 0.95)
material(relief=0.07 * (0.5 + depth), tile_size=0.6, base=surface(albedo=mix(mix(skin, horn, on), "#3d322b", tip * 0.8), roughness=0.72 - 0.25 * tip, height=0.9 * s.cone.pow(0.85) + 0.05 * line + 0.03 * rg + 0.02 * d.height + 0.05 * soft), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
