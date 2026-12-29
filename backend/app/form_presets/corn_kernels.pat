# Corn on the cob, 8 cm across: tight rows of plump yellow kernels, some white, dimpled crowns, silk between
white_ = 0.18      # share of white kernels
@pixel(units=10, out="height id a b")
def cob(x, y):
    i = floor(x)
    v = y * 1.4 + 0.5 * (i % 2) + 0.12 * rnd(i, 1, 2)
    j = floor(v)
    a, b = x - i - 0.5, v - j - 0.5
    w = 0.475 + 0.02 * rnd(i, j % 14, 3)
    d = (abs(a) / w) ** 3.2 + (abs(b) / 0.48) ** 2.8
    h = max(1 - d, 0) ** 0.45
    dim = 0.12 * smoothstep(hypot(a, b * 0.8), 0.24, 0.0)
    return h - dim, 1 + i + 10 * (j % 14), a, b
k    = cob()
r, q = tile_random(k.id, seed=1).value, tile_random(k.id, seed=2).value
soft = fbm(freq=20, octaves=4, gain=0.55, seed=3)
silk = scratches(count=70, length=(0.1, 0.4), width=0.0016, angle=90, angle_spread=30, curve=0.5, seed=4) * k.height.smoothstep(0.7, 0.2)
col  = mix("#e0a21c", "#f8d04e", 0.5 * r + 0.3 * k.height + 0.2 * soft)
col  = mix(col, "#f5ecd2", (white_ - q).smoothstep(0, 0.01) * 0.85)
col  = mix(col, "#b87a1a", k.height.smoothstep(0.5, 0.05) * 0.7)
material(relief=0.045, tile_size=0.08, base=surface(albedo=mix(col, "#e6dba8", silk * 0.7), roughness=0.2 + 0.12 * soft, height=0.9 * k.height + 0.08 * r))
