# Loom beadwork, 8 cm across: round seed beads in straight rows between warp threads, stepped arrows and zigzags in sky blue, red, yellow and white
matte = 0.3        # matt beads instead of glossy
@pixel(units=32, out="z id c r")
def loom(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.05 * (rnd(i % 32, j % 32, 2171) - 0.5), y - j - 0.5 + 0.08 * (rnd(i % 32, j % 32, 2172) - 0.5)
    r = hypot(a / 0.45, b / 0.5)
    z = sqrt(max(1 - r * r, 0))
    ii, jj = i % 32, j % 32
    m = abs(ii % 16 - 7.5)
    k = floor(jj + m) % 16
    c = 0
    if k < 2:
        c = 1
    elif k < 3:
        c = 2
    elif k < 6:
        c = 3
    elif k < 7:
        c = 2
    if m > 6.6:
        c = 4
    if m > 5.6 and m < 6.6:
        c = 2 * (jj % 2) + 4 * (1 - jj % 2)
    if m < 1 and k > 9 and k < 13:
        c = 3
    return z, 1 + ii + 32 * jj, c, r
s    = loom()
q    = tile_random(s.id, seed=2173).value
wrp  = tiles(count=(32, 1), gap=0.02, bevel=0.002, align="edge", seed=2174)
hue  = ramp(s.c / 5, [(0, "#5aa8d0"), (0.1, "#c03030"), (0.3, "#ece8dc"), (0.5, "#e8b83a"), (0.7, "#22283c")], interpolation="constant") * (0.84 + 0.26 * q)
on   = s.z.smoothstep(0.12, 0.25)
th   = 1 - wrp.height
fine = fbm(freq=50, octaves=4, seed=2175)
material(relief=0.024, tile_size=0.08, base=surface(albedo=mix(mix("#4a4038", "#d8ccb0", th), hue, on), roughness=mix(0.85, 0.08 + 0.5 * matte + 0.06 * fine, on), height=mix(0.1 + 0.15 * th, 0.25 + 0.65 * s.z, on)))
