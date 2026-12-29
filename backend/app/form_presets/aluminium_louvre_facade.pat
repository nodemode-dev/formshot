# Aluminium louvre facade, 2 m across: level sun-blades with an aerofoil section on upright brackets, pale anodised metal over a dark gap
dust = 0.3         # dust on the blades
tilt = 0.5         # how the blades are turned
@pixel(units=8, out="h1 id br g")
def lay(x, y):
    j = floor(y)
    f = y - j
    p = abs(x - 2 - 4 * round((x - 2) / 4))
    b = (f - 0.40) / 0.36
    pro = sqrt(max(1 - b * b, 0))
    on = abs(b) < 1
    s = floor((x + 4 * (j % 2) * 0) / 8)
    fin = p < 0.07
    h = on * (0.45 + 0.35 * pro + (0.30 * tilt) * b)
    gap = smoothstep(p, 0.012, 0.02) 
    if fin and h < 0.62:
        return 0.62, 50 + floor(x / 4), 1, 0
    return h * (1 if p > 0.018 else 0.93), 1 + j + 8 * (floor((x + 2) / 4) % 2), 0, 1 - on
w    = lay()
own  = tile_random(w.id, seed=1651).value
br   = aniso_noise(scale=(6, 420), octaves=3, seed=1652)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1653)
on   = 1 - w.g
dirt = (dust * soft.smoothstep(0.42, 0.75)).clamp()
wall = mix("#c3c6c8", "#d6d8d8", 0.5 * own + 0.5 * br)
wall = mix(wall, "#a59c8c", dirt)
wall = mix("#2b2d2f", wall, on)
material(relief=0.05, tile_size=2, base=surface(albedo=wall, roughness=mix(0.8, 0.3 + 0.15 * br + 0.4 * dirt, on), height=w.h1, metallic=(on * (1 - dirt)).threshold(0.6)))
