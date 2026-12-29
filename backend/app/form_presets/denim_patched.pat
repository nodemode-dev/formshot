# Patched denim, 70 cm across: pieces of old jeans in five washes sewn over each other with thick tan thread and frayed edges
frayed = 0.6       # white loose edges
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=765), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=474), w.across)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=436)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=726)
r    = tile_random(w.id, seed=323).value
blue = mix("#24417a", "#5078b4", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
parts = [(18, 20, 19, 16, 0.05), (62, 14, 17, 22, -0.08), (90, 42, 16, 14, 0.12), (38, 50, 21, 15, -0.06), (12, 72, 15, 20, 0.1), (66, 68, 18, 17, 0.04), (44, 88, 14, 13, -0.14), (92, 86, 13, 15, -0.03)]
@pixel(units=100, out="id edge st tx ty")
def lay(x, y):
    me, e, st, tx, ty = 0, 9, 0, 0, 0
    for k, (cx, cy, hw, hh, turn) in enumerate(parts):
        px, py = x - cx, y - cy
        px, py = px - 100 * round(px / 100), py - 100 * round(py / 100)
        c, s = cos(turn), sin(turn)
        qx, qy = px * c + py * s, py * c - px * s
        d = min(hw - abs(qx), hh - abs(qy)) + 0.35 * noise(x, y, 3, 3, 70 + k)
        if d > 0:
            me, e, tx, ty = k + 1, d, qx, qy
            side = qy
            if hw - abs(qx) < hh - abs(qy):
                side, qy = qx, qx
                along = py * c - px * s
            else:
                along = qx
            st = smoothstep(abs(d - 1.9), 0.42, 0.2) * smoothstep(abs(along / 2.1 - floor(along / 2.1) - 0.5), 0.36, 0.28)
        elif d > -1.6 and me != k + 1:
            e = min(e, 9 + d)
    return me, e, st, tx, ty
p    = lay()

q    = tile_random(p.id, seed=571).value
q2   = tile_random(p.id, seed=572).value
wash = mix(cloth, white, (0.5 * q * q + 0.35 * (soft - 0.5)).clamp())
wash = mix(wash, wash * 0.45, q2.smoothstep(0.7, 0.75))
fray = (1 - p.edge.smoothstep(0, 0.9)) * (p.id > 0)
body = mix(mix(wash, white, (fray * frayed * 1.4).clamp()), mix("#a3703a", "#d6a561", fine), p.st)
material(relief=0.01, tile_size=0.7, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.3 * w.height * (1 - p.st) + 0.45 * p.edge.smoothstep(0, 0.8) * (p.id > 0) + 0.25 * p.st + 0.12 * soft + 0.1 * tile_random(p.id, seed=573).value))
