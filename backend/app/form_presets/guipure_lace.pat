# Guipure lace, 16 cm across: heavy raised blossoms and rings held only by thin bars with tiny loops, no net between, white cotton
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@pixel(units=4, out="height side id twist")
def lace_(x, y):
    t, tw, me = 0, 0, 0
    for k in range(2):
        px, py = x - k, y - k
        px, py = px - 2 * round(px / 2), py - 2 * round(py / 2)
        r, a = hypot(px, py), atan2(py, px)
        pet = 0.5 + 0.17 * abs(cos(3 * a)) ** 0.7
        s = pet - r
        if s > 0:
            rim = cord(s - 0.045, 0.045)
            rays = 0.5 + 0.5 * cos(60 * a + 8 * r)
            z = max(rim, (s > 0.09 and r > 0.21) * (0.55 + 0.16 * rays))
            z = max(z, cord(r - 0.2, 0.05))
            z = max(z, (r < 0.12) * (0.6 + 0.4 * cord(r, 0.13)))
            if abs(s - 0.17) < 0.028 and r > 0.25:
                z = 0
            if z > t:
                t, tw, me = z, a * 9.549 + r * 14, 1 + k + 2 * floor((a + 3.1416) / 1.0472)
    for k in range(2):
        px, py = x - 1 + k, y - k
        px, py = px - 2 * round(px / 2), py - 2 * round(py / 2)
        r, a = hypot(px, py), atan2(py, px)
        z = max(cord(r - 0.3, 0.045), 0.85 * cord(r - 0.17, 0.03))
        z = max(z, 0.8 * cord(hypot(px - 0.3 * cos(round(a / 0.7854) * 0.7854) * 1.22, py - 0.3 * sin(round(a / 0.7854) * 0.7854) * 1.22), 0.055))
        d = min(abs(px), abs(py))
        if r > 0.3 and r < 0.62:
            z = max(z, 0.6 * cord(d, 0.028))
            z = max(z, 0.62 * cord(hypot(d, max(abs(px), abs(py)) - 0.42), 0.05))
        if r < 0.17:
            z = max(z, 0.6 * cord(d, 0.025))
        if z > t:
            t, tw, me = z, a * 6 + r * 20, 20 + k
    return t, 0, me, 0.5 + 0.5 * sin(6.2832 * tw)
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=343)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=705), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=100), w.side)
r    = tile_random(w.id, seed=135).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#b5ad9c", "#f0ece2", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
under = "#3a3633"
body = mix(under, yarn, on)

material(relief=0.012, tile_size=0.16, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on, opacity=on))
