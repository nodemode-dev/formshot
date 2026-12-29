# Rocker-grained paint, 80 cm across: painted wood grain rolled with a rubber heel, flame arches and wavering lines in brown glaze on buff
glaze = 0.6        # strength of the glaze
@pixel(units=4, out="line rough_ id")
def form(x, y):
    x, y = (x + 0.45) % 4, y
    i = floor(x)
    u = (x - i - 0.5) * 2
    s = 1 - 2 * (i % 2)
    yy = y + 4 * rnd(i, 1, 556)
    t = fract(yy / 4)
    p = 0.5 + 0.5 * cos(6.2832 * t)
    w = u + 0.08 * noise(x, y, 0.8, 1.4, 563)
    arch = abs(w) ** 1.6 * 1.0
    f = arch * (2.5 + 5 * p) + (yy * 2.0 * s) * 1.0
    line_ = w * 6 + 0.7 * noise(x, y, 0.5, 2.5, 570)
    m = smoothstep(abs(w), 0.55, 0.72)
    a = 0.5 + 0.5 * cos(6.2832 * f)
    b = 0.5 + 0.5 * cos(6.2832 * line_)
    return mix(a, b, m), m, 1 + i
m    = form()
r    = tile_random(m.id, seed=577).value
comb = aniso_noise(scale=(300, 10), octaves=3, gain=0.85, seed=584)
v    = (m.line + 0.7 * (comb - 0.5) - 0.42).smoothstep(0, 0.22)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=591)
d    = fine_detail(size=0.02, specks=0.2, pits=0.12, seed=598)
material(relief=0.001, tile_size=0.8, base=surface(albedo=mix(mix("#d8ae72", "#e6c48d", 0.5 * soft + 0.5 * r), mix("#74451f", "#94602f", comb), v * (0.45 + 0.55 * glaze)), metallic=0, roughness=0.24 + 0.1 * comb + 0.08 * d.tone, height=0.5 + 0.16 * v + 0.05 * d.height))
