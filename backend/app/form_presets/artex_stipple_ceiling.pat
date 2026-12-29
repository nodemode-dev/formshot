# Stomped crow foot ceiling, 1.2 m across: star-shaped prints of a crushed brush pulled off wet plaster, pointed crests running out from each stamp
relief_depth = 0.6  # how deep the pattern is
grime = 0.25       # dust and smoke
@pixel(units=5, out="g id lip")
def lay(x, y):
    top, g, who = -9, 0, 0
    for k in range(25):
        i, j = floor(x) + k % 5 - 2, floor(y) + floor(k / 5) - 2
        ii, jj = (i + 5) % 5, (j + 5) % 5
        dx, dy = x - i - rnd(ii, jj, 1), y - j - rnd(ii, jj, 2)
        r = hypot(dx, dy)
        a = atan2(dy, dx) + 6.28 * rnd(ii, jj, 3)
        ray = 0.5 + 0.5 * cos(a * 9 + 1.6 * sin(2 * a + 5 * rnd(ii, jj, 4)) + 3.0 * r)
        h = smoothstep(r, 0.95, 0.1) * (0.35 + 0.65 * ray * smoothstep(r, 0.02, 0.18)) + 0.25 * rnd(ii, jj, 5) * (r < 0.95)
        if h > top:
            top, who = h, 1 + ii + 5 * jj
    return clamp(top, 0, 1), who, 0
w    = lay()
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=1321)
soft = fbm(freq=5, octaves=8, gain=0.65, seed=1322)
wob  = fbm(freq=34, octaves=4, gain=0.6, seed=1323)
rid  = (w.g + 0.35 * (wob - 0.5)).clamp()
wall = mix("#d2ccbf", "#ebe6db", 0.65 * rid + 0.35 * soft) * (0.7 + 0.6 * d.tone)
wall = mix(wall, "#a89f8c", (grime * ((1 - rid) * 0.6 + soft.smoothstep(0.45, 0.75))).clamp(0, 0.8))
material(relief=0.022, tile_size=1.2, base=surface(albedo=wall, roughness=0.9, height=(0.3 + 0.7 * relief_depth) * rid + 0.3 * w.lip + 0.08 * wob + 0.03 * d.height))
