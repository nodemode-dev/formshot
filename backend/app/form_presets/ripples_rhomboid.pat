# Rhomboid beach marks, 1.4 m across: diamond scales drawn in wet sand by the backwash of a wave, thin dark lee lines crossing
swash = 0.55       # depth of the marks
@pixel(units=1, out="h dark")
def diam(x, y):
    w = 0.05 * noise(x, y, 0.35, 0.35, 51) + 0.012 * noise(x, y, 0.1, 0.1, 52)
    a, b = 7 * x + 11 * y + 9 * w, -7 * x + 11 * y + 7 * w
    f, g = a - floor(a), b - floor(b)
    k = rnd(floor(a) % 77, floor(b) % 77, 53)
    s = min(f, g)
    t = max(f, g)
    return s * 0.7 + 0.3 * t, smoothstep(s, 0.14, 0.0)
s    = diam()
soft = fbm(freq=4, octaves=5, gain=0.5, seed=54)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=55)
tail = aniso_noise(scale=(110, 7), octaves=3, gain=0.6, seed=56)
patch = soft.smoothstep(0.32, 0.55)
hole = scatter(count=60, size=0.004, scale=(0.4, 1), softness=0.4, seed=57)
col  = mix("#a8967a", "#8b7a61", soft.smoothstep(0.6, 0.35)) * (0.7 + 0.5 * sand + 0.12 * tail)
col  = mix(col, "#4d4437", s.dark * patch * 0.7)
material(relief=0.014, tile_size=1.4, base=surface(albedo=col, roughness=0.22 + 0.2 * sand + 0.15 * patch * s.h, height=0.4 * soft + swash * 0.55 * patch * s.h - 0.2 * hole.height + 0.03 * sand))
