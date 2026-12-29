# Thatch with scalloped ridge, 1.6 m across: cut sedge blocks with scalloped and pointed skirts over long straw, hazel rods pinned across in diamonds
age = 0.3          # greying
ragged = 0.4       # loose ends
@pixel(units=8, out="h1 id rod down")
def lay(x, y):
    x, y = (x + 0) % 8, (y + 1.2) % 8
    v = y / 4
    j = floor(v)
    f = (v - j) * 4
    q = x - 2 * floor(x / 2) - 1
    n = 0.05 * ragged * fbm(x, y, 0.08, 0.6, 3, 3)
    scal = 2.65 + 0.55 * sqrt(max(1 - q * q, 0)) + n
    if j % 2 == 1:
        scal = 2.65 + 0.55 * (1 - abs(q)) + n
    top = f < scal
    d = 9
    if top:
        d = min(abs(f - 0.55), abs(f - 1.95))
        z = abs(((x + 4) % 1.4) * 0)
        t = (f - 0.55) / 1.4
        u = x / 1.3333
        a = abs((u - t) - round(u - t)) * 1.3333 * 0.72
        b = abs((u + t) - round(u + t)) * 1.3333 * 0.72
        if t > 0 and t < 1:
            d = min(d, min(a, b))
    rod = sqrt(max(1 - (d / 0.055) ** 2, 0))
    h = 0.72 + 0.03 * f if top else 0.28 + 0.07 * f
    return h, 1 + j * 2 + top, rod, clamp(scal - f, -0.4, 0.08)
w    = lay()
st   = aniso_noise(scale=(230, 5), octaves=4, gain=0.7, seed=1511)
cl   = aniso_noise(scale=(50, 3), octaves=4, gain=0.6, seed=1512)
ends = (w.down.smoothstep(0.07, 0.0) * w.down.smoothstep(-0.02, 0.0))
tone = (0.5 * st + 0.4 * cl + 0.1).clamp()
top  = w.id in [2, 4]
wall = mix(ramp(tone, ["#86683a", "#b28e52", "#d4b678"]), ramp(tone, ["#6b4f30", "#93734a", "#bd9c68"]), top)
wall = mix(wall, "#8c867a" * (0.5 + tone), age * fbm(freq=4, octaves=8, seed=1514).smoothstep(0.3, 0.7))
shad = w.down.smoothstep(-0.35, 0.0) * (1 - top)
wall = wall * (1 - 0.5 * shad) * (1 + 0.35 * ends * top)
wall = mix(wall, ramp(st, ["#7c5a38", "#b58f62"]), w.rod.smoothstep(0.05, 0.3))
material(relief=0.06, tile_size=1.6, base=surface(albedo=wall, roughness=0.88, height=w.h1 + 0.10 * st + 0.08 * cl + 0.13 * w.rod))
