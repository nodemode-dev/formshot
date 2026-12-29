# Tined concrete road, 3.2 m across: motorway slab raked across with fine grooves, sawn joints filled with rubber, grey tyre tracks
rubber = 0.45      # tyre marks
grooves = 0.6      # depth of the raking
@pixel(units=64, out="g id j1")
def lay(x, y):
    q = y + 0.10 * fbm(x, y, 9, 9, 3, 3)
    s = 1.0 + 0.0
    c = 0.5 + 0.5 * cos(6.2831853 * q)
    lo = floor(q)
    k = 0.45 + 0.55 * rnd((lo + 64) % 64, 1, 3)
    jt = min(abs(x - 32), min(x, 64 - x) * 0 + 99)
    jl = abs(y - 40 + 0.0)
    jj = min(jt, jl)
    return smoothstep(c, 0.45, 0.9) * k * smoothstep(jj, 1.2, 2.2), 1 + (x > 32) + 2 * (y > 40), jj
w    = lay()
own  = tile_random(w.id, seed=1981).value
d    = fine_detail(size=0.02, specks=0.55, pits=0.35, seed=1982)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1983)
trk  = aniso_noise(scale=(5, 1), octaves=4, gain=0.6, seed=1984).smoothstep(0.45, 0.75)
slot = w.j1.smoothstep(0.55, 0.35)
bev  = w.j1.smoothstep(1.2, 0.5)
wall = mix("#a29c90", "#bdb7aa", 0.5 * own + 0.5 * soft) * (0.55 + 0.9 * d.tone) * (1 - 0.22 * w.g)
wall = mix(wall, "#4d4b49", rubber * trk * (1 - 0.5 * w.g))
wall = mix(wall, "#2b2a29", 0.95 * slot)
material(relief=0.004, tile_size=3.2, base=surface(albedo=wall, roughness=mix(0.9, 0.55, slot), height=0.8 - 0.65 * (0.3 + 0.7 * grooves) * w.g - 0.25 * bev - 0.4 * slot + 0.15 * d.height + 0.06 * own))
