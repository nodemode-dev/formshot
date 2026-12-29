# Embossed panel wallpaper, coffers, 80 cm across: pressed paper in deep square coffers with rosettes and bead mouldings, brown varnish like old leather
raised = 0.7   # depth of the relief
rubbed = 0.5   # gilt and wear on the high places
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=4, out="h")
def drawn(x, y):
    px, py = near(x - 0.5, 1), near(y - 0.5, 1)
    m = max(abs(px), abs(py))
    h = 0.9 * smoothstep(m, 0.4, 0.46)
    h = max(h, 0.55 * smoothstep(m, 0.31, 0.33) * smoothstep(m, 0.4, 0.38))
    t = mix(px, py, step(abs(py), abs(px)))
    bead = sqrt(max(1 - (hypot(near(t, 0.09), m - 0.36) / 0.034) ** 2, 0))
    h = max(h, 0.4 * smoothstep(m, 0.3, 0.32) * smoothstep(m, 0.41, 0.39) + 0.4 * bead)
    r, a = hypot(px, py), atan2(py, px)
    q = bloom(px, py, 0.27, 8, 0.3, 0)
    h = max(h, smoothstep(q, 0, 0.03) * (0.35 + 0.35 * abs(cos(4 * a)) + 1.1 * r))
    q = bloom(px, py, 0.15, 4, 0.3, 0.785)
    h = max(h, smoothstep(q, 0, 0.02) * (0.6 + 1.6 * r))
    h = max(h, 0.95 * sqrt(max(1 - (r / 0.045) ** 2, 0)))
    d = smoothstep(abs(near(x, 1)) + abs(near(y, 1)), 0.09, 0.07)
    h = max(h, 0.9 * step(0.45, m) + 0.35 * d)
    return h
p    = drawn()
gr   = fbm(freq=90, octaves=5, gain=0.9, seed=354)
soft = fbm(freq=6, octaves=7, gain=0.66, seed=355)
form = p.h.blur(0.0016)
high = (form - form.blur(0.012)).smoothstep(0.02, 0.22)
col  = mix("#4b2f1d", "#7d5230", (0.55 * soft + 0.45 * gr)) * (0.72 + 0.4 * form)
material(relief=0.011, tile_size=0.8, base=surface(albedo=mix(col, "#b98d4e", rubbed * high * (0.4 + 0.8 * gr).clamp()), roughness=0.36 + 0.2 * gr + 0.14 * soft - 0.08 * high, height=raised * form + 0.035 * gr + 0.05 * soft))
