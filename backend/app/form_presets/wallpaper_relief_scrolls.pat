# Embossed relief wallpaper, scrolls, 50 cm across: white painted pressed paper with raised scrolls, leaves and rosettes, old coats of paint soften the edges
raised = 0.7   # depth of the relief
dust = 0.35   # grey in the hollows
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
scroll = [
    (0.264, 0.186, 0.255, 0.172, 0.012), (0.255, 0.172, 0.234, 0.167, 0.013), (0.234, 0.167, 0.21, 0.179, 0.014), (0.21, 0.179, 0.197, 0.207, 0.014),
    (0.197, 0.207, 0.205, 0.243, 0.015), (0.205, 0.243, 0.237, 0.269, 0.015), (0.237, 0.269, 0.283, 0.272, 0.016), (0.283, 0.272, 0.326, 0.243, 0.017),
    (0.326, 0.243, 0.346, 0.19, 0.017), (0.346, 0.19, 0.328, 0.13, 0.018), (0.328, 0.13, 0.274, 0.09, 0.018), (0.274, 0.09, 0.202, 0.088, 0.019),
    (0.202, 0.088, 0.139, 0.133, 0.02), (0.13, 0.13, 0.097, 0.252, 0.02), (0.097, 0.252, 0.103, 0.35, 0.019), (0.103, 0.35, 0.136, 0.431, 0.019),
    (0.136, 0.431, 0.187, 0.5, 0.019), (0.187, 0.5, 0.245, 0.561, 0.018), (0.245, 0.561, 0.3, 0.62, 0.018), (0.311, 0.628, 0.347, 0.704, 0.018),
    (0.347, 0.704, 0.328, 0.779, 0.017), (0.328, 0.779, 0.271, 0.821, 0.016), (0.271, 0.821, 0.207, 0.817, 0.016), (0.207, 0.817, 0.165, 0.777, 0.015),
    (0.165, 0.777, 0.16, 0.727, 0.014), (0.16, 0.727, 0.185, 0.69, 0.014), (0.185, 0.69, 0.222, 0.681, 0.013), (0.222, 0.681, 0.25, 0.695, 0.013),
    (0.25, 0.695, 0.258, 0.719, 0.012), (0.258, 0.719, 0.249, 0.736, 0.011)]
blades = [
    (0.09, 0.3, 2.6, 0.17, 0.035), (0.1, 0.4, 1.798, 0.16, 0.03), (0.24, 0.53, -0.4, 0.22, 0.04), (0.3, 0.64, -0.1, 0.19, 0.035), (0.12, 0.22, -2.2, 0.14, 0.03),
    (0.33, 0.8, 0.5, 0.15, 0.03), (0.2, 0.84, 2, 0.13, 0.03)]
@pixel(units=1, out="h")
def drawn(x, y):
    h = 0
    px = abs(near(x, 1))
    for X, Y, X1, Y1, W in scroll:
        d, t = line(px, near(y - Y, 1), X, 0, X1, Y1 - Y)
        h = max(h, sqrt(max(1 - (d / W) ** 2, 0)) * (0.4 + 25 * W))
    for X, Y, A, L, W in blades:
        d, v = leaf(px - X, near(y - Y, 1), A, L, W)
        e = d / W
        h = max(h, smoothstep(e, 0, 0.6) * (0.75 - 0.3 * smoothstep(abs(v), 0.007, 0) + 0.15 * sin(abs(v) * 330)))
    r = hypot(near(x - 0.5, 1), near(y - 0.95, 1))
    q = bloom(near(x - 0.5, 1), near(y - 0.95, 1), 0.13, 8, 0.25, 0)
    h = max(h, smoothstep(q, 0, 0.03) * (0.6 + 0.4 * cos(4 * atan2(near(y - 0.95, 1), near(x - 0.5, 1))) ** 2))
    h = max(h, 1.1 * sqrt(max(1 - (r / 0.035) ** 2, 0)))
    return h
p    = drawn()
gr   = fbm(freq=100, octaves=5, gain=0.9, seed=477)
brs  = aniso_noise(scale=(14, 220), octaves=3, gain=0.7, seed=478)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=479)
form = repeat(p.h, count=2).blur(0.0022)
low  = (1 - cavity(form, radius=0.02)).clamp()
col  = mix("#d9d6cb", "#ebe8de", 0.6 * soft + 0.4 * gr)
material(relief=0.006, tile_size=0.5, base=surface(albedo=mix(col, "#8d877b", dust * (0.75 * low + 0.35 * (1 - form.smoothstep(0, 0.3)) * soft).clamp()), roughness=0.5 + 0.16 * gr + 0.1 * soft, height=raised * form + 0.03 * brs + 0.02 * gr + 0.05 * soft))
