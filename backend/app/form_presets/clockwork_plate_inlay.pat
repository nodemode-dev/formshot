# Clockwork inlay, 30 cm across: brass rings and pins let into black lacquer
worn  = 0.35       # wear on the brass
@pixel(units=6, out="ring pin")
def inlay(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    r = hypot(a, b)
    big = 0.3 + 0.12 * rnd(i, j, 1)
    e = min(abs(r - big), abs(r - big * 0.6))
    s = atan2(b, a) * 12 / 6.2832
    tooth = (abs(r - big - 0.035) < 0.03) * (abs(s - round(s)) < 0.25)
    return max(smoothstep(e, 0.024, 0.012), tooth), smoothstep(hypot(abs(a) - 0.5, abs(b) - 0.5), 0.09, 0.06)
p    = inlay()
on   = max(p.ring, p.pin)
gilt = on.threshold(0.5)
soft = fbm(freq=6, octaves=8, gain=0.66, seed=1)
a    = aniso_noise(scale=(4, 300), octaves=3, gain=0.8, seed=2)
brass = mix("#b8944a", "#dfc27e", 0.6 * soft + 0.4 * a)
col  = mix(mix("#27282c", "#3a3c42", 0.5 * a + 0.5 * soft), mix(brass, "#96794a", soft.smoothstep(0.45, 0.7) * worn), gilt)
material(relief=0.0025, tile_size=0.3, base=surface(albedo=col, metallic=gilt, roughness=mix(0.3 + 0.12 * a, 0.2 + 0.2 * soft * worn, gilt), height=0.4 + 0.45 * on + 0.03 * a))
