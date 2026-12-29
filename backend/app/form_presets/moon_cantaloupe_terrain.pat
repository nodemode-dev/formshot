# Cantaloupe terrain moon, 1000 m across: dimpled skin of oval hollows ringed by pinkish ridges with a groove along the top, faint blue frost
frost = 0.45       # blue-white frost in the hollows
@pixel(units=9, out="e v2 id")
def dimple(x, y):
    X = x + 0.22 * fbm(x, y, 0.9, 0.9, 201, 4)
    Y = y + 0.22 * fbm(x, y, 0.9, 0.9, 202, 4)
    f1, f2, me = 9, 9, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 9, gy % 9
            d = hypot(X - gx - 0.5 - 0.7 * (rnd(a, b, 203) - 0.5), Y - gy - 0.5 - 0.7 * (rnd(a, b, 204) - 0.5))
            if d < f1:
                f2, f1, me = f1, d, 1 + a + 9 * b
            elif d < f2:
                f2 = d
    e = f2 - f1
    return e, smoothstep(e, 0.3, 0.13) - 0.75 * smoothstep(e, 0.07, 0.0), me
t    = dimple()
r    = tile_random(t.id, seed=205).value
fine = fbm(freq=60, octaves=6, gain=0.8, seed=206)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=207)
lump = fbm(freq=22, octaves=5, gain=0.6, seed=208)
pit  = t.e.smoothstep(0.2, 0.8)
col  = ramp((0.6 * t.v2.clamp() + 0.4 * fine).clamp(), ["#a89a92", "#c4ada2", "#d9c0b4", "#e6d6cb"]) * (0.85 + 0.25 * soft)
col  = mix(col, "#c9d8dd", (pit * (soft + r - 0.9 + frost)).smoothstep(0, 0.4) * 0.75)
col  = mix(col, "#6f625c", scatter(count=26, size=0.02, scale=(0.3, 1), rough=0.8, seed=209).height.smear(angle=25, length=0.12) * 0.45)
material(relief=0.04, tile_size=1000, base=surface(albedo=col, roughness=0.8, height=0.42 + 0.32 * t.v2 - 0.24 * pit * (0.6 + 0.6 * r) + 0.12 * lump + 0.03 * fine))
