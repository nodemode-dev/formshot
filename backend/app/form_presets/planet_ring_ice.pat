# Planet ring close up, 1000 m across: hundreds of fine bright and dark ringlets of ice and dust with gaps, waves and glittering boulders
dense = 0.55       # how thick the ring is
@pixel(units=1, out="v wave")
def ringlet(x, y):
    a = 0.5 + 0.5 * noise(0.5, y, 1, 0.22, 631) + 0.45 * noise(0.5, y, 1, 0.07, 632) + 0.35 * noise(0.5, y, 1, 0.022, 633) + 0.28 * noise(0.5, y, 1, 0.007, 634)
    d = y - 0.62
    d -= round(d)
    w = 0
    if d > 0 and d < 0.2:
        w = cos(6.28318 * (d + 0.02) ** 0.5 * 42) * smoothstep(d, 0.2, 0) * smoothstep(d, 0, 0.01)
    g = smoothstep(abs(d + 0.012 + 0.0025 * sin(6.28318 * 5 * x)), 0.007, 0.0095)
    g2 = smoothstep(abs(y - 0.23), 0.018, 0.022)
    return (a + 0.22 * w) * g * g2, w
g    = ringlet()
clump = warp(aniso_noise(scale=(22, 120), octaves=4, gain=0.6, seed=635), amount=0.006, freq=8, octaves=2, seed=636)
gr   = worley(scale=230, seed=637)
q    = tile_random(gr.id, seed=638).value
bo   = scatter(density=g.v.clamp(), count=900, size=0.0045, scale=(0.2, 1), rough=0.7, seed=639)
v    = (g.v * (0.62 + 0.55 * clump) * (0.75 + 0.5 * q) * (0.6 + 0.75 * dense)).clamp()
on   = (v - 0.16).smoothstep(0, 0.5)
ice  = ramp(v, [(0, "#4a443e"), (0.3, "#85796a"), (0.6, "#c4b49c"), (0.9, "#ece6da")])
b1   = bo.height.smoothstep(0.1, 0.3)
material(relief=0.012, tile_size=1000, base=surface(albedo=mix(mix("#212226", ice, on), "#e6e4df", b1 * 0.8), roughness=0.8 - 0.3 * b1, height=0.55 * v + 0.12 * q * on + 0.4 * bo.height))
