# Burnished black pottery, 22 cm across: stone-polished black clay, matt painted bands of steps, waves and feathers against the shine
polish = 0.6       # polish of the shiny parts
gloss = 0.5        # how glossy it is
@pixel(units=8, out="matt line_")
def bands(x, y):
    j = floor(y / 2)
    f = y - 2 * j
    m = j % 4
    if f < 0.12 or f > 1.88:
        return 0, 1
    g = (f - 0.12) / 1.76
    if m == 0:
        a = abs(fract(x / 2) - 0.5) * 2
        s = floor(g * 5) / 5 + 0.1
        return a < s, 0
    if m == 1:
        i = floor(x * 1.5)
        a = fract(x * 1.5) - 0.5
        w = 0.46 * sqrt(max(1 - (max(0.55 - g, 0) / 0.5) ** 2, 0)) if g < 0.55 else 0.46 * (1 - (g - 0.55) * 1.5)
        tip = abs(a) < w and g > 0.06
        return tip * (abs(a) > 0.05) * (1 if g < 0.42 or g > 0.52 else 0), 0
    if m == 2:
        c = 0.5 + 0.3 * sin(x * 1.5708)
        c2 = 0.5 + 0.3 * sin(x * 1.5708 + 0.55)
        return abs(g - c) < 0.09 or abs(g - c) > 0.3, 0
    u, w = fract(x * 0.5 + g * 0.88), fract(x * 0.5 - g * 0.88)
    return (u < 0.5) == (w < 0.5), 0
p    = bands()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=106)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=114)
stone = warp(aniso_noise(scale=(5, 120), octaves=3, gain=0.7, seed=125), amount=0.015, seed=132)
mt   = p.matt.blur(0.0012)
material(relief=0.0012, tile_size=0.22, base=surface(albedo=mix(mix("#29282a", "#434244", 0.5 * soft + 0.5 * stone), mix("#5a5653", "#74706b", 0.5 * fine + 0.5 * soft), mt),
    roughness=((mix(0.32 - 0.26 * polish + 0.12 * stone, 0.88, mt)) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.2 * soft + 0.08 * stone * (1 - mt) + 0.1 * mt + 0.03 * fine * mt - 0.25 * p.line_))
