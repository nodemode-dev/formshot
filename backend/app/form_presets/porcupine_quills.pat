# Porcupine quills, 30 cm across: long thick quills ringed in ebony and ivory, sweeping back over one another
rings = 3          # dark rings on each quill (2 to 5)
@pixel(units=13, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(1):
        for g in range(7):
            for f in range(8):
                i, j = floor(x) + g - 4, floor(y) + f - 6
                u, v = i % 13, j % 13
                cx, cy = i + rnd(u, v, p * 31 + 633), j + rnd(u, v, p * 31 + 634)
                th = 1.35 + 0.5 * (rnd(u, v, p * 31 + 631) - 0.5) + 0.5 * noise(cx, cy, 7, 7, 632)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 5.2
                c = dy * cos(th) - dx * sin(th) - 0.25 * (2 * rnd(u, v, p * 31 + 636) - 1) * t * t
                w = 0.24 * (1 - t) ** 0.4
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 637) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 13 * v + 169 * p, t, c / w
    return best, me, tt, aa

q    = strands()
r    = tile_random(q.id, seed=641).value
v    = q.t * rings + 0.5 * r
ring = 0.5 + 0.5 * sin(v * 6.2832)
dark = ring.smoothstep(0.42, 0.55)
fine = aniso_noise(scale=(180, 14), octaves=3, gain=0.6, seed=642)
col  = mix(mix("#d2c2a2", "#f0e8d6", r), mix("#29221f", "#4c3c33", fine), dark) * (0.8 + 0.25 * fine)
hair = mix("#2e2621", "#54463a", fine)
on   = q.height.smoothstep(0.08, 0.18)
material(relief=0.08, tile_size=0.3, base=surface(albedo=mix(hair, col, on), roughness=0.26 + 0.14 * fine + 0.45 * (1 - on), height=q.height + 0.05 * fine * (1 - on)))
