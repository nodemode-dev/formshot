# Twist-fold paper, 30 cm across: tessellated paper with turned squares standing up between flat pleats, thin layered washi in ink blue with light through single folds
soft_ = 0.4        # softness of the creases
@pixel(units=6, out="z lay e")
def twist(x, y):
    i, j = floor(x), floor(y)
    s = 1 - 2 * ((i + j) % 2)
    px, py = x - i - 0.5, y - j - 0.5
    an = 0.46 * s
    u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
    w = 0.2
    q = max(abs(u), abs(v))
    if q < w:
        d = min(w - abs(u), w - abs(v))
        return 0.78 + 0.1 * d / w, 3, d
    lay, z, e = 1, 0.2, 9
    a, b = u, v
    if abs(v) > abs(u):
        a, b = v, -u
    if a < 0:
        a, b = -a, -b
    t = b * s
    c = 0.36 * (a - w)
    e = min(e, a - w)
    if px * px > 0:
        d1 = abs(t - w - 0.0) 
        d2 = abs(t + w)
        k = t / w
        if abs(k) < 1:
            lay = 2
            z = 0.34 + 0.3 * (0.5 + 0.5 * k)
            e = min(e, min(w - abs(t), 9))
        else:
            z = 0.2 + 0.08 * min(abs(k) - 1, 1)
            e = min(e, abs(t) - w)
    m = max(abs(px), abs(py))
    return z, lay, e
s    = twist()
fine = fbm(freq=60, octaves=5, gain=0.78, seed=2211)
fib  = scratches(count=1600, length=(0.03, 0.1), width=0.0008, angle_spread=360, curve=1, seed=2212)
soft = fbm(freq=5, octaves=5, seed=2213)
z    = mix(s.z, s.z.blur(0.004), soft_)
cr   = (0.022 - s.e).smoothstep(0, 0.018)
col  = ramp(s.lay / 3, [(0, "#7f9cc4"), (0.5, "#5273a4"), (0.9, "#3a568a")], interpolation="constant") * (0.88 + 0.14 * fine + 0.1 * soft)
material(relief=.035, tile_size=0.3, base=surface(albedo=mix(col, "#c4d2e4", cr * 0.5 + 0.25 * fib), roughness=0.8 + 0.1 * fine, height=z + 0.015 * fine))
