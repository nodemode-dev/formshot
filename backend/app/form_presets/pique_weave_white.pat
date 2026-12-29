# Cotton pique, 3 cm across: small raised hexagon knobs with pin holes at the corners, crisp white cotton for collars and shirts
fluff = 0.12       # soft fibres over the threads
@pixel(units=48, out="color height id side twist open")
def cloth(x, y):
    s = x / 4
    r = y / 4
    best, bx, by, me = 9, 0, 0, 0
    for k in range(2):
        cx, cy = floor(s) + 0.5 + 0.5 * k - (s - floor(s) < 0.5) * k, floor(r) + 0.5 + 0.5 * k - (r - floor(r) < 0.5) * k
        dx, dy = s - cx, r - cy
        d = max(abs(dx) * 1.05 + abs(dy) * 0.95, abs(dy) * 1.35)
        if d < best:
            best, bx, by, me = d, dx, dy, 1 + floor(cx * 2) % 24 + 30 * (floor(cy * 2) % 24)
    dome = sqrt(max(1 - (best / 0.56) ** 2, 0))
    f = (by * 5 - floor(by * 5) - 0.5)
    th = sqrt(max(1 - (f / 0.55) ** 2, 0))
    return "#e9e7e1", 0.7 * dome + 0.3 * th * dome, me, 1, 0.5 + 0.5 * sin(6.2832 * (bx * 6 + f)), 1
w    = cloth()
fib  = mix(aniso_noise(scale=(240, 30), octaves=3, gain=0.8, seed=465), aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=288), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=487)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=403)
r    = tile_random(w.id, seed=393).value
body = w.color * (0.3 + 0.66 * w.height + 0.16 * fib + 0.08 * w.twist + 0.06 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0075, tile_size=0.03, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
