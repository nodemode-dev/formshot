# Riveted mail, 12 cm across: iron rings through rings, flattened, each closed with a small rivet, black in the depths
@pixel(units=8, out="height id rivet")
def mail(x, y):
    best, me, rv = 0, 0, 0
    for k in range(5):
        j = floor(y * 1.5) + k - 2
        off = 0.5 * (abs(j) % 2)
        for m in range(3):
            i = floor(x - off) + m - 1
            dx, dy = x - i - off - 0.5, y - (j + 0.5) / 1.5
            r = hypot(dx, dy * 1.05)
            d = abs(r - 0.47) / 0.115
            if d < 1:
                s = 1 - 2 * (abs(j) % 2)
                z = 0.42 + 0.24 * dy / 0.5 * s + 0.1 * dx + 0.3 * sqrt(1 - d * d)
                if abs(j) % 2 > 0.5:
                    z = 0.42 - 0.24 * dy / 0.5 * 1.0 + 0.1 * dx + 0.3 * sqrt(1 - d * d)
                b = hypot(dx, dy + 0.46)
                if b < 0.1:
                    z += 0.12 * sqrt(1 - (b / 0.1) ** 2)
                if z > best:
                    best, me, rv = z, 1 + (i + 8) % 8 + 8 * ((j + 12) % 12), smoothstep(b, 0.1, 0.08)
    return best, me, rv
m    = mail()
rust = 0.3         # rust on the rings
r    = tile_random(m.id, seed=2).value
d    = fine_detail(id=m.id, size=0.02, specks=0.3, pits=0.35, seed=3)
on   = m.height.smoothstep(0.1, 0.25)
red  = (fbm(freq=9, octaves=7, gain=0.7, seed=4) - 0.75 + 0.5 * rust).smoothstep(0, 0.12) * on
iron = on.threshold(0.5) * (1 - red.threshold(0.5))
col  = mix(mix("#2c2822", mix("#8d8f91", "#b5b7b8", 0.5 * r + 0.5 * d.tone), on.threshold(0.5)), mix("#5c3420", "#8d5432", d.tone), red.threshold(0.5))
material(relief=0.045, tile_size=0.12, base=surface(albedo=col, metallic=iron, roughness=0.42 + 0.2 * d.tone + 0.25 * red, height=m.height + 0.03 * d.height * on))
