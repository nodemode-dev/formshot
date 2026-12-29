# Red bandana, 55 cm across: one kerchief: white line medallion, dotted field, paisley corners and a border of dots and scrolls
washed = 0.35   # faded by washing
creased = 0.6   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def drop(px, py, s):                         # paisley drop, tip up and bent over to the right: above 0 inside, and the way up
    t = clamp((0.62 * s - py) / (1.3 * s), 0, 1)
    d = 0.86 * s * sqrt(t) * (1 - t) ** 0.8 - abs(px - 0.52 * s * t * t * t * 1.3)
    if py < -0.68 * s:
        return -hypot(px - 0.676 * s, py + 0.68 * s) * 0.85, t
    return min(d, 0.62 * s - py) * 0.85, t
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#a3202a"
    px, py = x - 1, y - 1
    ax, ay = max(abs(px), abs(py)), min(abs(px), abs(py))
    r, a = hypot(px, py), atan2(py, px)
    w = "#efe8dc"
    if ax < 0.7:
        c = mix(c, w, ink(0.011 - hypot(near(px, 0.1), near(py - 0.05 * (round(px * 10) % 2), 0.1)) - 9 * step(r, 0.42) - 9 * step(hypot(ax - 0.52, ay - 0.52), 0.22)))
    c = mix(c, w, ink(0.009 - abs(bloom(px, py, 0.4, 12, 0.14, 0))))
    q = bloom(px, py, 0.34, 12, 0.2, 0.2618)
    c = mix(c, "#26262a", ink(q))
    c = mix(c, w, ink(0.008 - abs(q - 0.01)))
    q = bloom(px, py, 0.26, 8, 0.3, 0)
    c = mix(c, w, ink(q))
    c = mix(c, "#a3202a", ink(q - 0.014))
    c = mix(c, w, ink(min(0.14 - r, 0.012 - abs(near(a, 0.3927)) * r)))
    c = mix(c, "#26262a", ink(0.06 - r))
    c = mix(c, w, ink(0.035 - r))
    u, v = (ax - 0.5 + ay - 0.5) * 0.7071, (ax - ay) * 0.7071
    d, t = drop(v, 0.03 - u, 0.17)
    c = mix(c, w, ink(d + 0.02 + 0.007 * cos(60 * u) * cos(60 * v)))
    c = mix(c, "#26262a", ink(d))
    c = mix(c, w, ink(0.006 - abs(d - 0.016)))
    c = mix(c, w, ink(bloom(v, u + 0.01, 0.045, 6, 0.3, 0)))
    c = mix(c, w, ink(0.008 - abs(ax - 0.71)))
    c = mix(c, "#26262a", ink(0.075 - abs(ax - 0.81)))
    c = mix(c, w, ink(min(0.03 - hypot(ax - 0.81, near(ay, 0.1)), 1)))
    c = mix(c, "#a3202a", ink(0.013 - hypot(ax - 0.81, near(ay, 0.1))))
    c = mix(c, w, ink(0.009 - hypot(abs(ax - 0.81) - 0.045, near(ay - 0.05, 0.1))))
    c = mix(c, w, ink(0.008 - abs(ax - 0.91)))
    c = mix(c, w, ink(min(0.02 * abs(sin(31.416 * ay)) + 0.004, 1) - abs(ax - 0.945)))
    c = mix(c, "#7d161f", ink(ax - 0.985))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=512)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=513)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=514)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=515).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=516).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0089, tile_size=0.55, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
