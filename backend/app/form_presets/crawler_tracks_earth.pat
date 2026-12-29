# Crawler tracks, 4 m across: steel grouser bars of a digger printed across building site earth, two belts and a turning scrape
clods = 0.5        # loose clods beside the belts
@pixel(units=16, out="press side")
def belts(x, y):
    press, side = 0, 0
    for k in range(4):
        X, Y = (y, x) if k > 1 else (x, y)
        A = 0.7 * (rnd(k, 1, 141) - 0.3)
        ph = 6.2832 * (Y / 16 + rnd(k, 2, 141))
        c = X - (3.4 if k % 2 == 0 else 10.2) - (0 if k < 2 else 1.6) - A * sin(ph)
        c -= 16 * round(c / 16)
        if abs(c) < 2.2:
            s = Y * 1.25 + 0.4 * k
            g = abs(s - floor(s) - 0.5)
            e = abs(c) - 1.35 - 0.06 * fbm(x, y, 0.5, 0.5, 142)
            bar = smoothstep(g, 0.2, 0.1)
            chain = smoothstep(abs(abs(c) - 0.35), 0.16, 0.1) * 0.5
            inn = smoothstep(e, 0.05, -0.08) * smoothstep(noise(x, y, 4, 4, 143 + (k > 1)), -0.65, -0.3 + 0.5 * (k > 1))
            press = max(press, inn * max(0.35 + 0.65 * bar, chain))
            side = max(side, smoothstep(abs(e - 0.22), 0.3, 0) * inn + smoothstep(abs(e - 0.22), 0.3, 0) * (1 - smoothstep(e, 0.05, -0.08)) * 0.8)
    return press, side
t    = belts()
soft = fbm(freq=6, octaves=7, gain=0.62, seed=145)
c    = rocks(density=(0.35 * clods + t.side - t.press).clamp(), size=0.035, smallest=0.005, large=0.15, amount=0.9, chunky=0.7, rough=0.8, rounding=0.4, seed=146)
d    = fine_detail(size=0.02, specks=0.35, pits=0.4, seed=147)
on   = 1 - c.ground
earth = palette(colors=[(0, "#8a6440"), (0.4, "#a07850"), (0.7, "#7b6a55"), (1, "#b18a60")], size=0.2, seed=148) * (0.55 + 0.9 * d.tone) * (1 - 0.18 * t.press)
h    = 0.5 + 0.2 * soft + 0.2 * t.side - 0.65 * t.press + 0.28 * c.height * on + 0.05 * d.height
material(relief=0.045, tile_size=4, base=surface(albedo=earth * (1 - 0.12 * on), roughness=0.93 - 0.25 * t.press, height=h))
