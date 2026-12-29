# Woven leather, 20 cm across: broad strips over and under on the slant, padded edges, saddle brown with darker rims
padded = 0.6       # softness of the strips
@pixel(units=8, out="height id a l")
def strips(x, y):
    p, q = x + y, x - y
    i, j = floor(p), floor(q)
    a, b = p - i - 0.5, q - j - 0.5
    if (i + j) % 2 < 0.5:
        a, b = b, a
        me = 1 + (i + j + 32) % 16 + 16 * ((i - j + 32) % 16)
    else:
        me = 300 + (i + j + 32) % 16 + 16 * ((i - j + 32) % 16)
    e = 0.47 - abs(a)
    h = 0.55 + 0.3 * cos(3.14159 * b) + 0.0
    return h * smoothstep(e, 0, 0.05 + 0.2 * padded), me, a, b
s    = strips()
r    = tile_random(s.id, seed=1).value
grain = worley(scale=120, bend=0.5, seed=2).border.smoothstep(0, 0.3)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=3)
rim  = abs(s.a).smoothstep(0.34, 0.47)
rub  = s.height.smoothstep(0.75, 0.88) * soft.smoothstep(0.45, 0.65)
col  = mix("#6a3a1e", "#a4683a", 0.4 * r + 0.3 * grain + 0.3 * soft)
material(relief=0.028, tile_size=0.2, base=surface(albedo=mix(mix(col, "#2f180b", rim * 0.7), "#c99461", rub * 0.4), roughness=0.44 + 0.12 * grain - 0.1 * rub, height=0.95 * s.height + 0.02 * grain))
