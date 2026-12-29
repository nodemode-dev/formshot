# Turn arrows on asphalt, 5 m across: big white lane arrows, straight on and turning, thick paint cracked and scrubbed thin by tyres, sealed seam
wear = 0.4         # how much paint has gone
g    = aggregate(size=0.005, smallest=0.0015, amount=0.9, proud=0.7, seed=501)
@pixel(units=4, out="line_ seam track")
def form(x, y):
    x, y = (x + 1.9) % 4, y
    i, j = floor(x / 2), 0
    a, b = x - 2 * i - 1, y - 2
    if i > 0.5:
        a = -a
        b = b
    r = 0.012 * fbm(x, y, 0.08, 0.08, 508, 3)
    if i < 0.5:
        d = max(abs(a) - 0.09, abs(b - 0.45) - 1.05)
        h = max(abs(a) - 0.4 * (b + 1.5) / 0.95, max(-1.5 - b, b + 0.55))
        d = min(d, h)
    else:
        d = max(abs(a + 0.25) - 0.09, abs(b - 0.6) - 0.9)
        d = min(d, max(abs(b + 0.3 ) - 0.1, max(-0.34 - a, a - 0.1)))
        h = max(abs(b + 0.3) - 0.42 * (0.62 - a) / 0.55, max(0.07 - a, a - 0.62))
        d = min(d, h)
    s = abs(x - 0.02 * noise(x, y, 0.5, 0.5, 515) - 4 * round(x / 4))
    return smoothstep(d + r, 0.012, 0), smoothstep(s, 0.05, 0.04), 0.5 + 0.5 * cos(3.1416 * x)
m    = form()
soft = fbm(freq=6, octaves=8, gain=0.69, seed=522)
p    = rub_off(height=g.height, area=m.line_, density=0.6 * soft + 0.4 * m.track, amount=0.08 + 0.5 * wear, size=0.006, patch=0.09, patchy=1, seed=529)
craze = fractures(mode="network", scale=20, width=0.0014, wiggle=0.4, branches=0.5, detail=50, seed=536).depth * p.coat
d    = fine_detail(size=0.01, specks=0.4, pits=0.3, seed=543)
road = mix("#4c4b4a", "#85817a", g.height * (0.4 + d.tone)) * (0.85 + 0.3 * soft)
white = mix(mix("#d2d0c6", "#ebe9e0", d.tone), "#8b877d", m.track * soft * 0.6)
material(relief=0.004, tile_size=5, base=surface(albedo=mix(mix(mix(road, white, p.coat), "#4b4844", craze * 0.8), "#29282a", m.seam), metallic=0, roughness=mix(mix(0.92, 0.68 + 0.1 * d.tone, p.coat), 0.35, m.seam), height=0.6 * g.height * (1 - 0.7 * m.seam) + 0.18 * p.coat - 0.1 * craze + 0.2 * m.seam))
