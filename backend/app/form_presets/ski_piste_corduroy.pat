# Groomed piste, 5 m across: fresh corduroy pressed by the snow groomer, overlapping lanes with loose seams, first scrapes of the morning
used = 0.4         # scrapes and loose snow
@pixel(units=1, out="rib seam lane")
def groom(x, y):
    X = x + 0.012 * noise(x * 0 + 0.5, y, 0.5, 0.5, 221)
    k = floor(X * 3)
    f = X * 3 - k
    m = k % 3
    rb = 0.5 + 0.5 * cos(6.28318 * X * 84)
    e = min(f, 1 - f)
    return rb, smoothstep(e, 0.05, 0.012), (rnd(m, 1, 222) - 0.5) * 2 * f + rnd(m, 2, 222)
g    = groom()
brk  = fbm(freq=9, octaves=7, gain=0.68, seed=223)
gone = (brk - 0.72 + 0.35 * used).smoothstep(0, 0.1)
bar  = (aniso_noise(scale=(3, 26), octaves=2, gain=0.5, seed=224) - 0.6).smoothstep(0, 0.2)
cl   = rocks(density=max(g.seam * 0.8, gone * 0.4), size=0.012, smallest=0.003, large=0.25, amount=0.8, chunky=0.8, rounding=0.6, seed=225)
sc   = scratches(count=int(20 * used), bundle_size=10, bundle_width=0.03, length=(0.1, 0.35), width=0.003, angle=70, angle_spread=50, curve=0.3, profile="round", seed=226)
fine = fbm(freq=128, octaves=5, gain=1.0, seed=227)
soft = fbm(freq=3, octaves=5, gain=0.5, seed=228)
on   = 1 - cl.ground
rib  = g.rib.smoothstep(0.15, 0.7) * (1 - gone) * (1 - 0.35 * bar)
h    = 0.4 + 0.24 * rib + 0.12 * g.lane + 0.3 * soft - 0.2 * sc + 0.22 * cl.height * on + 0.04 * fine
col  = mix(mix("#c4d3df", "#f0f0ee", (0.65 * rib + 0.4 * fine).clamp()), "#dde6eb", max(gone * 0.6, sc * 0.8))
material(relief=0.018, tile_size=5, base=surface(albedo=col, roughness=0.66 + 0.15 * fine - 0.3 * sc, height=h))
