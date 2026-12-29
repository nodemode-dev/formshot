# Nanotech cells, 30 cm across: swarm of tiny hexagonal pins raised in waves, gunmetal tops with drilled centres, blue light deep where they part
wave_ = 0.6        # height of the waves
h    = hex(count=(22, 26), gap=0.003, bevel=0.006, seed=1321)
z    = warp(fbm(freq=2, octaves=2, gain=0.4, seed=1322), amount=0.1, freq=3, octaves=1, seed=1323)
@pixel(units=1, out="lev hole")
def pins(x, y):
    u, v = h.uv.x - 0.5, h.uv.y - 0.5
    cx, cy = x - u / 22, y - v / 26 * 1.333
    r = hypot(u, v * 1.1547)
    t = 0.5 + 0.5 * sin(z(cx, cy) * 26)
    return floor(t * 6) / 6, smoothstep(r, 0.2, 0.16)
p    = pins()
r    = tile_random(h.id, seed=1324).value
fine = fbm(freq=70, octaves=4, gain=0.8, seed=1325)
lev  = 0.1 + wave_ * p.lev + 0.12 * r
hh   = h.height * lev
low  = (0.35 - p.lev).smoothstep(0, 0.35)
glo  = max(1 - h.height.smoothstep(0.0, 0.3), p.hole * (0.3 - r).smoothstep(0, 0.01)) * (0.25 + 0.75 * low)
m    = (1 - glo).threshold(0.6)
met  = mix("#7f868e", "#b9c0c6", 0.5 * r + 0.4 * p.lev + 0.2 * fine)
material(relief=0.06, tile_size=0.3, base=surface(albedo=mix("#2a4a7c", met, m), roughness=mix(0.4, 0.24 + 0.16 * fine + 0.12 * r, m), height=hh - 0.05 * p.hole, metallic=m, emissive="#2f8fff" * glo * 2.6))
