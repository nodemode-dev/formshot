# Rya rug, 1 m across: swedish long-pile rug, glowing rings of orange, red and plum melting together, knotted yarn lying downhill
shaggy = 0.8       # how far the yarn hangs over
p    = pile(count=48, kind="cut", lean=shaggy, angle=268, stray=0.35, clump=0.45, splay=0.3, fibres=7, twist=0.5, uneven=0.7, seed=371)
r, s = tile_random(p.id, seed=372).value, tile_random(p.id, seed=373).value
@pixel(units=100, out="out")
def glow(x, y):
    a, b = x - 50 + 5 * noise(x, y, 30, 30, 374), y - 50 + 5 * noise(x, y, 30, 30, 375)
    d = hypot(a, b * 1.1) / 58
    e = hypot(50 - abs(x - 50), 50 - abs(y - 50)) / 34
    t = d if d < 1 else 1
    if e < 1:
        t = max(t, 1) - 0.42 * (1 - e)
    return t
t    = (glow() + 0.16 * (r - 0.5)).clamp()
hue  = ramp(t, [(0, "#f0c25a"), (0.18, "#e89a35"), (0.34, "#d8612c"), (0.5, "#b2332f"), (0.66, "#7a2540"), (0.82, "#4a2347"), (1, "#2c2338")])
hue  = mix(hue, "#e0702f", (s - 0.9).smoothstep(0, 0.02) * 0.6)
fuzz = fbm(freq=160, octaves=4, gain=1.0, seed=376)
material(relief=0.045, tile_size=1.0, base=surface(albedo=hue * (0.3 + 0.85 * p.tone) * (1 - 0.3 * p.gap) * (0.88 + 0.2 * fuzz), roughness=0.92, height=p.height))
