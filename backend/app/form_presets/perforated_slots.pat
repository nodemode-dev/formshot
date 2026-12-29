# Slotted sheet, 12 cm across: long round-ended slots in staggered rows, punched zinc-plated steel
slot = 0.55        # length of a slot (0.2 to 0.68)
@pixel(units=6, out="d id")
def form(x, y):
    j = floor(y * 4 / 3)
    o = 0.5 * (j % 2)
    i = floor(x - o)
    a, b = x - o - i - 0.5, (y * 4 / 3 - j - 0.5) * 0.75
    d = hypot(max(abs(a) - slot * 0.5, 0), b) - 0.14
    return d, 1 + i % 6 + 6 * j
m    = form()
on   = m.d.smoothstep(0, 0.02)
lip  = (0.06 - m.d).smoothstep(0, 0.06) * on
a    = aniso_noise(scale=(5, 320), octaves=3, gain=0.78, seed=576)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=583)
material(relief=0.02, tile_size=0.12, base=surface(albedo=mix("#9aa0a4", "#ccd0d2", (0.45 * a + 0.35 * soft + 0.3 * lip).clamp()), metallic=on.threshold(0.5), roughness=0.3 + 0.14 * a + 0.1 * soft, height=0.85 * m.d.smoothstep(0, 0.05) + 0.1 * lip + 0.02 * a, opacity=on))
