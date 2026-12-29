# Snakewood, 25 cm across: dark half-moon letters across deep red-brown, like the skin of a viper, polished
marks = 0.5  # how much is covered in letters
fib  = aniso_noise(scale=(260, 5), octaves=4, gain=0.7, seed=3220)

@pixel(units=1, out="mark")
def letters(x, y):
    p = y * 22 + 1.3 * noise(x, y, 0.09, 0.2, 71) + 0.7 * noise(x, y, 0.035, 0.08, 72)
    row = floor(p)
    k = abs(p - row - 0.5) * 2
    gap = noise(x + 8 / 22 * row, y, 0.07, 0.6, 73) + 0.5 * noise(x + 5 / 22 * row, y, 0.03, 0.4, 74)
    return clamp(1 - k * 0.9 + 0.75 * gap - 0.75 + 0.8 * marks, 0, 1) + 0.12 * fbm(x, y, 0.02, 0.03, 75, 4)
m    = letters().mark.smoothstep(0.22, 0.42)
rim  = (m * (1 - m) * 4).clamp()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=5838)
wood = ramp(0.6 * fib + 0.4 * soft, [(0.2, "#7e3018"), (0.5, "#a44a25"), (0.85, "#c26c3a")])
wood = mix(mix(wood, "#2c1410", m * 0.92), "#5c2413", rim * 0.4)
material(relief=0.0003, tile_size=0.25, base=surface(albedo=wood, roughness=0.14 + 0.06 * fib + 0.05 * m, height=0.5 + 0.06 * fib - 0.03 * m))
