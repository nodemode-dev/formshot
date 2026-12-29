# Pufferfish skin, 15 cm across: taut leathery skin blown up tight, brown blots on sand yellow, a short pale spine in every star-shaped pucker
spines = 0.7       # length of the spines
@pixel(units=12, out="cone star id")
def prick(x, y):
    best, st, me = 0, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 12, j % 12
        dx, dy = x - i - 0.5 * (j % 2) - 0.25 - 0.25 * (rnd(u, v, 1521) - 0.5), y - j - 0.5 - 0.25 * (rnd(u, v, 1522) - 0.5)
        d = hypot(dx, dy)
        th = atan2(dy, dx) + 6 * rnd(u, v, 1523)
        c = (1 - d / 0.17)
        s = smoothstep(d, 0.52, 0.1) * (0.55 + 0.45 * cos(6 * th)) 
        if c > best:
            best, me = c, 1 + u + 12 * v
        st = max(st, s)
    return best, st, me
p    = prick()
soft = fbm(freq=5, octaves=5, gain=0.55, seed=1531)
blot = fbm(freq=9, octaves=3, gain=0.45, seed=1532)
fine = fbm(freq=90, octaves=5, gain=0.8, seed=1533)
skin = mix("#d9b86a", "#efdfae", soft)
skin = mix(skin, "#5a4026", (blot - 0.53).smoothstep(0, 0.035) * 0.9) * (0.78 + 0.35 * fine)
col  = mix(mix(skin, skin * 0.72, p.star * 0.7), "#f0e9d4", p.cone.smoothstep(0.05, 0.4))
material(relief=0.05, tile_size=0.15, base=surface(albedo=col, roughness=0.4 + 0.15 * fine, height=0.25 + 0.16 * p.star + (0.3 + 0.8 * spines) * p.cone.clamp().pow(1.5) + 0.04 * fine))
