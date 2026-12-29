# Seahorse armour, 4 cm across: bony rings crossed by ridges, a blunt knob at every crossing, dished skin between
knobs = 0.6        # height of the knobs
@pixel(units=8, out="ridge knob dish side")
def ribs(x, y):
    a = x + 0.12 * noise(x, y, 2, 2, 1541)
    b = y + 0.14 * noise(x, y, 2, 2, 1542) + 0.16 * abs(a - floor(a) - 0.5)
    p, q = a - round(a), b - round(b)
    i, j = round(a) % 8, round(b) % 8
    w = 0.085 + 0.02 * rnd(i, j, 1543)
    r1 = exp(-((q / w) ** 2))
    r2 = exp(-((p / (w * 0.8)) ** 2)) * 0.75
    d = hypot(p, q)
    big = 0.7 + 0.6 * rnd(i, j, 1544)
    return max(r1, r2), exp(-((d / 0.17) ** 2)) * big, smoothstep(max(r1, r2), 0.4, 0.0), i / 8
s    = ribs()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1551)
fine = fbm(freq=60, octaves=6, gain=0.8, seed=1552)
grain = aniso_noise(scale=(40, 160), octaves=3, gain=0.7, seed=1553)
col  = mix("#a8662a", "#e0a94e", 0.5 * soft + 0.3 * s.ridge + 0.25 * fine)
col  = mix(col, "#6b3b22", s.dish * grain.smoothstep(0.4, 0.7) * 0.7)
col  = mix(col, "#f0dba6", s.knob.smoothstep(0.35, 0.9) * 0.8)
material(relief=0.08, tile_size=0.04, base=surface(albedo=col * (0.8 + 0.3 * fine), roughness=0.5 + 0.16 * fine, height=0.4 * s.ridge + (0.15 + 0.6 * knobs) * s.knob + 0.05 * grain * s.dish + 0.04 * fine))
