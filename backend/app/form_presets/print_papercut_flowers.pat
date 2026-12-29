# Cut-paper flower print, 50 cm across: layered folk flowers with saw-toothed petals and notched leaves in hot colours, mirrored on black
washed = 0.12   # faded by washing
creased = 0.35   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#26262a"
    for k in range(2):
        q, py = near(x - 0.5 - k, 2), near(y - 0.5 - k, 2)
        s = abs(q)
        for Y, A, L, W, N in ((0.55, -0.55, 0.52, 0.09, 0), (0.75, -0.25, 0.42, 0.075, 1), (-0.5, 0.2, 0.36, 0.07, 1), (-0.62, -0.7, 0.32, 0.06, 0)):
            d, v = leaf(s, py - Y, A, L, W)
            u = s * cos(A) + (py - Y) * sin(A)
            d = d - 0.02 * abs(near(u * 22, 1)) * 2
            K = "#4f9a4a"
            if N == 1:
                K = "#a5c24a"
            c = mix(c, K, ink(d))
            c = mix(c, "#26262a", ink(min(d, 0.006 - abs(v))))
            c = mix(c, "#ecd24a", ink(min(d - 0.02, 0.011 - abs(near(u + abs(v), 0.055)))))
        for Y, R in ((0.05, 1), (0.72, 0.52), (-0.66, 0.55)):
            a = atan2(py - Y, q)
            z = 0.012 * abs(near(a * 9.549, 1)) * 2 * R
            c = mix(c, "#c9302f", ink(bloom(q, py - Y, 0.4 * R, 10, 0.18, 0) - z))
            c = mix(c, "#ef8f35", ink(bloom(q, py - Y, 0.32 * R, 10, 0.2, 0.314) - z))
            c = mix(c, "#e8579a", ink(bloom(q, py - Y, 0.25 * R, 8, 0.24, 0) - z))
            c = mix(c, "#ece6d8", ink(bloom(q, py - Y, 0.175 * R, 8, 0.24, 0.39) - z))
            c = mix(c, "#3f6fc0", ink(bloom(q, py - Y, 0.12 * R, 6, 0.24, 0) - z))
            c = mix(c, "#ecd24a", ink(0.05 * R - hypot(q, py - Y)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=312)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=313)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=314)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=315).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=316).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
