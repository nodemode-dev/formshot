# Sebka lattice tile, 80 cm across: lobed and pointed net of raised buff clay round pools of green glaze, almohad minaret tracery
ribbon = 0.07       # width of the ribbon (0.035 to 0.105)
vary = 0.35         # how much one field differs from the next
shades = ["#1f6b4f", "#2b8a6b"]
@pixel(units=6, out="height id edge kind_color uv")
def lay(x, y):
    u, v = x + y * 0.5, x - y * 0.5
    a = 0.16 * abs(sin(6.2831853 * v)) * (0.6 + 0.8 * (v - floor(v)))
    b = 0.16 * abs(sin(6.2831853 * u)) * (0.6 + 0.8 * (u - floor(u)))
    p, q = u + a, v + b
    e = min(abs(p - round(p)), abs(q - round(q))) * 0.8
    i, j = floor(p), floor(q)
    cx, cy = (i + j + 1) / 2, i - j
    me = 1 + (round(2 * cx) + 48) % 12 + 12 * ((cy + 24) % 6)
    k = (cy + 24) % 2
    return smoothstep(e, 0.02, 0.08), me, e, shades[k], (((x - cx + 9) % 6) - 3, ((y - cy + 9) % 6) - 3)
t    = lay()
r    = tile_random(t.id, seed=413).value
pool = fbm(freq=18, octaves=5, gain=0.58, seed=499)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.15, seed=57)
band = t.edge.smoothstep(ribbon + 0.008, ribbon - 0.004)
rand = t.edge.smoothstep(ribbon + 0.028, ribbon + 0.014)
crest = (1 - (t.edge / ribbon).clamp(0, 1).pow(2)) * band
field = t.kind_color * (1 + vary * (1.4 * r - 0.7) + 0.7 * (pool - 0.5)) * (0.75 + 0.5 * d.tone)
cloth = mix("#a78c69", "#cfb792", 0.5 * pool + 0.5 * d.tint)
material(relief=0.012, tile_size=0.8, base=surface(albedo=mix(mix(field, "#40301f", 0.8 * rand), cloth, band),
    roughness=0.08 + 0.14 * pool + 0.12 * band + 0.1 * rand * (1 - band), height=0.5 * band + 0.35 * crest + 0.1 * pool * (1 - band) + 0.03 * d.height - 0.06 * d.pits))
