# Wholecloth quilt, feather vines, 1 m across: one piece of glazed indigo cloth drawn over with stitched feather vines, clamshells and hanging diamonds
loft = 0.7   # thickness of the wadding
washed = 0.12   # softened and faded by washing
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color puff dash")
def drawn(x, y):
    c = "#33497a"
    X = near(x - 0.5, 1) * 1
    px = near(x - 0.5 - 0.16 * sin(3.14159 * y), 1)
    sl = 0.5 * cos(3.14159 * y)
    t = px / sqrt(1 + sl * sl)
    s = y + 0.35 * abs(t)
    n = near(s, 0.0909)
    b = 0.05 * sqrt(clamp(1 - ((abs(t) - 0.075) / 0.1) ** 2, 0, 1)) 
    d = 9
    feather = 0.175 - abs(t)
    g = 0
    if feather > 0:
        d = min(abs(b - abs(n)), abs(abs(t) - 0.012))
        g = 1
        m = smoothstep(d, 0, 0.026) * (0.55 + 0.45 * step(abs(n), b))
    else:
        if floor(x) % 2 == 0:
            d = min(abs(near(px * 2 + y, 0.125)), abs(near(px * 2 - y, 0.125))) * 0.45
        else:
            d = 9
            for K in range(3):
                j = floor(y * 16) + K
                i = round(x * 8 - 0.5 * (j % 2))
                u, v = x - (i + 0.5 * (j % 2)) / 8, y - j / 16
                r = hypot(u, v)
                if r < 0.0655 and d > 1:
                    d = 0.0655 - r
        d = min(d, abs(feather) + 0.0)
        m = 0.45 * smoothstep(d, 0, 0.022)
    puff = m
    dash = ink(0.0032 - d) * step(0.4, fract((1.3 * x + 0.7 * y) * 26))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=303)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=304)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=305)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=306), amount=0.02, freq=9, seed=307)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=308)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.01, tile_size=1, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.62 + 0.08 * (fuzz - 0.5) - 0.3 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
