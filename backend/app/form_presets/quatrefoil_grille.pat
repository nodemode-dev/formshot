# Quatrefoil grille, 20 cm across: cast-iron radiator grille of four-lobed openings and little diamonds, painted dull bronze
lobe = 0.19        # spread of the four lobes (0.12 to 0.22)
@pixel(units=5, out="d id")
def form(x, y):
    a, b = abs(x - floor(x) - 0.5), abs(y - floor(y) - 0.5)
    q = min(hypot(a - lobe, b), hypot(a, b - lobe)) - 0.215
    d = min(q, max(a, b) - 0.16)
    dia = (1 - a - b) - 0.115
    return min(d, dia), 1 + floor(x) + 5 * floor(y)
m    = form()
on   = m.d.smoothstep(0, 0.02)
lip  = (0.06 - m.d).smoothstep(0, 0.06) * on
a    = aniso_noise(scale=(5, 320), octaves=3, gain=0.78, seed=278)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=285)
tar = 1 - m.d.smoothstep(0, 0.12)
material(relief=0.045, tile_size=0.2, base=surface(albedo=mix(mix("#a5854f", "#d6b985", (0.3 * a + 0.8 * m.d.smoothstep(0.02, 0.1)).clamp()), "#7d6845", tar * 0.5), metallic=on.threshold(0.5), roughness=0.34 + 0.12 * soft + 0.12 * tar, height=0.85 * m.d.smoothstep(0, 0.05) + 0.1 * lip + 0.02 * a, opacity=on))
