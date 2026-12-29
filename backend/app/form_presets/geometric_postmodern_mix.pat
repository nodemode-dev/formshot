# 1980s postmodern shapes, 80 cm across: big circles, half rounds, wedges and steps filled with stripes, grids and dots, crossed by zigzags
washed = 0.12   # faded by washing
creased = 0.35   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
things = [
    (0.111, 0.097, 4.088, 0.072, 0, 0, "#ef9ab0"), (0.093, 0.382, 5.713, 0.076, 2, 1, "#e8604c"), (0.12, 0.591, 0.57, 0.083, 4, 2, "#ef9ab0"),
    (0.095, 0.853, 3.94, 0.098, 1, 3, "#ef9ab0"), (0.382, 0.089, 1.388, 0.087, 1, 2, "#3f9fa5"), (0.358, 0.347, 0.74, 0.079, 3, 3, "#3f9fa5"),
    (0.343, 0.631, 1.18, 0.073, 0, 0, "#e8604c"), (0.38, 0.885, 3.117, 0.086, 2, 1, "#f2c63c"), (0.622, 0.159, 2.271, 0.077, 2, 0, "#3f9fa5"),
    (0.641, 0.355, 3.607, 0.086, 4, 1, "#f2c63c"), (0.643, 0.608, 6.155, 0.074, 1, 2, "#6a5fb0"), (0.598, 0.862, 5.861, 0.083, 3, 3, "#e8604c"),
    (0.896, 0.131, 5.498, 0.079, 3, 2, "#f2c63c"), (0.883, 0.381, 2.865, 0.095, 0, 3, "#f2c63c"), (0.873, 0.638, 0.381, 0.091, 2, 0, "#ef9ab0"),
    (0.914, 0.901, 1.787, 0.082, 4, 1, "#f2c63c")]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#efece4"
    c = mix(c, "#2b2c30", ink(0.0016 - hypot(near(x, 0.03125), near(y - 0.015625 * (round(x * 32) % 2), 0.03125)) - 9 * step(noise(x, y, 0.3, 0.3, 681), 0.1)))
    for X, Y, A, L, N, F, K in things:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        d = L - hypot(u, v)
        if N == 1:
            d = min(L - hypot(u, v), v + 0.2 * L)
        if N == 2:
            d = min(0.6 * L - v, v * 0.5 + 0.55 * L - 0.87 * abs(u))
        if N == 3:
            d = min(1.25 * L - abs(u), 0.022 - abs(v - 0.05 * (abs(near(u, 0.09)) * 22 - 0.5)) * 0.66)
        if N == 4:
            d = min(min(L - abs(u), L - abs(v)), 0.04 + floor(u / 0.045) * 0.045 - v)
        c = mix(c, "#2b2c30", ink(d + 0.004))
        c = mix(c, K, ink(d))
        if N != 3:
            if F == 1:
                c = mix(c, "#2b2c30", ink(min(d, 0.0035 - abs(near(u, 0.02)))))
            if F == 2:
                c = mix(c, "#efece4", ink(min(d, 0.006 - hypot(near(u, 0.028), near(v, 0.028)))))
            if F == 3:
                c = mix(c, "#efece4", ink(min(d, 0.002 - min(abs(near(u, 0.026)), abs(near(v, 0.026))))))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=784)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=785)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=786)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=787).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=788).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0107, tile_size=0.8, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
