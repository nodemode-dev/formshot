# Brick stitch beadwork, 6 cm across: shiny glass cylinder beads in staggered rows forming diamonds of teal, coral, white and gold, thread showing between
gloss = 0.7        # shine of the beads
@pixel(units=24, out="z id c a")
def beads(x, y):
    i = floor(x)
    yy = y + 0.5 * (i % 2)
    j = floor(yy)
    a, b = x - i - 0.5, yy - j - 0.5
    ii, jj = i % 24, j % 24
    q = a / 0.46
    e = min(0.46 - abs(a), 0.44 - abs(b))
    z = sqrt(max(1 - q * q, 0)) * smoothstep(e, 0, 0.1)
    yc = jj - 0.5 * (i % 2) + 0.5
    u, v = abs(ii % 12 - 5.5), abs((yc + 6) % 12 - 6)
    d = floor(u + v)
    c = 0
    if d <= 1:
        c = 1
    elif d <= 3:
        c = 2
    elif d <= 5:
        c = 0
    elif d <= 6:
        c = 3
    elif d <= 8:
        c = 4
    else:
        c = 1
    return z, 1 + ii + 24 * jj, c, b
s    = beads()
r    = tile_random(s.id, seed=2161).value
fine = fbm(freq=40, octaves=4, seed=2162)
hue  = ramp(s.c / 5, [(0, "#1f7f88"), (0.1, "#d8584a"), (0.3, "#ece8dc"), (0.5, "#c8963c"), (0.7, "#24365c")], interpolation="constant") * (0.82 + 0.3 * r)
hole = (s.a.abs() - 0.36).smoothstep(0, 0.05)
on   = s.z.smoothstep(0.1, 0.25)
material(relief=0.028, tile_size=0.06, base=surface(albedo=mix(mix("#8a7f6c", "#b0a48c", fine), hue * (1 - 0.35 * hole), on), roughness=mix(0.8, 0.34 - 0.28 * gloss + 0.06 * r, on), height=mix(0.15, 0.2 + 0.7 * s.z, on) + 0.04 * r))
