# Curled mud flakes, 35 cm across: thin clay skin that dried into rolled shavings lying loose on a cracked pan
@pixel(units=6, out="h id lip roll")
def curl(x, y):
    h, me2, lip, roll = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 93) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 94) - 0.5)
            q, w = rnd(a, b, 95), rnd(a, b, 96)
            t = 0.0 + 6.283 * (rnd(a, b, 97) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            L, R = 0.24 + 0.24 * q, 0.07 + 0.075 * w
            e = max(abs(u) - L * (1 - 0.25 * v / R * (q - 0.5)), 0)
            c = abs(v + 0.05 * sin(u * 5 + 9 * q)) / R
            if c < 1 and e < 0.02 + 0.03 * noise(x, y, 0.08, 0.08, 91):
                z = 0.35 + (sqrt(1 - c * c) + 0.15) * R * 4.2
                if z > h:
                    h, me2 = z, me
                    roll = 0.5 + 0.5 * sin(26 * v / R * 0.35 + 3 * q)
                    lip = smoothstep(abs(v / R - 0.35 - 0.2 * noise(u * 3 + a, v * 0 + b, 0.5, 0.5, 92)), 0.12, 0.03)
    return h, me2, lip, roll
c    = curl()
dry  = 0.6         # width of the cracks in the pan
f    = fractures(mode="network", scale=6, width=0.012, width_var=0.4, wiggle=0.5, branches=0.3, seed=97)
q, r = tile_random(f.id, seed=98).value, tile_random(c.id, seed=99).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=100)
on   = (c.h - 0.05).smoothstep(0, 0.05)
bowl = (0.12 - f.dist).smoothstep(0, 0.12).pow(2)
pan  = palette(id=f.id, colors=[(0, "#74736a"), (0.6, "#87857a"), (1, "#64635b")], size=0.2, seed=101) * (0.6 + 0.75 * d.tone)
pan  = mix(pan, "#4a3b2c", f.depth.smoothstep(0.1, 0.5) * (0.3 + 0.7 * dry))
skin = ramp(r, ["#b5b1a0", "#cbc7b6", "#9d998a"]) * (0.65 + 0.65 * d.tone) * (0.8 + 0.25 * c.roll)
low  = 0.2 + 0.18 * bowl + 0.06 * q - 0.35 * dry * f.depth
material(relief=0.11, tile_size=0.35, base=surface(albedo=mix(pan, mix(skin, "#5b4a38", c.lip * 0.8), on), roughness=0.9 - 0.2 * on, height=max(low, c.h) - 0.12 * c.lip * on + 0.03 * d.height))
