# Barrel cactus, 30 cm across: waxy upright ribs, woolly cushions in rows and stars of straw-coloured spines
wax  = 0.5         # blue-grey bloom on the ribs
@pixel(units=6, out="rib pad spine")
def cactus(x, y):
    i = floor(x)
    a = x - i - 0.5
    rib = cos(3.14159 * a)
    pad, sp = 0, 0
    for k in range(3):
        j = floor(y - 0.5 * (i % 2)) + k - 1
        cy = j + 0.5 + 0.5 * (i % 2)
        dx, dy = a, y - cy
        r = hypot(dx, dy)
        pad = max(pad, smoothstep(r + 0.02 * fbm(x, y, 0.1, 0.1, 3), 0.1, 0.05))
        me = i + 6 * ((j + 6) % 6)
        for n in range(9):
            an = 6.2832 * (n + 0.5 * rnd(me, n, 4)) / 9
            ln = 0.34 + 0.12 * rnd(me, n, 5)
            d, t = line(dx, dy, 0, 0, ln * cos(an), ln * sin(an))
            sp = max(sp, smoothstep(d, 0.008 + 0.014 * (1 - t), 0.002))
    return rib, pad, sp
c    = cactus()
soft = fbm(freq=8, octaves=6, gain=0.62, seed=1)
d    = fine_detail(size=0.02, specks=0.4, pits=0.25, seed=2)
skin = mix("#3f5f35", "#6f8c58", 0.5 * soft + 0.5 * c.rib) * (0.65 + 0.7 * d.tone)
skin = mix(skin, "#9db3a0", wax * soft.smoothstep(0.4, 0.7) * 0.6)
wool = mix("#b9ab8c", "#e2d8c0", fbm(freq=120, octaves=4, gain=0.9, seed=3))
col  = mix(mix(skin, wool, c.pad), mix("#c7a05c", "#f0dcae", d.tone), c.spine)
material(relief=0.055, tile_size=0.3, base=surface(albedo=col, roughness=0.45 + 0.15 * soft + 0.35 * c.pad, height=0.72 * c.rib + 0.1 * c.pad + 0.14 * c.spine + 0.02 * d.height))
