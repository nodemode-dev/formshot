# Feather damascus, 10 cm across: pattern-welded steel split and closed again, layers sweeping away from a ragged spine like a quill
etch_ = 0.5        # depth of the acid etch
layers_ = 8       # layers in the billet (4 to 16)
@pixel(units=2, out="f")
def form(x, y):
    x, y = (x + 0.43) % 2, y
    i = floor(x)
    c = x - i - 0.5 + 0.05 * noise(x, y, 1, 0.35, 113) + 0.015 * noise(x, y, 0.2, 0.08, 120)
    a = abs(c)
    s = 1 - 2 * (i % 2)
    return y * 1.0 * s - 0.55 * smoothstep(a, 0, 0.3) * s - 0.35 * a * s + 0.05 * fbm(x, y, 0.35, 0.2, 127, 5) + 0.03 * s * noise(x, y, 0.08, 0.12, 134) * smoothstep(a, 0.12, 0)
f    = form()
band = (0.5 + 0.5 * sin(f * 6.2832 * layers_)).smoothstep(0.3, 0.7)
broad = 0.5 + 0.5 * sin(f * 6.2832 * 3 + 1.3)
tone = (band * (0.7 + 0.3 * broad)).clamp()
fine = fbm(freq=110, octaves=4, gain=0.85, seed=141)
scr  = scratches(count=300, length=(0.02, 0.12), width=0.0006, angle_spread=180, curve=0.2, seed=148)
material(relief=0.0012, tile_size=0.1, base=surface(albedo=mix("#86898c", "#e6e7e6", tone) * (0.92 + 0.13 * fine), metallic=1, roughness=mix(0.48, 0.17, tone) + 0.05 * fine + 0.05 * scr, height=0.4 + 0.5 * etch_ * tone + 0.05 * fine - 0.05 * scr))
