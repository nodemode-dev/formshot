# Waterfall bubinga, 70 cm across: folds of rose-brown wood spilling down in repeated curtains, darker under each fall
falls = 0.6  # depth of the falls
@pixel(units=1, out="fall silk")
def cascade(x, y):
    q = x * 7 + 0.5 * noise(x, y, 0.35, 0.7, 721)
    c = floor(q)
    k = q - c
    arc = 0.055 * sin(3.14159 * k) * (0.6 + 0.8 * rnd(c % 7, 1, 722))
    p = (y + arc + 0.045 * noise(x, y, 0.4, 0.2, 723)) * 9 + 0.45 * rnd(c % 7, 2, 722) * smoothstep(k, 0, 0.15) * smoothstep(k, 1, 0.85)
    f = p - floor(p)
    return smoothstep(f, 0, 0.12) * (1 - 0.85 * smoothstep(f, 0.1, 1)), 0.5 + 0.5 * fbm(q * 0.14, y + arc, 0.006, 0.16, 724, 4, 0.75)
f    = cascade()
soft = fbm(freq=3, octaves=5, gain=0.55, seed=7971)
t    = (0.3 + 0.35 * f.silk + falls * 0.55 * (f.fall - 0.35) + 0.2 * (soft - 0.5)).clamp()
wood = ramp(t, [(0.05, "#4e1f1a"), (0.3, "#7e3a2c"), (0.55, "#ad6348"), (0.9, "#d9a181")])
material(relief=0.0016, tile_size=0.7, base=surface(albedo=wood, roughness=0.12 + 0.14 * (1 - f.fall), height=0.45 + 0.3 * f.fall * falls + 0.06 * f.silk))
