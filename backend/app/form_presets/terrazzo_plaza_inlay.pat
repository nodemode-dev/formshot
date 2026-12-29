# Terrazzo plaza inlay, 2.4 m across: ground outdoor terrazzo in sweeping bands of charcoal, coral and cream chips parted by thin brass strips
polish = 0.5       # polish
grime = 0.25       # footmarks and dust
@pixel(units=8, out="zone strip")
def lay(x, y):
    a = y + 0.9 * sin(6.2831853 * x / 8) + 0.35 * sin(6.2831853 * x / 4 + 1)
    b = x + 0.7 * sin(6.2831853 * y / 8 + 2)
    v = a / 8 * 5
    j = floor(v)
    jj = (j + 10) % 5
    f = (v - j)
    s1 = min(f, 1 - f) * 1.6 * 0.78
    c = hypot((x - 4), (y - 4) * 1.0) 
    z = jj % 3 if jj < 4 else 1
    r = abs(c - 1.9)
    if c < 1.9:
        z = (z + 1) % 3
    return z, smoothstep(min(s1, r), 0.030, 0.018)
w    = lay()
k    = aggregate(size=0.013, smallest=0.002, amount=0.85, large=0.4, proud=0, angular=1, rough=0.1, seed=2141)
own  = tile_random(k.id, seed=2142).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=2143)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2144)
c1   = ramp(own, ["#5b5d61", "#83827f", "#d3cdc1", "#3c3e42"])
c2   = ramp(own, ["#b0604c", "#d9b7a0", "#8a4a3e", "#e2d6c6"])
c3   = ramp(own, ["#c9b793", "#8f8a80", "#e6dfd0", "#a98a63"])
m0, m1, m2 = (w.zone == 0).clamp(), (w.zone == 1).clamp(), (w.zone == 2).clamp()
bind = m0 * "#46484c" + m1 * "#c08672" + m2 * "#d8cfbb"
chip = m0 * c1 + m1 * c2 + m2 * c3
wall = mix(bind, chip, k.stone) * (0.75 + 0.5 * d.tone)
dirt = grime * soft.smoothstep(0.42, 0.72)
wall = mix(wall, "#7a7263", 0.6 * dirt)
wall = mix(wall, "#c9a45c", w.strip)
material(relief=0.0015, tile_size=2.4, base=surface(albedo=wall, roughness=0.42 - 0.28 * polish + 0.35 * dirt + 0.05 * k.stone, height=0.7 + 0.1 * k.stone + 0.2 * w.strip + 0.1 * d.height, metallic=w.strip.threshold(0.5)))
