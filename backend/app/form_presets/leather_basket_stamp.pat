# Basketweave stamped leather, 10 cm across: stamped weave of ribbed blocks crossing at right angles, end bars pressed deep, russet with antique finish
antique = 0.6      # dark finish left in the stamps
@pixel(units=8, out="height deep id")
def stamp(x, y):
    p, q = x + y, x - y
    i, j = floor(p), floor(q)
    a, b = p - i - 0.5, q - j - 0.5
    if (i + j) % 2 > 0.5:
        a, b = b, a
    a += 0.012 * noise(x, y, 1, 1, 2721)
    ribs = abs(a * 3 + 0.5 - floor(a * 3 + 0.5) - 0.5) * 2
    bow = 1 - (b / 0.62) ** 2
    e = min(0.5 - abs(a), 0.5 - abs(b))
    bars = smoothstep(abs(abs(b) - 0.45), 0.035, 0.015) * smoothstep(abs(a), 0.47, 0.43)
    h = (0.35 + 0.65 * bow) * (0.55 + 0.45 * sqrt(max(1 - (1 - ribs) ** 3, 0)))
    return h * smoothstep(abs(a), 0.5, 0.45) - 0.35 * bars, max(max(smoothstep(ribs, 0.35, 0.05) * 0.8, bars), smoothstep(abs(a), 0.44, 0.49)), 1 + (i + j + 32) % 16 + 16 * ((i - j + 32) % 16)
gr   = worley(scale=130, bend=0.6, seed=2722).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2723)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2724)
s    = stamp()
r    = tile_random(s.id, seed=2725).value
col  = mix("#8f4a24", "#c47f45", 0.35 * soft + 0.25 * gr + 0.3 * s.height + 0.1 * r) * (0.86 + 0.24 * fine)
col  = mix(col, "#38200f", s.deep * antique)
rub  = s.height.smoothstep(0.75, 0.95) * soft.smoothstep(0.45, 0.65)
material(relief=0.025, tile_size=0.1, base=surface(albedo=mix(col, "#dca873", rub * 0.5), roughness=0.42 + 0.12 * fine + 0.15 * s.deep - 0.1 * rub, height=s.height + 0.03 * gr))
