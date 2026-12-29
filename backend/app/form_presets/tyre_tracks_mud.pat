# Tyre tracks in wet mud, 1.4 m across: chevron blocks pressed deep, squeezed ridges, brown water standing in the prints
water = 0.45       # water level in the prints
@pixel(units=14, out="press side")
def tracks(x, y):
    best, sd = 0, 0
    for k in range(2):
        cx = 3.6 + 7 * k
        px = x + 0.25 * noise(x, y, 5, 5, 3) - cx
        px -= 14 * round(px / 14)
        a = abs(px) / 1.9
        if a < 1.25:
            v = y * 1.0 + abs(px) * 0.75 + 0.5 * k
            f = v - floor(v)
            lug = smoothstep(min(f, 1 - f) + 0.06 * fbm(x, y, 0.4, 0.4, 5), 0.1, 0.2)
            rib = smoothstep(abs(px), 0.1, 0.2)
            best = max(best, smoothstep(a, 1.0, 0.94) * (0.45 + 0.55 * lug * rib))
            sd = max(sd, smoothstep(abs(a - 1.08), 0.14, 0.0))
    return best, sd
t    = tracks()
lump = fbm(freq=8, octaves=7, gain=0.62, seed=1)
d    = fine_detail(size=0.02, specks=0.35, pits=0.4, seed=2)
h    = 0.6 + 0.22 * lump - 0.45 * t.press + 0.2 * t.side * (0.5 + lump) + 0.05 * d.height
lev  = 0.12 + 0.35 * water
wet  = (lev - h).smoothstep(-0.02, 0.02)
mud  = palette(colors=[(0, "#4f3d2b"), (0.5, "#665039"), (0.8, "#7a6248"), (1, "#3d2e20")], size=0.12, seed=3) * (0.55 + 0.9 * d.tone)
material(relief=0.045, tile_size=1.4, base=surface(albedo=mix(mud, "#4a3a28", wet), roughness=mix(0.42 + 0.35 * h, 0.04, wet), height=max(h, lev)))
