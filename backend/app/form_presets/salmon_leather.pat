# Salmon leather, 12 cm across: tanned fish skin dyed teal, a net of open scale pockets with soft lifted lips
lift = 0.5         # how far the pockets stand open
@pixel(units=13, out="height id lip t")
def pockets(x, y):
    best, me, lp, tt = 0, 0, 0, 0
    wob = 0.18 * noise(x, y, 2.6, 2.6, 2781)
    for k in range(2):
        j = floor(y * 14 / 13) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 13, j % 14
            dx, dy = x + wob - i - 0.5 - 0.5 * (j % 2), y * 14 / 13 - j - 0.3 * abs(wob)
            t = dy / 1.75
            w = 0.53 * sqrt(max(1 - abs(2 * t - 0.62) ** 2.4 / 2.1, 0))
            e = min(w - abs(dx), (1 - t) * 0.9) + 0.03 * noise(x, y, 0.25, 0.25, 2782)
            if t > 0 and e > 0:
                z = 0.2 + 0.4 * t + 0.25 * smoothstep(e, 0.16, 0.03) * smoothstep(t, 0.4, 0.8) + 0.05 * rnd(u, v, 2783)
                if z > best:
                    best, me, lp, tt = z, 1 + u + 13 * v, smoothstep(e, 0.12, 0.02), t
    return best, me, lp, tt
s    = pockets()
r    = tile_random(s.id, seed=2785).value
fib  = fbm(freq=60, octaves=6, gain=0.8, seed=2786)
soft = fbm(freq=3, octaves=5, gain=0.55, seed=2787)
wrin = aniso_noise(scale=(60, 100), octaves=4, gain=0.75, seed=2788)
col  = mix("#1f5a60", "#4f9c9a", 0.4 * soft + 0.3 * fib + 0.25 * r)
col  = mix(col, "#163b42", s.height.smoothstep(0.35, 0.15) * 0.8)
col  = mix(col, "#8fc2b8", s.lip * s.t.smoothstep(0.5, 0.9) * 0.5)
material(relief=0.02, tile_size=0.12, base=surface(albedo=col, roughness=0.55 + 0.15 * fib, height=(0.5 + lift) * s.height + 0.08 * wrin + 0.05 * fib))
