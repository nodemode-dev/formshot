# Obsidian, 25 cm across: black volcanic glass struck into shell-shaped hollows with ripples running out from each blow

ripples = 9        # ripples in a shell (4 to 16)
@pixel(units=4, out="high rip id")
def blows(x, y):
    y = y + 0.4
    best, rp, who = 9, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 8) % 4, (j + 8) % 4
            me = 1 + u + 4 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 454) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 455) - 0.5)
            an = 6.2832 * rnd(u, v, 456)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            sz = 0.7 + 0.5 * rnd(u, v, 451)
            r = hypot(qx, qy * 1.2) + 0.03 * fbm(x, y, 1, 1, 452, 3)
            bowl = 0.62 * (r / sz) ** 2 + 0.35 * rnd(u, v, 453)
            r = hypot(qx + 0.7 * sz, qy) 
            if bowl < best:
                best, rp, who = bowl, r / sz, me
    return best, rp, who
b = blows()
wave = 0.5 + 0.5 * sin(b.rip * 6.2832 * ripples * 0.8)
hackle = aniso_noise(scale=(120, 60), octaves=3, gain=0.7, seed=458)
own = tile_random(b.id, seed=459).value
d = fine_detail(size=0.03, specks=0.12, pits=0.02, seed=460)
band = fbm(freq=3, octaves=6, gain=0.5, seed=461)
glass = mix("#232327", "#46464e", 0.6 * own + 0.4 * band) * (0.85 + 0.3 * d.tone)
material(relief=0.12, tile_size=0.25, base=surface(albedo=glass, roughness=0.05 + 0.05 * d.tone + 0.04 * hackle, height=0.2 + 0.8 * b.high + 0.009 * wave * b.rip.clamp() + 0.002 * d.height))
