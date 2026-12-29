# Black beans, 16 cm across: glossy black beans heaped loose
heap  = 0.6        # unevenness of the heap
@pixel(units=9, out="h id u v")
def heap_(x, y):
    best, me, uu, vv = -1, 0, 0, 0
    for lay in range(2):
        for m in range(3):
            for q in range(3):
                i, j = floor(x) + m - 1, floor(y) + q - 1
                a, b = (i + 9) % 9, (j + 9) % 9
                cx, cy = i + 0.5 + 0.5 * lay + 0.6 * (rnd(a, b, 1 + 9 * lay) - 0.5), j + 0.5 + 0.5 * lay + 0.6 * (rnd(a, b, 2 + 9 * lay) - 0.5)
                t = 6.2832 * rnd(a, b, 3 + 9 * lay)
                dx, dy = x - cx, y - cy
                p, s = (dx * cos(t) + dy * sin(t)) / 0.81, (dy * cos(t) - dx * sin(t)) / 0.6
                e = p * p + s * s
                z = 0.5 * rnd(a, b, 4 + 9 * lay) + sqrt(max(1 - e, 0)) * 1
                if e < 1 and z > best:
                    best, me, uu, vv = z, 1 + a + 9 * b + 81 * lay, p, s
    return max(best, 0), me, uu, vv
g    = heap_()
r    = tile_random(g.id, seed=1).value
fine = fbm(freq=50, octaves=5, gain=0.7, seed=2)
eye  = (0.1 - abs(g.v - 0.75)).smoothstep(0, 0.05) * (0.25 - abs(g.u)).smoothstep(0, 0.05)
col  = mix("#242226", "#3a363b", (0.55 * r + 0.45 * fine).clamp())
col  = mix(col, "#cfc9bd", eye * 0.6)
col  = col * (0.94 + 0.1 * r)
material(relief=0.03, tile_size=0.16, base=surface(albedo=col * (0.45 + 0.55 * g.h.smoothstep(0.1, 0.7)), roughness=0.22 + 0.14 * fine, height=heap * g.h - 0.04 * eye))
