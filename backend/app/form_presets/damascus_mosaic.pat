# Mosaic damascus, 12 cm across: stacked square tiles of welded steel, a folded cross and star in each, mirrored from tile to tile
etch_ = 0.5        # depth of the acid etch
layers_ = 11       # layers in the billet (5 to 22)
@pixel(units=4, out="f seam")
def form(x, y):
    x, y = (x + 0.3) % 4, (y + 0.3) % 4
    i, j = floor(x), floor(y)
    u, v = abs(x - i - 0.5) + 0.012 * noise(x, y, 0.4, 0.4, 347), abs(y - j - 0.5) + 0.012 * noise(x, y, 0.4, 0.4, 354)
    r, a = hypot(u, v), atan2(v, u)
    w = 0.5 + 0.5 * cos(8 * a)
    f = max(u, v) * (0.75 + 0.5 * w) + 0.35 * smoothstep(r, 0.1, 0.5) * cos(4 * a)
    if (i + j) % 2 > 0.5:
        f = 0.8 * r + 0.3 * abs(u - v) * (1 - r) + 0.18 * cos(4 * a) * smoothstep(r, 0, 0.25)
    return f, smoothstep(0.5 - max(u, v), 0.012, 0.004)
m    = form()
f    = m.f + 0.02 * m.seam
band = (0.5 + 0.5 * sin(f * 6.2832 * layers_)).smoothstep(0.3, 0.7)
broad = 0.5 + 0.5 * sin(f * 6.2832 * 3 + 1.3)
tone = (band * (0.7 + 0.3 * broad)).clamp()
fine = fbm(freq=110, octaves=4, gain=0.85, seed=361)
scr  = scratches(count=300, length=(0.02, 0.12), width=0.0006, angle_spread=180, curve=0.2, seed=368)
material(relief=0.0012, tile_size=0.12, base=surface(albedo=mix("#86898c", "#e6e7e6", tone) * (0.92 + 0.13 * fine), metallic=1, roughness=mix(0.48, 0.17, tone) + 0.05 * fine + 0.05 * scr, height=0.4 + 0.5 * etch_ * tone + 0.05 * fine - 0.05 * scr))
