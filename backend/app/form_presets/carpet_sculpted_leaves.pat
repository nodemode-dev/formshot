# Sculpted leaf carpet, 70 cm across: deep cut pile carved along the outlines of large curling leaves, single colour blush wool, shadows in the grooves
carving = 0.7      # depth of the carved lines
@pixel(units=16, out="height id vein")
def leaves(x, y):
    top, me, line_ = 0.0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 4) + m - 1, floor(y / 4) + n - 1
            u, v = i % 4, j % 4
            a = 6.2832 * rnd(u, v, 231)
            dx, dy = x - 4 * i - 2 - 1.6 * (rnd(u, v, 232) - 0.5), y - 4 * j - 2 - 1.6 * (rnd(u, v, 233) - 0.5)
            s, t = dx * cos(a) + dy * sin(a), dy * cos(a) - dx * sin(a)
            t = t - 0.16 * s * s * (1 if rnd(u, v, 234) > 0.5 else -1) * 0.7
            w = 1.35 * (1 - (abs(s) / 2.9) ** 1.7) * (1 - 0.18 * abs(sin(3.4 * s)))
            d = w - abs(t)
            k = 1 + u + 4 * v
            if d > 0 and k + 0.0 > me:
                me = k
                top = 0.35 + 0.65 * smoothstep(d, 0, 0.42)
                line_ = smoothstep(abs(t), 0.1, 0.02) + 0.6 * smoothstep(abs(abs(sin(2.6 * (s - 0.9 * abs(t)))) - 0.0), 0.22, 0.05) * smoothstep(d, 0.05, 0.3)
    return top, me, clamp(line_, 0, 1)
l    = leaves()
w    = worley(scale=150, bend=0.4, seed=235)
tuft = (1 - w.f1).clamp()
r    = tile_random(w.id, seed=236).value
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=237)
form = l.height.blur(0.003) - 0.35 * l.vein.blur(0.002)
yarn = mix("#a8746a", "#e3b9ab", (0.4 * form + 0.25 * fuzz + 0.2 * r + 0.2 * tuft).clamp()) * (0.7 + 0.3 * tuft)
material(relief=0.03, tile_size=0.7, base=surface(albedo=yarn * (1 - 0.35 * (1 - form).clamp() * carving), roughness=0.95, height=carving * 0.85 * form + 0.12 * tuft + 0.06 * fuzz))
