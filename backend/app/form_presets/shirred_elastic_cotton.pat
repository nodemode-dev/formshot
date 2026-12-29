# Shirred cotton, 16 cm across: many rows of thin elastic draw the cloth into small even puffs, summer dress in sunflower yellow
puff = 0.6         # size of the puffs
@pixel(units=12, out="h_ thread row")
def shir(x, y):
    j = floor(y)
    f = y - j
    env = sin(3.1416 * f)
    n = 2.6
    a = 0.5 + 0.5 * sin(6.2832 * (x * n * 10 / 10.4 + 0.18 * noise(x, y, 1.1, 0.9, 941)) + 0.7 * noise(x, y, 2, 2, 942))
    n2 = round(12 * n) / 12
    a = 0.5 + 0.5 * sin(6.2832 * (x * n2 + 0.22 * noise(x, y, 0.8, 1.1, 941)))
    b = 0.5 + 0.5 * sin(6.2832 * (x * n2 * 2 + 0.3 * noise(x, y, 0.5, 0.6, 943)))
    st = smoothstep(min(f, 1 - f), 0.05, 0.02) * smoothstep(abs(x * 4 - floor(x * 4) - 0.5), 0.4, 0.3)
    return env ** 0.6 * (0.35 + 0.65 * (0.72 * a + 0.28 * b)), st, j
p    = shir()
gx, gy = aniso_noise(scale=(360, 50), octaves=3, gain=0.8, seed=880), aniso_noise(scale=(50, 360), octaves=3, gain=0.8, seed=780)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=769)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=328)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
body = mix("#c98a1c", "#f3cd58", (0.6 * p.h_ + 0.4 * yarn).clamp()) * (0.92 + 0.12 * soft)
body = mix(body, "#f0e3b8", p.thread * 0.8)
material(relief=0.013, tile_size=0.16, base=surface(albedo=body, roughness=0.86, height=(0.35 + puff) * p.h_ + 0.04 * yarn + 0.08 * p.thread))
