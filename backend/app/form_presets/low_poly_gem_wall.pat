# Low-poly gem wall, 1.5 m across: raised pyramids with five and six flat sides pushed against each other, magenta to orange, sharp glossy facets
@pixel(units=6, out="d id dx dy")
def cel(x, y):
    near, bx, by, me = 9, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 6, j % 6
            px, py = i + 0.1 + 0.8 * rnd(u, v, 631) - x, j + 0.1 + 0.8 * rnd(u, v, 632) - y
            if hypot(px, py) < near:
                near, bx, by, me = hypot(px, py), px, py, 1 + u + 6 * v
    d = 9
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            px, py = i + 0.1 + 0.8 * rnd(u, v, 631) - x, j + 0.1 + 0.8 * rnd(u, v, 632) - y
            f = hypot(px - bx, py - by)
            if f > 0.0001:
                d = min(d, ((px + bx) * (px - bx) + (py + by) * (py - by)) / (2 * f))
    return d, me, -bx, -by
tall_ = 0.6        # height of the points
c    = cel()
@pixel(units=6, out="side")
def sides(x, y):
    a = atan2(c.dy, c.dx) / 6.2832
    return floor(a * 6 + rnd(c.id, 1, 633))
n    = sides().side
r    = tile_random(c.id, seed=634).value
gx, gy = c.d - c.d.offset(shift=(0.004, 0)), c.d - c.d.offset(shift=(0, 0.004))
li   = ((gx + 1.3 * gy) * 26 + 0.5).clamp()
z    = fbm(freq=2, octaves=2, seed=635)
hue  = ramp(z + 0.35 * (r - 0.5), [(0.2, "#5a2f9e"), (0.38, "#a8359a"), (0.5, "#e04a7a"), (0.62, "#f07a4a"), (0.78, "#f5b84a")])
fine = fbm(freq=40, octaves=4, seed=636)
rim  = (0.025 - c.d).smoothstep(0, 0.01)
material(relief=0.11, tile_size=1.5, base=surface(albedo=mix(hue * (0.45 + 0.85 * li), "#f0d8d0", rim * 0.35), roughness=0.12 + 0.14 * r + 0.06 * fine, height=c.d * (0.5 + 1.6 * tall_) * (0.7 + 0.5 * r)))
