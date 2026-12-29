# Giant storm, 1000 m across: one huge oval red storm winding inward, white turbulence curling behind it between striped belts
fury = 0.6         # redness of the storm
@pixel(units=1, out="v s wake")
def eye(x, y):
    dx, dy = x - 0.5, y - 0.5
    dx -= round(dx)
    dy -= round(dy)
    r = hypot(dx / 1.55, dy) / 0.23
    t = 7.5 * max(0, 1 - r / 1.35) ** 1.5
    ux, uy = dx / 1.55, dy
    X = 0.5 + (ux * cos(t) - uy * sin(t)) * 1.55
    Y = 0.5 + uy * cos(t) + ux * sin(t)
    push = 0.13 * exp(-((r - 1.1) / 0.6) ** 2) * sign(dy) * smoothstep(abs(dy), 0, 0.05)
    wk = smoothstep(abs(dy + 0.06), 0.13, 0.03) * smoothstep(r, 1.0, 1.4)
    Yb = Y - push * smoothstep(r, 0.9, 1.2)
    Yb += (0.012 + 0.045 * wk) * fbm(X, Y, 0.12, 0.07, 231, 5, 0.6)
    b = noise(0.5, Yb, 1, 0.13, 232) + 0.5 * noise(0.5, Yb, 1, 0.045, 233) + 0.3 * fbm(X, Yb, 0.25, 0.018, 234, 5, 0.6)
    s = fbm(X, Y, 0.18, 0.04, 235, 6, 0.6) + 0.5 * cos(r * 11)
    k = smoothstep(r, 1.04, 0.94)
    return mix(0.5 + 0.5 * b, 0.5 + 0.3 * s, k), k, wk
g    = eye()
fine = fbm(freq=60, octaves=5, gain=0.8, seed=236)
belt = ramp(g.v, [(0.1, "#8f5a42"), (0.3, "#c08a5e"), (0.45, "#e6d2b2"), (0.6, "#d0a680"), (0.8, "#f0e8d8"), (1, "#a8b0b5")])
red  = ramp(g.v, [(0.15, "#8c3a26"), (0.45, "#b9553a"), (0.7, "#d98d6a"), (0.95, "#efd2b8")])
col  = mix(belt, mix(belt, red, 0.35 + 0.65 * fury), g.s)
col  = mix(col, "#f0ece2", g.wake * (g.v - 0.5).smoothstep(0, 0.2) * 0.5) * (0.95 + 0.1 * fine)
material(relief=0.008, tile_size=1000, base=surface(albedo=col, roughness=0.72, height=0.6 * g.v + 0.35 * g.s + 0.05 * fine))
