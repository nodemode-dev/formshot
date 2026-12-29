# Blueberries, 16 cm across: dusky blue berries with a pale bloom
heap  = 0.6        # unevenness of the heap
@pixel(units=7, out="h id u v")
def heap_(x, y):
    best, me, uu, vv = -1, 0, 0, 0
    for lay in range(2):
        for m in range(3):
            for q in range(3):
                i, j = floor(x) + m - 1, floor(y) + q - 1
                a, b = (i + 7) % 7, (j + 7) % 7
                cx, cy = i + 0.5 + 0.5 * lay + 0.6 * (rnd(a, b, 1 + 9 * lay) - 0.5), j + 0.5 + 0.5 * lay + 0.6 * (rnd(a, b, 2 + 9 * lay) - 0.5)
                t = 6.2832 * rnd(a, b, 3 + 9 * lay)
                dx, dy = x - cx, y - cy
                p, s = (dx * cos(t) + dy * sin(t)) / 0.6, (dy * cos(t) - dx * sin(t)) / 0.6
                e = p * p + s * s
                z = 0.5 * rnd(a, b, 4 + 9 * lay) + sqrt(max(1 - e, 0)) * 1
                if e < 1 and z > best:
                    best, me, uu, vv = z, 1 + a + 7 * b + 49 * lay, p, s
    return max(best, 0), me, uu, vv
g    = heap_()
r    = tile_random(g.id, seed=1).value
fine = fbm(freq=50, octaves=5, gain=0.7, seed=2)
eye  = (0.24 - abs((g.u * g.u + (g.v - 0.2) * (g.v - 0.2)) * 4 - 0.35)).smoothstep(0, 0.12)
col  = mix("#27315a", "#5e6fa0", (0.55 * r + 0.45 * fine).clamp())
col  = mix(col, "#1c2140", eye * 0.7)
col  = mix(col, "#8d9bc2", fine.smoothstep(0.45, 0.7) * 0.5 * (1 - eye))
material(relief=0.03, tile_size=0.16, base=surface(albedo=col * (0.45 + 0.55 * g.h.smoothstep(0.1, 0.7)), roughness=0.55 + 0.14 * fine, height=heap * g.h - 0.04 * eye))
