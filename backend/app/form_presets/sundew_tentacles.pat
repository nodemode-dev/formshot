# Sundew, 4 cm across: green paddles bristling with red stalks, each tipped with a clear sticky bead that glitters like dew
dew = 0.6          # size of the drops
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=7, out="h bead stalk")
def sticky(x, y):
    best, be, st = 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a, b = (i + 7) % 7, (j + 7) % 7
            ox, oy = i + 0.15 + 0.7 * rnd(a, b, 2931), j + 0.15 + 0.7 * rnd(a, b, 2932)
            t = 6.2832 * noise(ox, oy, 4, 4, 2933) * 1.2 + 1.3 * (rnd(a, b, 2934) - 0.5)
            ln = 0.6 + 0.7 * rnd(a, b, 2935)
            tx, ty = ox + ln * cos(t), oy + ln * sin(t)
            d, s = line(x, y, ox, oy, tx, ty)
            w = 0.075 - 0.03 * s
            if d < w:
                z = 0.2 + 0.45 * s + 0.1 * sqrt(1 - d * d / w / w)
                if z > best:
                    best, be, st = z, 0, s
            r = hypot(x - tx, y - ty) / (0.16 + 0.24 * dew * (0.6 + 0.4 * rnd(a, b, 2936)))
            if r < 1:
                z = 0.6 + 0.32 * sqrt(1 - r * r)
                if z > best:
                    best, be, st = z, r + 0.001, 1
    return best, be, st
t    = sticky()
soft = fbm(freq=4, octaves=5, seed=2941)
c    = worley(scale=22, bend=0.2, seed=2942)
d    = fine_detail(size=0.03, specks=0.3, pits=0.1, seed=2943)
skin = mix(mix("#7f9a35", "#b3c45a", soft), "#b5502f", fbm(freq=3, octaves=4, seed=2944).smoothstep(0.5, 0.7) * 0.6) * (0.7 + 0.2 * c.border.smoothstep(0, 0.4) + 0.4 * d.tone)
stal = mix("#b5342f", "#d8283a", t.stalk) * (0.8 + 0.4 * d.tone)
wet  = t.bead.smoothstep(0, 0.001)
clear = mix(mix("#b01c2c", "#e07a66", t.bead.smoothstep(0.2, 0.95)), "#f0e6dc", (0.2 - t.bead).smoothstep(0, 0.1) * 0.7)
on   = t.h.smoothstep(0.02, 0.1)
material(relief=0.1 * (0.5 + depth), tile_size=0.04, base=surface(albedo=mix(mix(skin, stal, on), clear, wet), roughness=mix(0.5, 0.05, wet), height=max(0.1 * soft + 0.03 * c.border.smoothstep(0, 0.4), t.h)))
