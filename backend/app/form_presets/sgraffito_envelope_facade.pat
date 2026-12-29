# Sgraffito envelope facade, 2.4 m across: Renaissance house front scratched into folded envelopes, dark triangles against pale lime that look like cut stone
faded = 0.35       # lime worn off by rain
hatch = 0.6        # scratched shading lines
@pixel(units=8, out="tone id e s")
def lay(x, y):
    x, y = (x + 0.5) % 8, (y + 0.6) % 8
    j = floor(y / 1.3333)
    u = (x + (j % 2)) % 8
    i = floor(u / 2)
    a, b = u - 2 * i, (y - 1.3333 * j) * 1.5
    n = 0.012 * fbm(x, y, 0.3, 0.3, 4)
    e = min(min(a, 2 - a), min(b, 2 - b)) + n
    d1, d2 = b - a + n, a + b - 2 + n
    t = 2
    if d1 < 0 and d2 < 0:
        t = 0
    elif d1 >= 0 and d2 < 0:
        t = 1
    elif d1 < 0:
        t = 3
    return t, 1 + i + 4 * j, e, min(abs(d1), abs(d2)) * 0.7
w    = lay()
d    = fine_detail(size=0.025, specks=0.5, pits=0.4, cracks=0.3, seed=1201)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1202)
line = ((warp(aniso_noise(scale=(64, 2), octaves=1, seed=1203), amount=0.004, freq=10, seed=1204)) - 0.47).smoothstep(0, 0.05)
shade = ramp(w.tone / 3, [(0, "#d9cfb9"), (0.33, "#b7a888"), (0.66, "#5a5148"), (1, "#8d7f69")], interpolation="constant")
cutl = (w.tone > 0.5).clamp() * line * hatch * w.e.smoothstep(0.06, 0.1)
dark = "#4b443d" * (0.6 + 0.8 * d.tone)
wall = mix(shade, dark, 0.6 * cutl)
rim  = max(w.e.smoothstep(0.055, 0.045) * w.e.smoothstep(0.015, 0.025), w.s.smoothstep(0.022, 0.014) * w.e.smoothstep(0.05, 0.06))
wall = mix(wall, "#e4dbc7", rim * 0.9)
gone = (soft - 0.75 + 0.4 * faded + 0.2 * (d.tone - 0.5)).smoothstep(0, 0.05)
wall = mix(wall, "#8c8070", 0.85 * gone) * (0.6 + 0.8 * d.tone)
material(relief=0.004, tile_size=2.4, base=surface(albedo=wall, roughness=0.92, height=0.6 - 0.35 * cutl - 0.3 * (w.tone == 2).clamp() + 0.2 * rim - 0.3 * gone + 0.2 * d.height))
