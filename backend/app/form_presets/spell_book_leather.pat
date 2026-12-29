# Spell-book cover, 40 cm across: blue tooled leather with gilt stars, moons and borders, worn corners, studs that glow
glow = 0.5         # light in the studs
@pixel(units=2, out="gilt stud line_")
def cover(x, y):
    px, py = x - floor(x) - 0.5, y - floor(y) - 0.5
    m = max(abs(px), abs(py))
    r, a = hypot(px, py), atan2(py, px)
    g = smoothstep(abs(m - 0.47), 0.008, 0.004)
    g = max(g, smoothstep(abs(m - 0.435), 0.004, 0.002))
    f = (abs(px) + abs(py) - m) * 18
    if m > 0.438 and m < 0.467:
        g = max(g, smoothstep(hypot((f - floor(f) - 0.5) / 18, m - 0.4525), 0.011, 0.007))
    sec = abs(a * 7 / 6.2832 - floor(a * 7 / 6.2832 + 0.5)) * 2
    g = max(g, smoothstep(0.19 - 0.115 * sec - r, 0, 0.004) * smoothstep(r, 0.062, 0.068))
    g = max(g, smoothstep(abs(r - 0.215), 0.005, 0.002))
    g = max(g, smoothstep(abs(r - 0.29), 0.004, 0.002))
    k = a * 24 / 6.2832
    g = max(g, smoothstep(hypot((k - floor(k) - 0.5) * 6.2832 * r / 24, r - 0.252), 0.013, 0.009))
    qx, qy = abs(px) - 0.355, abs(py) - 0.355
    moon = max(hypot(qx, qy) - 0.052, 0.045 - hypot(qx + 0.024, qy + 0.024))
    g = max(g, smoothstep(moon, 0.003, -0.002))
    return g, smoothstep(r, 0.05, 0.03), smoothstep(m, 0.49, 0.5)
c    = cover()
w    = worley(scale=80, bend=0.5, seed=1)
peb  = w.border.smoothstep(0, 0.28)
soft = fbm(freq=5, octaves=8, gain=0.66, seed=2)
rub  = soft.smoothstep(0.55, 0.75)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=3)
hide = mix("#16294a", "#2f4f80", 0.4 * peb + 0.35 * soft + 0.25 * fine)
hide = mix(hide, "#7d6a58", rub * 0.35)
g    = (c.gilt * (soft + 0.2 * fine).smoothstep(0.72, 0.6)).threshold(0.5)
col  = mix(mix(hide, mix("#cf9f45", "#f0cf85", fine), g), "#8fe3ff", c.stud)
material(relief=0.0055, tile_size=0.4, base=surface(albedo=col, metallic=g * (1 - c.stud.threshold(0.5)), roughness=mix(mix(0.52 - 0.12 * peb, 0.26 + 0.12 * fine, g), 0.08, c.stud), height=0.55 + 0.14 * peb * (1 - c.gilt) - 0.22 * c.gilt + 0.35 * c.stud - 0.3 * c.line_ + 0.05 * soft, emissive="#3fc4ff" * c.stud * glow * 4))
