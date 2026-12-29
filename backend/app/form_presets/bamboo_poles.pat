# Bamboo screen, 1 m across: upright green-gold canes side by side, pale rings at every node, soot spots
ripe = 0.5         # 0 = green, 1 = straw yellow
@pixel(units=14, out="height id node up")
def canes(x, y):
    i = floor(x)
    a = x - i - 0.5
    wd = 0.44 + 0.05 * rnd(i, 1, 2)
    dome = sqrt(max(1 - (a / wd) ** 2, 0))
    n = 2
    if rnd(i, 2, 2) > 0.5:
        n = 3
    s = (y / 14 + rnd(i, 3, 2)) * n
    k = floor(s)
    d = min(s - k, k + 1 - s) * 14 / n
    ring = smoothstep(abs(d - 0.12), 0.11, 0.02)
    return dome * (1 + 0.09 * ring - 0.1 * smoothstep(d, 0.08, 0.0)), 1 + i + 14 * ((k + 12) % n), smoothstep(d, 0.5, 0.05), s - k
c    = canes()
r, s = tile_random(c.id, seed=3).value, tile_random(c.id, seed=4).value
fib  = aniso_noise(scale=(240, 4), octaves=4, gain=0.7, seed=5)
d    = fine_detail(id=c.id, size=0.03, specks=0.35, pits=0.15, seed=6)
tone = (ripe + 0.7 * (r - 0.5) + 0.3 * (c.up - 0.5)).clamp()
skin = ramp(tone, [(0, "#5f7a36"), (0.35, "#8f9a4a"), (0.65, "#c3a65a"), (1, "#d9c07f")]) * (0.55 + 0.35 * fib + 0.55 * d.tone)
skin = mix(skin, "#e3d8ae", c.node * 0.45)
spot = colonies(size=0.02, amount=0.05, stretch=2, direction="y", edge=0.8, seed=7)
gap  = c.height.smoothstep(0.35, 0.02)
material(relief=0.034, tile_size=1.0, base=surface(albedo=mix(mix(skin, "#3a3222", spot.mask * 0.6), "#15130d", gap), roughness=0.4 + 0.2 * d.tone + 0.3 * gap, height=0.95 * c.height + 0.01 * fib))
