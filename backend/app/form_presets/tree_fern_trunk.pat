# Tree fern trunk, 50 cm across: spirals of oval frond scars with a dotted horseshoe in each, black root fibre matted between

@pixel(units=4, out="disc id mark")
def scars(x, y):
    q = y * 6 / 4
    best, me, mk = 0, 0, 0
    for n in range(3):
        j = floor(q) + n - 1
        i = floor(x - 0.5 * (j % 2))
        for m in range(2):
            k = i + m - 0
            a, b = (k + 8) % 4, (j + 12) % 6
            dx = x - 0.5 * (j % 2) - k - 0.5 + 0.04 * noise(x, y, 0.4, 0.4, 781) - 0.1 * (rnd(a, b, 782) - 0.5)
            dy = (q - j - 0.5) * 0.6667 + 0.04 * noise(x, y, 0.4, 0.4, 783)
            r = hypot(dx / 0.33, dy / 0.45)
            if 1 - r > best:
                best, me = 1 - r, 1 + a + 4 * b
                th = atan2(dx, dy + 0.02)
                ring = abs(hypot(dx / 0.33, (dy + 0.02) / 0.45) - 0.55)
                dots = smoothstep(abs(sin(th * 5)), 0.3, 0.75)
                mk = smoothstep(ring, 0.13, 0.05) * dots * smoothstep(abs(th), 2.7, 2.4)
    return best, me, mk
hairy = 0.6        # root fibre over the scars
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
s    = scars()
r    = tile_random(s.id, seed=784).value
hair = scratches(count=2600, length=(0.05, 0.18), width=0.0022, angle=90, angle_spread=70, curve=0.7, profile="round", rough=0.6, seed=785)
d    = fine_detail(id=s.id, size=0.04, specks=0.35, pits=0.4, cracks=0.4, seed=786)
rim  = s.disc.smoothstep(0, 0.05) * (1 - s.disc.smoothstep(0.1, 0.24))
on   = (s.disc - 0.12 * hairy * hair).smoothstep(0.01, 0.06)
face = mix(mix("#8a6b4a", "#b8966b", 0.5 * r + 0.5 * d.tint), "#33241a", s.mark * 0.85) * (0.5 + 0.8 * d.tone)
face = mix(face, "#d0b58c", rim * 0.5)
root = mix("#241c17", "#6b5240", hair.pow(1.3))
material(relief=0.05 * (0.5 + depth), tile_size=0.5, base=surface(albedo=mix(root, face, on), roughness=0.9, height=mix(0.12 + 0.4 * hair, 0.42 + 0.35 * rim - 0.14 * s.mark + 0.06 * d.height, on)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
