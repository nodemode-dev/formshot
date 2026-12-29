# Combed plaster fans, 1 m across: half circles drawn with a toothed trowel in overlapping rows like fish scales, ridged cream plaster
depth = 0.6        # how deep the comb cuts
grime = 0.3        # dust in the grooves
@pixel(units=4, out="v id r")
def lay(x, y):
    x, y = (x + 0.3) % 4, (y + 0.2) % 4
    top, who, g, rr = -1, 0, 0, 0
    for k in range(3):
        j = floor(y * 2) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        jj = (j + 8) % 8
        ii = (i + 4) % 4
        dx, dy = x - i - off - 0.5, y - j * 0.5 - 0.02 * (rnd(ii, jj, 3) - 0.5)
        r = hypot(dx, dy) + 0.006 * fbm(x, y, 0.3, 0.3, 8)
        if r < 0.72 and top < 0:
            top, who, rr = 1, 1 + ii + 4 * jj, r
            g = 0.5 + 0.5 * cos(6.2831853 * r * 14)
    return g, who, rr
w    = lay()
d    = fine_detail(size=0.02, specks=0.45, pits=0.3, seed=1231)
soft = fbm(freq=7, octaves=7, gain=0.65, seed=1232)
drag = fbm(freq=40, octaves=4, gain=0.7, seed=1233)
lip  = w.r.smoothstep(0.69, 0.71)
rid  = (w.v + 0.35 * (drag - 0.5)).smoothstep(0.15, 0.75)
wall = mix("#b5a88e", "#e4d8bf", 0.75 * rid + 0.25 * soft) * (0.62 + 0.76 * d.tone)
wall = mix(wall, "#8a7c63", (grime * (1 - rid) * (0.4 + soft)).clamp(0, 0.8))
material(relief=0.02, tile_size=1, base=surface(albedo=wall, roughness=0.92, height=(0.3 + 0.6 * depth) * rid + 0.35 * lip + 0.25 * w.r + 0.05 * d.height))
