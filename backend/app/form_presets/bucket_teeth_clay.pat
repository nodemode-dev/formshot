# Digger bucket marks, 3 m across: subsoil clay scraped by an excavator, sweeps of five square grooves crossing each other, smeared shine
@pixel(units=3, out="h id teeth along")
def dig(x, y):
    h, id, s1, along, top = 0.6, 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 3, gy % 3
            dx = x - gx - 0.5 - 0.6 * (rnd(a, b, 231) - 0.5)
            dy = y - gy - 0.5 - 0.6 * (rnd(a, b, 232) - 0.5)
            q, w = rnd(a, b, 233), rnd(a, b, 234)
            t = 0.0 + 1.7 * (rnd(a, b, 235) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 3
            R = 1.6 + 1.6 * q
            cv = u + v * v / (2 * R)
            W, L = 0.5, 0.75 + 0.2 * w
            if abs(cv) < W and abs(v) < L:
                rank = rnd(a, b, 239) + 0.01
                if rank > top:
                    top, id = rank, me
                    g = (cv + W) / (2 * W) * 5
                    f = abs(g - floor(g) - 0.5)
                    ends = smoothstep(L - abs(v), 0, 0.3)
                    tooth = smoothstep(f + 0.03 * noise(x, y, 0.05, 0.2, 238), 0.34, 0.27)
                    h = 0.55 - ends * (0.12 + 0.3 * tooth) + 0.12 * smoothstep(abs(cv), W - 0.06, W)
                    s1, along = tooth * ends, noise(cv + 5 * q, v, 0.016, 0.5, 237)
    return h, id, s1, along
c    = dig()
wet  = 0.5         # wet shine in the grooves
soft = fbm(freq=5, octaves=6, gain=0.6, seed=241)
cr   = rocks(density=(0.7 - c.h).clamp() * 0.5, size=0.03, smallest=0.005, large=0.2, amount=0.5, chunky=0.7, rough=0.9, rounding=0.4, seed=242)
d    = fine_detail(id=c.id, size=0.03, specks=0.3, pits=0.35, cracks=0.4, seed=243)
clay = palette(colors=[(0, "#9a6b43"), (0.35, "#b07f52"), (0.6, "#8b8272"), (0.85, "#a5714a"), (1, "#c4976a")], size=0.2, seed=244) * (0.55 + 0.7 * d.tone + 0.22 * c.along)
on   = 1 - cr.ground
material(relief=0.06, tile_size=3, base=surface(albedo=clay * (1 - 0.2 * on), roughness=0.85 - 0.45 * wet * c.teeth * (0.5 + soft), height=c.h + 0.05 * c.along + 0.12 * soft + 0.15 * cr.height * on + 0.05 * d.height))
