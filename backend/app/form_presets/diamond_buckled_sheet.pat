# Diamond-buckled sheet, 30 cm across: thin steel stiffened by a buckling pattern, long diamonds creased across the middle, facets flashing by turns
deep = 0.6         # depth of the facets
@pixel(units=6, out="height id crease")
def form(x, y):
    x, y = (x + 0.2) % 6, (y + 0.23) % 6
    a, b = x / 1.5 + y, x / 1.5 - y
    i, j = floor(a), floor(b)
    p, q = a - i - 0.5, b - j - 0.5
    u, v = p + q, p - q
    e = min(0.5 - max(abs(p), abs(q)), abs(v) * 0.6)
    s = 0 if v < 0 else 1
    return abs(v) + u * u, 1 + s + 2 * ((i + 40) % 10 + 10 * ((j + 40) % 10)), smoothstep(e, 0.03, 0)
m    = form()
hair = aniso_noise(scale=(300, 6), octaves=3, gain=0.8, seed=887)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=894)
smear = soft.smoothstep(0.5, 0.7)
h    = m.height.blur(0.0025)
lid  = tile_random(m.id, seed=901).value
material(relief=0.05, tile_size=0.3, base=surface(albedo=mix(mix("#a9adb0", "#dfe1e2", 0.45 * hair + 0.3 * soft + 0.2 * lid), "#f0eee8", m.crease * 0.4), metallic=1, roughness=0.16 + 0.14 * hair + 0.12 * smear, height=0.3 + (0.3 + deep) * h + 0.01 * hair))
