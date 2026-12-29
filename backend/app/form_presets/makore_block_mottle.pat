# Block mottle makore, 50 cm across: a soft chequer of bright and dull blocks floating in pink-brown wood
blocks= 0.6  # contrast of the blocks
@pixel(units=1, out="block")
def mottle(x, y):
    c = x * 11 + 0.35 * noise(x, y, 0.25, 0.5, 731)
    i = floor(c)
    r = y * 9 + 0.5 * rnd(i % 11, 1, 732) + 0.4 * noise(x, y, 0.2, 0.2, 733) + 0.5 * (i % 2)
    j = floor(r)
    a, b = c - i, r - j
    e = smoothstep(min(a, 1 - a), 0, 0.3) * smoothstep(min(b, 1 - b), 0, 0.25)
    return 0.5 + (rnd(i % 11, j % 9, 734) - 0.5) * e + 0.3 * e * (a - 0.5)
m    = mottle().block
fib  = aniso_noise(scale=(260, 5), octaves=4, gain=0.7, seed=8186)
band = warp(aniso_noise(scale=(9, 1), octaves=3, seed=6112), amount=0.02, freq=3, seed=1870)
t    = (0.5 + (m - 0.5) * (0.3 + 1.2 * blocks) + 0.35 * (fib - 0.5) + 0.3 * (band - 0.5)).clamp()
wood = ramp(t, [(0.05, "#6e3b2c"), (0.4, "#a4644a"), (0.7, "#c98f70"), (1, "#e4bb9b")])
material(relief=0.0007, tile_size=0.5, base=surface(albedo=wood, roughness=0.32 - 0.18 * m * blocks + 0.05 * fib, height=0.45 + 0.2 * m * blocks + 0.05 * fib))
