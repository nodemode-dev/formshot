# Enamelled wire coils, 6 cm across: copper winding wire laid turn against turn on four bobbins, a second layer started, clear lacquer glow
@pixel(units=4, out="height id flange cross_")
def form(x, y):
    x, y = x, (y + 0.41) % 4
    j = floor(y)
    v = y - j
    if v < 0.09:
        return 0.95 * smoothstep(min(v, 0.09 - v), 0, 0.012), 1, 1, 0
    n = 13
    t = (v - 0.09) / 0.91 * n + 0.18 * noise(x, y, 2.2, 0.8, 165) * smoothstep(min(v - 0.09, 1 - v), 0, 0.15) + 0.02 * sin(3.1416 * x)
    k = floor(t)
    f = (t - k - 0.5) * 2
    z = 0.35 + 0.2 * sqrt(max(1 - f * f, 0))
    me = 2 + k + 14 * j
    w = fract((x + 4 * rnd(j, 1, 172)) / 4)
    lim = 0.09 + 0.91 * (0.25 + 0.5 * rnd(j, 2, 179)) 
    t2 = t + 0.5
    k2 = floor(t2)
    top = k2 < n * (0.3 + 0.4 * rnd(j, 2, 186)) + (w > 0.5) and k2 > 0
    if top:
        f = (t2 - k2 - 0.5) * 2
        z = 0.52 + 0.2 * sqrt(max(1 - f * f, 0))
        me = 100 + k2 + 14 * j
    return z, me, 0, 0
m    = form()
gloss = 0.7        # gloss of the enamel
r    = tile_random(m.id, seed=193).value
fine = fbm(freq=90, octaves=3, gain=0.85, seed=200)
low  = 1 - cavity(m.height, radius=0.006, strength=9)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=207)
wire_ = mix(mix("#b8643c", "#e39a68", 0.6 * r + 0.4 * soft), "#865038", low.clamp() * 0.6) + 0 * m.cross_
material(relief=0.1, tile_size=0.06, base=surface(albedo=mix(wire_, mix("#2f2e2c", "#4a4845", fine), m.flange), metallic=1 - m.flange.threshold(0.5), roughness=mix(0.42 - 0.32 * gloss + 0.08 * fine + 0.1 * r, 0.55, m.flange), height=m.height))
