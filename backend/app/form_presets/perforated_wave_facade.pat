# Perforated metal facade, 2.4 m across: champagne sheets pierced with round holes that swell and shrink so that slow waves run over the front, dark room behind
size = 0.6         # how large the holes are
dust = 0.2         # dust
@pixel(units=48, out="hole seam rim")
def lay(x, y):
    x, y = (x + 9) % 48, (y + 0) % 48
    v = y / 0.8571429
    j = floor(v)
    off = 0.5 * (j % 2)
    i = floor(x - off)
    cx, cy = i + off + 0.5, (j + 0.5) * 0.8571429
    p = 6.2831853 / 48
    m = 0.5 + 0.5 * sin(p * cx + 1.7 * sin(p * cy) + 1.2 * sin(2 * p * cy + p * cx))
    r = 0.09 + (0.15 + 0.32 * size) * m * m
    d = hypot(x - cx, y - cy)
    sx = min(x % 24, 24 - x % 24)
    return smoothstep(r - d, -0.02, 0.03), smoothstep(sx, 0.16, 0.10), smoothstep(abs(d - r), 0.05, 0.0)
w    = lay()
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1661)
br   = aniso_noise(scale=(400, 5), octaves=3, seed=1662)
gap  = max(w.hole, w.seam)
dirt = dust * soft.smoothstep(0.45, 0.75)
wall = mix("#d1bf9f", "#e0d2b7", br)
wall = mix(mix(wall, "#9d9482", dirt), "#24221f", gap)
material(relief=0.012, tile_size=2.4, base=surface(albedo=wall, roughness=mix(0.32 + 0.15 * br + 0.4 * dirt, 0.85, gap), height=1 - gap + 0.12 * soft, metallic=(1 - max(gap, dirt)).threshold(0.55)))
