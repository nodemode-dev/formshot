# Mammatus clouds, 1000 m across: hanging pouches under a storm anvil lit gold and violet by a low sun
sunset = 0.6       # warmth of the light
@pixel(units=7, out="h id")
def pouch(x, y):
    X = x + 0.12 * fbm(x, y, 0.8, 0.8, 51, 3)
    Y = y + 0.12 * fbm(x, y, 0.8, 0.8, 52, 3)
    s, best, me = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 7, gy % 7
            dx, dy = X - gx - 0.5 - 0.6 * (rnd(a, b, 53) - 0.5), Y - gy - 0.5 - 0.6 * (rnd(a, b, 54) - 0.5)
            q = 0.55 + 0.35 * rnd(a, b, 55)
            z = max(0, 1 - (dx * dx + dy * dy) / (q * q)) ** 0.75 * (0.5 + 0.5 * rnd(a, b, 56))
            s += z ** 4
            if z > best:
                best, me = z, 1 + a + 7 * b
    return s ** 0.25, me
p    = pouch()
soft = fbm(freq=3, octaves=6, gain=0.55, seed=57)
fine = warp(fbm(freq=12, octaves=6, gain=0.55, seed=58), amount=0.03, freq=6, octaves=3, seed=59)
h    = p.h + 0.12 * fine
side = (h - h.offset(shift=(0.02, 0.012))).levels(-0.35, 0.35)
cool = mix("#4c5063", "#8d8fa0", h.smoothstep(0.1, 1))
warm = ramp(side, [(0.1, "#54465c"), (0.45, "#a8705a"), (0.7, "#e0a55e"), (1, "#f0d8a0")])
col  = mix(cool, warm, sunset * (0.4 + 0.7 * side).clamp()) * (0.85 + 0.25 * fine + 0.1 * soft)
material(relief=0.12, tile_size=1000, base=surface(albedo=col, roughness=0.93, height=h + 0.2 * soft))
