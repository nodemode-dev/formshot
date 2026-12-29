# Folded metal facade, 3.2 m across: zigzag folds of coated sheet in staggered rows, every facet a parallelogram that catches the sky differently, deep teal
fold = 0.6         # how deep the folds are
dust = 0.25        # rain dust
@pixel(units=8, out="h1 id e")
def lay(x, y):
    x, y = (x + 0.4) % 8, (y + 0.9) % 8
    v = y / 2
    j = floor(v)
    f = v - j
    s = 1 - 2 * (j % 2)
    u = x + s * 0.55 * (f - 0.5) + 40
    i = floor(u)
    a = u - i
    up = i % 2
    h = a if up == 0 else 1 - a
    return h, 1 + i % 8 + 8 * j, min(min(a, 1 - a), min(f, 1 - f) * 2)
w    = lay()
own  = tile_random(w.id, seed=1671).value
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1672)
peel = fbm(freq=110, octaves=3, seed=1673)
run  = warp(aniso_noise(scale=(50, 3), octaves=5, gain=0.65, seed=1674), amount=0.012, freq=6, seed=1675)
wall = mix("#1f5359", "#3b7a7e", 0.35 * own + 0.65 * w.h1) * (0.85 + 0.3 * soft)
wall = mix(wall, "#a9aaa0", dust * run.smoothstep(0.45, 0.8) * 0.7)
wall = mix(wall, "#7fb0b0", 0.4 * w.e.smoothstep(0.025, 0.0))
material(relief=0.11, tile_size=3.2, base=surface(albedo=wall, roughness=0.32 + 0.3 * dust * run + 0.05 * peel, height=(0.3 + 0.7 * fold) * w.h1 + 0.002 * peel))
