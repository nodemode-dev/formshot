# Cast-iron column radiator, 60 cm across: rounded columns bolted side by side under old silver-bronze paint, scroll relief down the front, dust between
dust = 0.4         # dust and dirt between the columns
@pixel(units=5, out="height id relief_")
def form(x, y):
    x, y = (x + 0.3) % 5, (y + 0.5) % 5
    i = floor(x)
    u = (x - i - 0.5) * 2
    v = y / 5 * 2
    w = v - floor(v)
    e = min(w, 1 - w) * 3
    b = 0.84 * sqrt(1 - (1 - min(e / 0.35, 1)) ** 2 * 0.8)
    z = sqrt(max(1 - (u / b) ** 2, 0)) if abs(u) < b else 0
    hub = 1 - hypot(max(abs(u) - 1, 0), (e - 0.3) / 0.27)
    if hub > 0:
        z = max(z, 0.72 * sqrt(hub))
    t = v * 4
    k = fract(t) - 0.5
    s = 1 - 2 * (floor(t) % 2)
    r, a = hypot(u / 1.0, k * 1.5), atan2(k * 1.5, u * s) / 6.2832
    q = r / 0.26 - a
    sc = smoothstep(abs(q - round(q)), 0.2, 0.08) * smoothstep(r, 0.6, 0.5) * smoothstep(e, 0.55, 0.75)
    return z + 0.07 * sc * (z > 0.3), 1 + i, sc
m    = form()
d    = fine_detail(size=0.02, specks=0.3, pits=0.4, bumps=0.2, seed=907)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=914)
low  = 1 - cavity(m.height, radius=0.02, strength=5)
dirt = (low + 0.3 * soft - 0.5 + 0.5 * dust).smoothstep(0, 0.5)
k    = peel_off(height=m.height, amount=0.05, size=0.015, rough=0.7, seed=921)
paint = mix("#9d9a90", "#c9c6ba", 0.5 * d.tone + 0.5 * soft)
material(relief=0.11, tile_size=0.6, base=surface(albedo=mix(mix(paint, "#544c42", dirt * 0.8), mix("#4a3029", "#6e4738", d.tone), k.gone), metallic=0, roughness=0.36 + 0.14 * d.tone + 0.3 * dirt + 0.2 * k.gone, height=m.height + 0.02 * d.height - 0.01 * k.gone))
