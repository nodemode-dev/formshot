# Moon dust, 4 m across: craters of every size with soft raised rims, fine grey powder, glassy rocks half sunk
craters = 0.5      # number of craters
@pixel(units=1, out="pit")
def impacts(x, y):
    h = 0
    for k in range(int(30 + 70 * craters)):
        cx, cy = rnd(k, 1, 1), rnd(k, 2, 1)
        rad = 0.012 + 0.11 * rnd(k, 3, 1) ** 5
        dx, dy = x - cx, y - cy
        dx -= round(dx)
        dy -= round(dy)
        d = hypot(dx, dy) / rad * (1 + 0.07 * noise(x, y, 0.04, 0.04, 6))
        age = 0.35 + 0.65 * rnd(k, 4, 1)
        if d < 2.2:
            bowl = -1 * smoothstep(d, 1.0, 0.15) * 1.0
            rim = 0.35 * exp(-((d - 1.05) / 0.28) ** 2)
            h += (bowl + rim) * rad * 6 * age
    return h
c    = impacts()
soft = fbm(freq=4, octaves=6, gain=0.55, seed=2)
dust = fbm(freq=100, octaves=5, gain=0.92, seed=3)
sm   = scatter(count=1400, size=0.004, scale=(0.3, 1), softness=1, seed=4)
rk   = rocks(density=0.07, size=0.03, smallest=0.006, large=0.2, amount=0.4, chunky=0.7, rough=0.5, seed=5)
on   = 1 - rk.ground
h    = 0.45 + c.pit + 0.16 * soft + 0.03 * dust - 0.03 * sm.height
grey = mix("#6f6d6a", "#94918c", 0.4 * soft + 0.4 * dust + 0.25 * c.pit)
material(relief=0.045, tile_size=4.0, base=surface(albedo=mix(grey, mix("#5a5856", "#a19d97", dust), on), roughness=0.96, height=h + 0.3 * rk.height * on))
