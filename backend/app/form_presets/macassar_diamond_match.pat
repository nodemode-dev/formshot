# Diamond-matched Macassar ebony, 80 cm across: four leaves of black and brown striped veneer meeting in nested diamonds
stripes= 0.65  # contrast of the stripes
polish= 0.7  # piano polish
@pixel(units=2, out="band hair line")
def quarter(x, y):
    a, b = abs(x - 2 * round(x / 2)), abs(y - 2 * round(y / 2))
    p = (a + b) / 2
    q = (a - b) / 2
    s = p + 0.012 * noise(a, b, 0.5, 0.5, 751)
    n = 0.5 + 0.5 * fbm(s, 0.3 * q, 0.09, 3, 752, 4, 0.7)
    h = 0.5 + 0.5 * fbm(s, 0.3 * q, 0.012, 0.6, 753, 4, 0.75)
    return n, h, max(smoothstep(min(a, 1 - a), 0.002, 0.0006), smoothstep(min(b, 1 - b), 0.002, 0.0006))
f    = quarter()
t    = (0.5 + (f.band - 0.5) * (0.6 + 2.6 * stripes) + 0.35 * (f.hair - 0.5)).clamp()
wood = ramp(t, [(0.1, "#251c18"), (0.35, "#3f2c21"), (0.55, "#7a553a"), (0.8, "#ab7e55"), (1, "#c49c70")])
material(relief=0.0002, tile_size=0.8, base=surface(albedo=mix(wood, "#1f1613", f.line * 0.6), roughness=0.36 - 0.28 * polish + 0.06 * f.hair, height=0.5 + 0.05 * f.hair - 0.08 * f.line))
