# Berber carpet, 30 cm across: fat low loops in oatmeal with brown flecked in, laid in straight rows
flecked = 0.3      # share of brown loops
@pixel(units=30, out="height id ply")
def loops(x, y):
    best, me, pl = 0, 0, 0
    for m in range(3):
        i = floor(x) + m - 1
        for n in range(3):
            j = floor(y * 0.8) + n - 1
            u, v = (i + 30) % 30, (j + 24) % 24
            cx, cy = i + 0.5 + 0.22 * (rnd(u, v, 1) - 0.5), (j + 0.5 + 0.25 * (rnd(u, v, 2) - 0.5)) / 0.8
            dx, dy = (x - cx) / 0.52, (y - cy) / 0.74
            q = dx * dx + dy * dy
            if q < 1:
                h = sqrt(1 - q) * (0.75 + 0.25 * rnd(u, v, 3))
                if h > best:
                    best, me, pl = h, 1 + u + 30 * v, sin(9 * (dy + 0.7 * dx) + 6 * rnd(u, v, 4))
    return best, me, pl
l    = loops()
r, s = tile_random(l.id, seed=2).value, tile_random(l.id, seed=3).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=4)
base = mix("#a4937a", "#dccfb8", 0.4 * r + 0.4 * fuzz + 0.2 * l.ply)
base = mix(base, "#6b4d35", (flecked - s).smoothstep(0, 0.02) * (0.5 + 0.5 * fuzz))
material(relief=0.028, tile_size=0.3, base=surface(albedo=base * (0.35 + 0.65 * l.height.smoothstep(0.1, 0.7)), roughness=0.95, height=0.88 * l.height + 0.06 * l.ply + 0.06 * fuzz))
