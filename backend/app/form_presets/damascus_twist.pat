# Twisted-bar damascus, 9 cm across: five twisted bars forge-welded side by side, stars and crossing arcs running down each one
etch_ = 0.5        # depth of the acid etch
layers_ = 11       # layers in the billet (5 to 22)
@pixel(units=5, out="f seam")
def form(x, y):
    x, y = x, (y + 0.45) % 5
    j = floor(y)
    v = (y - j - 0.5) * 2
    s = 1 - 2 * (j % 2)
    p = 6.2832 * (x * 0.4 * s + rnd(j, 1, 478)) + 0.25 * noise(x, y, 1.2, 1, 485)
    f = v * cos(p) + (0.28 + 0.12 * noise(x, y, 2, 2, 492)) * sin(p) * 1.4 + 0.03 * fbm(x, y, 0.5, 0.3, 499, 3)
    return f * 0.42, 1 - abs(v)
m    = form()
f    = m.f + 0 * m.seam
band = (0.5 + 0.5 * sin(f * 6.2832 * layers_)).smoothstep(0.3, 0.7)
broad = 0.5 + 0.5 * sin(f * 6.2832 * 3 + 1.3)
tone = (band * (0.7 + 0.3 * broad)).clamp()
fine = fbm(freq=110, octaves=4, gain=0.85, seed=506)
scr  = scratches(count=300, length=(0.02, 0.12), width=0.0006, angle_spread=180, curve=0.2, seed=513)
material(relief=0.0012, tile_size=0.09, base=surface(albedo=mix("#86898c", "#e6e7e6", tone) * (0.92 + 0.13 * fine), metallic=1, roughness=mix(0.48, 0.17, tone) + 0.05 * fine + 0.05 * scr, height=0.4 + 0.5 * etch_ * tone + 0.05 * fine - 0.05 * scr))
