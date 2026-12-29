# Herringbone gear teeth, 40 cm across: double-helical gear rings side by side, slanting teeth meeting in arrows, a relief groove, oil film
wear = 0.5         # bright flanks where the teeth meet
@pixel(units=6, out="height id top g")
def form(x, y):
    x, y = (x + 0.7) % 6, y
    q = x / 3
    i = floor(q)
    u = (q - i - 0.5) * 3
    a = abs(u)
    t = y + 0.8 * a + 0.5 * (i % 2)
    k = floor(t)
    f = abs(t - k - 0.5) * 2
    z = 0.25 + 0.65 * smoothstep(f, 0.82, 0.38)
    top = smoothstep(f, 0.46, 0.38)
    z -= 0.5 * smoothstep(a, 0.09, 0.05) + 0.55 * smoothstep(a, 1.38, 1.42)
    z = z * smoothstep(a, 1.46, 1.42) 
    return max(z, 0), 1 + k % 6 + 7 * i, top * smoothstep(a, 0.07, 0.12) * smoothstep(a, 1.4, 1.36), a
m    = form()
r    = tile_random(m.id, seed=27).value
grind = aniso_noise(scale=(200, 30), octaves=3, gain=0.8, seed=34)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=41)
rub  = m.top * (soft + 0.2 * r - 0.6 + 0.5 * wear).smoothstep(0, 0.25)
low  = (0.3 - m.height).smoothstep(0, 0.2)
material(relief=0.07, tile_size=0.4, base=surface(albedo=mix(mix(mix("#7f8386", "#a7abae", 0.6 * grind + 0.4 * r), "#dcdedf", rub), "#5e574d", low * 0.6), metallic=1, roughness=0.32 + 0.14 * grind - 0.14 * rub + 0.12 * soft, height=m.height + 0.01 * grind))
