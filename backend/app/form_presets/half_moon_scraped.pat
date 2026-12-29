# Half-moon scraped ways, 14 cm across: hand flaking on a machine bed, rows of bright crescents that turn left and right, oil held in them
oil = 0.4          # old oil in the flakes
@pixel(units=8, out="moon id fan")
def form(x, y):
    best, me, fn = 0, 0, 0
    q = 0.8
    for k in range(3):
        j = floor(y / q) + k - 1
        s = 1 - 2 * (abs(j) % 2)
        o = 0.5 * (abs(j) % 2)
        for n in range(3):
            i = floor(x - o) + n - 1
            c = (i + 8) % 8 + 8 * ((j + 10) % 10)
            dx, dy = (x - i - o - 0.5 + 0.1 * (rnd(c, 1, 329) - 0.5)) * s, y - (j + 0.5) * q + 0.1 * (rnd(c, 2, 336) - 0.5)
            r = hypot(dx, dy)
            r2 = hypot(dx + 0.24 + 0.05 * rnd(c, 3, 343), dy * 0.92)
            e = min(0.46 - r, r2 - 0.36)
            if e > 0 and e > best:
                best, me, fn = e, 1 + c, atan2(dy, dx + 0.3)
    return smoothstep(best, 0, 0.05), me, fn
m    = form()
r    = tile_random(m.id, seed=350).value
ray  = fbm(freq=100, octaves=3, gain=0.8, seed=357)
line = 0.5 + 0.5 * sin(m.fan * 38)
base_ = aniso_noise(scale=(6, 300), octaves=3, gain=0.75, seed=364)
film = fbm(freq=5, octaves=8, gain=0.67, seed=371).smoothstep(0.42, 0.68) * oil
material(relief=0.005, tile_size=0.14, base=surface(albedo=mix(mix(mix("#8c8f91", "#b3b5b6", base_), mix("#c0c3c4", "#ebeceb", 0.6 * r + 0.4 * line), m.moon), "#94836a", film * 0.55), metallic=1, roughness=mix(0.34 + 0.12 * base_, 0.14 + 0.14 * line + 0.08 * r, m.moon) + 0.1 * film, height=0.7 + 0.04 * base_ - 0.5 * m.moon * (0.7 + 0.3 * r) + 0.05 * line * m.moon + 0.01 * ray))
