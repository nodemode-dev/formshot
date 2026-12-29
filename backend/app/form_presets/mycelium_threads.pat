# Mycelium, 10 cm across: white fungus threads fanning out and knotting into cords over dark leaf mould

growth = 0.6       # how far it has spread
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=6, out="cord fan")
def spread(x, y):
    co, fa = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 2) + m - 1, floor(y / 2) + n - 1
            a, b = (i + 3) % 3, (j + 3) % 3
            dx, dy = x - 2 * (i + 0.2 + 0.6 * rnd(a, b, 4391)), y - 2 * (j + 0.2 + 0.6 * rnd(a, b, 4392))
            q = hypot(dx, dy) + 0.0001
            far = (0.8 + 1.2 * rnd(a, b, 4393)) * (0.45 + 0.9 * growth) * (1 + 0.22 * noise(x, y, 0.7, 0.7, 4394))
            far = min(far, 2.0)
            th = atan2(dy, dx) + 0.28 * noise(x, y, 0.9, 0.9, 4395) * q + 0.1 * noise(x, y, 0.3, 0.3, 4396)
            body = smoothstep(q, far, far * 0.6)
            for k in range(3):
                f0 = 9 + 12 * k + 7 * k * k
                t = th * f0 / 6.2832 + rnd(a, b, 4397 + k)
                g = abs(t - round(t)) * 6.2832 / f0 * q
                w = (0.032 - 0.009 * k) * (1.1 - 0.5 * q / far)
                on = smoothstep(q, 0.25 * k * k, 0.25 * k * k + 0.3) if k > 0 else 1
                co = max(co, smoothstep(g, w, w * 0.3) * body * on * (1 - 0.22 * k))
            fa = max(fa, body)
    return co, fa
f    = spread()
fuzz = scratches(count=3000, length=(0.02, 0.07), width=0.0016, angle=0, angle_spread=360, curve=0.7, density=f.fan, seed=4405)
lit  = scatter(count=90, shape="leaf", size=0.11, scale=(0.5, 1), aspect=0.55, seed=4406)
d    = fine_detail(size=0.03, specks=0.5, pits=0.4, seed=4407)
soil = mix(palette(colors=[(0, "#2c211a"), (0.5, "#43321f"), (1, "#54402c")], size=0.05, seed=4408), mix("#4a3322", "#7a5836", tile_random(lit.id, seed=4409).value), lit.height.smoothstep(0.03, 0.08)) * (0.5 + 0.8 * d.tone)
white = max(f.cord, max(0.55 * fuzz, 0.28 * f.fan * d.tone))
material(relief=0.028 * (0.5 + depth), tile_size=0.1, base=surface(albedo=mix(soil, "#ebe7da", white.clamp()), roughness=0.85, height=0.3 * lit.height + 0.12 * d.height + 0.4 * f.cord + 0.18 * fuzz))
