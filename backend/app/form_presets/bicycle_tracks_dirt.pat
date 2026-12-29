# Bicycle tracks, 1.6 m across: knobbly tyre lines weaving and crossing on a dry dirt path with small stones
deep = 0.5         # how deep the tyres have sunk
@pixel(units=8, out="press rim")
def tyres(x, y):
    press, rim = 0, 0
    for k in range(6):
        X, Y = (y, x) if k == 4 else (x, y)
        A, f = 0.35 + 0.5 * rnd(k, 1, 131), 1 + floor(2 * rnd(k, 2, 131))
        ph = 6.2832 * (f * Y / 8 + rnd(k, 3, 131))
        c = X - 8 * (k + 0.5) / 6 - A * sin(ph) - 0.05 * noise(x, y, 1.5, 1.5, 132)
        c -= 8 * round(c / 8)
        c /= sqrt(1 + (A * f * 0.7854 * cos(ph)) ** 2)
        if abs(c) < 0.5:
            s = Y * 5
            m = floor(s)
            g = s - m - 0.5
            mid = smoothstep(abs(c), 0.05, 0.035) * smoothstep(abs(g), 0.36, 0.28)
            q2 = abs(s + 0.5 - floor(s + 0.5) - 0.5)
            sid = smoothstep(abs(abs(c) - 0.105), 0.035, 0.022) * smoothstep(q2, 0.32, 0.24)
            z = max(0.5 * smoothstep(abs(c), 0.17, 0.12), max(mid, sid))
            press = max(press, z * (0.55 + 0.45 * rnd(k, 4, 131)))
            rim = max(rim, smoothstep(abs(abs(c) - 0.21), 0.07, 0))
    return press, rim
t    = tyres()
soft = fbm(freq=5, octaves=7, gain=0.63, seed=133)
p    = rocks(density=0.4 * (1 - t.press), size=0.018, smallest=0.004, large=0.12, amount=0.6, chunky=0.6, rough=0.5, rounding=0.3, seed=134)
q    = tile_random(p.id, seed=135).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.35, seed=136)
on   = 1 - p.ground
dirt = palette(colors=[(0, "#96765a"), (0.5, "#ab8b6c"), (0.8, "#bfa183"), (1, "#80634a")], size=0.18, seed=137) * (0.55 + 0.9 * d.tone) * (1 - 0.22 * t.press)
col  = mix(dirt, ramp(q, ["#a39b90", "#847c72", "#bdb3a4"]) * (0.6 + 0.7 * d.tone), on)
material(relief=0.022, tile_size=1.6, base=surface(albedo=col, roughness=0.94, height=0.5 + 0.22 * soft + 0.13 * t.rim - (0.25 + 0.6 * deep) * t.press + 0.3 * p.height * on + 0.04 * d.height))
