# Fold-formed copper leaf, 20 cm across: copper folded, forged and opened again, fine ribs fanning from a long midrib, dark liver-of-sulphur in the creases
black = 0.6        # sulphur black in the creases
@pixel(units=2, out="rib mid side")
def form(x, y):
    x, y = (x + 0.43) % 2, y
    i = floor(x)
    s = 1 - 2 * (i % 2)
    a = x - i - 0.5 + 0.03 * noise(x, y, 0.9, 1.0, 684)
    t = y * s + 0.75 * abs(a) ** 0.8 + 0.05 * noise(x, y, 0.35, 0.35, 691)
    k = t * 9
    n = floor(k)
    f = k - n
    c = (n + 90) % 18
    f = f ** (0.6 + 0.9 * rnd(c, i + 3 * (a > 0), 698))
    return (1 - abs(2 * f - 1)) * (0.55 + 0.45 * rnd(c, i + 3 * (a > 0), 705)), smoothstep(abs(a), 0.05, 0), abs(a) * 2
m    = form()
h    = 0.5 * m.rib + 0.5 * m.mid + 0.35 * (1 - m.side)
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=712)
beat = worley(scale=26, bend=0.2, seed=719).f1
soft = fbm(freq=5, octaves=8, gain=0.67, seed=726)
low  = ((1 - m.rib) * 0.6 + soft - 0.85 + 0.6 * black).smoothstep(0, 0.4)
blk  = (low + 0.25 * d.tone - 0.85).smoothstep(0, 0.05).threshold(0.5)
material(relief=0.07, tile_size=0.2, base=surface(albedo=mix(mix(mix("#cf8a62", "#efb48e", 0.6 * d.tone + 0.4 * beat), "#97695a", low), mix("#2f2a2c", "#4d4346", d.tone), blk), metallic=1 - blk, roughness=mix(0.22 + 0.14 * d.tone + 0.15 * low, 0.55, blk), height=h + 0.05 * beat + 0.02 * d.height))
