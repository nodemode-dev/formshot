# Raindrop damascus, 10 cm across: pattern-welded steel full of drilled drops, each a tight target of rings in a watered ground
etch_ = 0.5        # depth of the acid etch
layers_ = 7       # layers in the billet (4 to 14)
@pixel(units=7, out="f")
def form(x, y):
    f = 0.2 * fbm(x, y, 2.5, 1.2, 804, 4)
    q = 7 / 8
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        for n in range(3):
            i = floor(x - o) + n - 1
            c = (i + 7) % 7 + 7 * ((j + 16) % 16 % 8)
            r = hypot(x - i - o - 0.5 - 0.12 * (rnd(c, 1, 811) - 0.5), y - (j + 0.5) * q - 0.12 * (rnd(c, 2, 818) - 0.5)) * (1 + 0.05 * noise(x, y, 0.3, 0.3, 825))
            f += 0.75 * (1 - smoothstep(r, 0.0, 0.5)) * (0.8 + 0.3 * rnd(c, 3, 832))
    return f
f    = form()
band = (0.5 + 0.5 * sin(f * 6.2832 * layers_)).smoothstep(0.3, 0.7)
broad = 0.5 + 0.5 * sin(f * 6.2832 * 3 + 1.3)
tone = (band * (0.7 + 0.3 * broad)).clamp()
fine = fbm(freq=110, octaves=4, gain=0.85, seed=839)
scr  = scratches(count=300, length=(0.02, 0.12), width=0.0006, angle_spread=180, curve=0.2, seed=846)
material(relief=0.0012, tile_size=0.1, base=surface(albedo=mix("#86898c", "#e6e7e6", tone) * (0.92 + 0.13 * fine), metallic=1, roughness=mix(0.48, 0.17, tone) + 0.05 * fine + 0.05 * scr, height=0.4 + 0.5 * etch_ * tone + 0.05 * fine - 0.05 * scr))
