# Ladder-pattern damascus, 10 cm across: pattern-welded steel with rungs across the bar, layers bowed into long ovals between them
etch_ = 0.5        # depth of the acid etch
layers_ = 12       # layers in the billet (6 to 24)
@pixel(units=1, out="f")
def form(x, y):
    a = 6.2832 * (y * 4 + 0.05 * noise(x, y, 0.3, 0.2, 690))
    rung = (0.5 + 0.5 * cos(a)) ** 1.5
    return 0.62 * rung + 0.1 * cos(6.2832 * x * 2 + 2.0 * sin(6.2832 * y)) * rung + 0.045 * fbm(x, y, 0.2, 0.05, 697, 4) + 0.12 * sin(6.2832 * x)
f    = form()
band = (0.5 + 0.5 * sin(f * 6.2832 * layers_)).smoothstep(0.3, 0.7)
broad = 0.5 + 0.5 * sin(f * 6.2832 * 3 + 1.3)
tone = (band * (0.7 + 0.3 * broad)).clamp()
fine = fbm(freq=110, octaves=4, gain=0.85, seed=704)
scr  = scratches(count=300, length=(0.02, 0.12), width=0.0006, angle_spread=180, curve=0.2, seed=711)
material(relief=0.0012, tile_size=0.1, base=surface(albedo=mix("#86898c", "#e6e7e6", tone) * (0.92 + 0.13 * fine), metallic=1, roughness=mix(0.48, 0.17, tone) + 0.05 * fine + 0.05 * scr, height=0.4 + 0.5 * etch_ * tone + 0.05 * fine - 0.05 * scr))
