# Herringbone sisal carpet, 30 cm across: stiff plant fibre yarns woven in broad zigzag, natural straw with darker weft, hard-wearing hall flooring
fibrous = 0.5      # split fibres sticking out
@pixel(units=48, out="height id along dark")
def twill(x, y):
    k = floor(x / 12)
    s = 1 - 2 * (k % 2)
    a = x % 12
    v = y + s * a * 1.0
    i, j = floor(x / 1.0), floor(v / 4)
    f = (v / 4 - j - 0.5) * 2
    lane = x - floor(x) - 0.5
    over = abs(f) < 0.62
    if over:
        z = sqrt(1 - (f / 0.62) ** 2) * (0.62 + 0.38 * sqrt(max(1 - (lane / 0.56) ** 2, 0)))
        return 0.3 + 0.7 * z, 1 + i % 48 + 48 * (j % 12), y * 2.0 + lane, 0
    m = floor(y)
    g = y - m - 0.5
    return 0.42 * sqrt(max(1 - (g / 0.56) ** 2, 0)), 1000 + m % 48 + 48 * k, x * 2.0 + g, 1
t    = twill()
r    = tile_random(t.id, seed=281).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=282)
f1   = aniso_noise(scale=(220, 30), octaves=4, gain=0.8, seed=283)
hair = scratches(count=900, length=(0.02, 0.07), width=0.001, angle_spread=70, angle=90, curve=0.4, seed=284)
yarn = mix(mix("#9c8052", "#dcc594", (0.4 * r + 0.35 * f1 + 0.3 * fuzz).clamp()), mix("#5f4a30", "#8f7348", fuzz), t.dark) * (0.45 + 0.6 * t.height)
material(relief=0.009, tile_size=0.3, base=surface(albedo=mix(yarn, "#e9d9b2", hair * fibrous * 0.7), roughness=0.78 + 0.12 * fuzz, height=0.82 * t.height + 0.08 * f1 + 0.05 * fuzz + 0.06 * hair * fibrous))
