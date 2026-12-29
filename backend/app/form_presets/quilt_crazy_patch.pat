# Crazy quilt, 80 cm across: odd scraps of velvet, silk and wool with gold feather stitching over every seam, a Victorian parlour throw
loft = 0.6   # thickness of the wadding
washed = 0.06   # softened and faded by washing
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
def bit(x, y, k, s):                         # small prints of patchwork cotton, s big: 0 plain, 1 dots, 2 stripes, 3 checks, 4 sprigs, 5 pins
    u, v = near(x, s), near(y, s)
    if k < 0.5:
        return 0
    if k < 1.5:
        return ink(0.24 * s - hypot(u, near(y - 0.5 * s * (round(x / s) % 2), s)))
    if k < 2.5:
        return 0.8 * ink(0.2 * s - abs(u))
    if k < 3.5:
        return 0.4 * ink(0.25 * s - abs(u)) + 0.4 * ink(0.25 * s - abs(v))
    if k < 4.5:
        return ink(bloom(u, near(y - 0.5 * s * (round(x / s) % 2), s), 0.34 * s, 5, 0.45, 0))
    return 0.7 * ink(0.07 * s - abs(near(x + y, s)) * 0.7)
@pixel(units=1, out="color puff dash")
def drawn(x, y):
    d, w = cells(x, y, 0.2, 861)
    z = fract(w * 57)
    c = "#5a1f33"
    if w > 0.14:
        c = "#23384f"
    if w > 0.28:
        c = "#7a5a2c"
    if w > 0.42:
        c = "#2f4a3a"
    if w > 0.56:
        c = "#4f2f5a"
    if w > 0.7:
        c = "#8f3f2f"
    if w > 0.84:
        c = "#c2ab86"
    k = floor(z * 6)
    A = 6.28 * fract(w * 91)
    u, v = x * cos(A) + y * sin(A), y * cos(A) - x * sin(A)
    c = mix(c, mix(c, "#e2cf9f", 0.55), bit(u, v, k, 0.016 + 0.012 * z) * step(0.02, d))
    l = (1.3 * x + 0.75 * y) 
    m = (0.75 * x - 1.3 * y)
    q = min(abs(d - 0.011 - 0.007 * abs(near(l * 40, 1)) * 2), abs(d - 0.011 - 0.007 * abs(near(m * 40, 1)) * 2) + 0.0)
    dash = ink(0.0014 - abs(d - 0.008 - 0.018 * abs(near((l + m) * 28, 1)))) 
    dash = max(dash, ink(0.0013 - abs(d - 0.002)))
    puff = smoothstep(d, 0, 0.02) ** 0.6
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=810)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=811)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=812)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=813), amount=0.02, freq=9, seed=814)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=815)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0089, tile_size=0.8, base=surface(albedo=mix(dye, "#d9ae4e", 0.95 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.7 + 0.08 * (fuzz - 0.5) - 0.3 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) + 0.12 * p.dash))
