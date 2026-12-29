# Barnacles on rock, 20 cm across: ribbed white cones with dark mouths crowded on black stone
crowd = 0.6        # how much of the rock is covered
@pixel(units=14, out="h id mouth rib")
def shells(x, y):
    d, who = cells(x, y, 0.9, 3)
    best, me, mo, rb = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 14) % 14, (j + 14) % 14
            cx, cy = i + 0.5 + 0.6 * (rnd(a, b, 1) - 0.5), j + 0.5 + 0.6 * (rnd(a, b, 2) - 0.5)
            s = 0.3 + 0.32 * rnd(a, b, 3)
            dx, dy = x - cx, y - cy
            t = atan2(dy, dx)
            r = hypot(dx, dy) * (1 + 0.07 * sin(9 * t + 6 * rnd(a, b, 5))) / s
            if r < 1 and rnd(a, b, 4) < 0.35 + crowd:
                z = s * 1.6 * min((1 - r) * 1.7, 1)
                if r < 0.36:
                    z = z - s * 1.2 * (1 - r / 0.36)
                if z + 0.01 > best:
                    best, me, mo, rb = max(z, 0) + 0.01, 1 + a + 14 * b, smoothstep(r, 0.36, 0.26), 0.5 + 0.5 * sin(9 * t + 6 * rnd(a, b, 5))
    return best, me, mo, rb
s    = shells()
r    = tile_random(s.id, seed=1).value
rock = fbm(freq=12, octaves=8, gain=0.66, seed=2)
fine = fbm(freq=80, octaves=4, gain=0.85, seed=3)
on   = s.h.smoothstep(0.0, 0.03)
shel = mix("#a59d90", "#ded8cc", 0.4 * r + 0.3 * s.rib + 0.3 * fine)
col  = mix(mix("#2c2e30", "#4b4d4c", 0.6 * rock + 0.4 * fine), mix(shel, "#34302c", s.mouth), on)
material(relief=0.045, tile_size=0.2, base=surface(albedo=col, roughness=0.8, height=0.25 * rock + 0.6 * s.h + 0.05 * s.rib * on + 0.03 * fine))
