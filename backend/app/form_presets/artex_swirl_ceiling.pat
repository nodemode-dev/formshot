# Artex swirl ceiling, 1.2 m across: round turns of a stiff brush laid over each other in rows, 1970s textured ceiling, off-white
relief_depth = 0.6  # how deep the pattern is
grime = 0.25       # dust and smoke
@pixel(units=5, out="g id lip")
def lay(x, y):
    top, g, who, lip = -1, 0, 0, 0
    for k in range(9):
        i, j = floor(x) + k % 3 - 1, floor(y) + floor(k / 3) - 1
        ii, jj = (i + 5) % 5, (j + 5) % 5
        dx, dy = x - i - 0.5 - 0.22 * (rnd(ii, jj, 1) - 0.5), y - j - 0.5 - 0.22 * (rnd(ii, jj, 2) - 0.5)
        r = hypot(dx, dy)
        z = rnd(ii, jj, 3)
        if r < 0.80 and z > top:
            top = z
            a = atan2(dy, dx) / 6.2831853
            tw = r * 9 + 0.6 * a * 0 + 0.35 * noise(x, y, 0.4, 0.4, 5 + ii + 5 * jj)
            g = 0.5 + 0.5 * cos(6.2831853 * tw)
            who = 1 + ii + 5 * jj
            lip = smoothstep(r, 0.70, 0.80)
    return g * smoothstep(0.0, 0.0, 1) + g * 1.0, who, lip
w    = lay()
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=1311)
soft = fbm(freq=5, octaves=8, gain=0.65, seed=1312)
wob  = fbm(freq=34, octaves=4, gain=0.6, seed=1313)
rid  = (w.g + 0.35 * (wob - 0.5)).clamp()
wall = mix("#c9c2b3", "#e6e0d3", 0.65 * rid + 0.35 * soft) * (0.7 + 0.6 * d.tone)
wall = mix(wall, "#a39a86", (grime * ((1 - rid) * 0.6 + soft.smoothstep(0.45, 0.75))).clamp(0, 0.8))
material(relief=0.016, tile_size=1.2, base=surface(albedo=wall, roughness=0.9, height=(0.3 + 0.7 * relief_depth) * rid + 0.3 * w.lip + 0.08 * wob + 0.03 * d.height))
