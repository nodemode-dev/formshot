# Copper pipe runs, 80 cm across: plumbing in parallel lines, brass clips and soldered sleeves, some pipes thick, some thin, on a chalky wall
age  = 0.45        # brown on the copper
@pixel(units=8, out="height id kind along")
def form(x, y):
    z, me, k = 0, 0, 0
    pos = [(0.9, 0.42), (2.15, 0.42), (3.2, 0.26), (3.95, 0.26), (5.1, 0.42), (6.2, 0.26), (7.15, 0.42)]
    for i, (cy, R) in enumerate(pos):
        v = y - cy
        s = fract((x + 8 * rnd(i, 1, 857)) / 8) * 8
        g = fract((x + 8 * rnd(i // 2, 2, 864)) / 4) * 4
        RR = R
        kd = 0
        if abs(s - 4) < 0.42:
            RR = R * 1.13 
            kd = 1
        if abs(g - 2) < 0.13:
            RR = R * 1.2
            kd = 2
        d = v / RR
        if abs(d) < 1:
            z = 0.25 + RR * sqrt(1 - d * d) * 1.5
            me, k = 1 + i, kd
        if abs(g - 2) < 0.13 and abs(v) > RR and abs(v) < RR + 0.3:
            z, me, k = 0.12 + 0.12 * smoothstep(hypot(g - 2, abs(v) - RR - 0.17), 0.09, 0.06), 20 + i, 2
    return z, me, k, x
m    = form()
r    = tile_random(m.id, seed=871).value
def is_(n):
    return (0.5 - abs(m.kind - n)).threshold(0)
on   = m.height.threshold(0.05)
draw = aniso_noise(scale=(4, 240), octaves=3, gain=0.75, seed=878)
soft = fbm(freq=6, octaves=9, gain=0.68, seed=885)
old  = (soft + 0.25 * r - 0.75 + 0.5 * age).smoothstep(0, 0.35)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, seed=892)
cu   = mix(mix("#cb835c", "#efb48f", 0.5 * draw + 0.5 * r), "#946350", old * 0.85)
br   = mix("#b8934c", "#e6cc8b", 0.5 * d.tone + 0.5 * r)
wall = palette(colors=["#b9b1a2", "#c9c2b4", "#a79e8f"], size=0.2, seed=899) * (0.7 + 0.5 * d.tone)
material(relief=0.09, tile_size=0.8, base=surface(albedo=mix(wall, mix(cu, br, is_(2)), on), metallic=on, roughness=mix(0.9, 0.22 + 0.12 * draw + 0.24 * old, on), height=m.height + 0.02 * d.height * (1 - on) + 0.004 * draw))
