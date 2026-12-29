# Blueprint paper, house plan, 60 cm across: white lines on Prussian blue: walls, door swings, stairs, windows and measures of a small imagined house
folds = 0.6   # how far the folds stand up
aged = 0.12   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
walls = [
    (2, 2, 22, 2), (22, 2, 22, 9), (22, 11.5, 22, 22), (22, 22, 9, 22), (6, 22, 2, 22), (2, 22, 2, 13), (2, 10, 2, 2), (12, 2, 12, 5), (12, 8, 12, 12), (2, 12, 7, 12),
    (9.5, 12, 17, 12), (19.5, 12, 22, 12), (9, 12, 9, 15), (9, 18, 9, 22), (17, 12, 17, 16), (17, 18.5, 17, 22)]
thin = [
    (2, 0.7, 22, 0.7), (2, 0.3, 2, 1.1), (12, 0.3, 12, 1.1), (22, 0.3, 22, 1.1), (23.3, 2, 23.3, 22), (22.9, 2, 23.7, 2), (22.9, 12, 23.7, 12), (22.9, 22, 23.7, 22),
    (12, 5, 9, 5), (7, 12, 7, 14.5), (17, 16, 14.5, 16), (6, 22, 6, 19), (13, 3, 16, 3), (13, 3, 13, 5), (13, 5, 16, 5), (16, 3, 16, 5), (3, 19, 5, 19), (3, 21, 5, 21),
    (3, 19, 3, 21), (5, 19, 5, 21), (18.5, 20, 21, 20), (18.5, 21.2, 21, 21.2), (18.5, 20, 18.5, 21.2), (21, 20, 21, 21.2), (3, 8.2, 3, 10.8), (3.8, 8.2, 3.8, 10.8),
    (4.6, 8.2, 4.6, 10.8), (5.4, 8.2, 5.4, 10.8), (6.2, 8.2, 6.2, 10.8), (7, 8.2, 7, 10.8)]
@pixel(units=24, out="color")
def drawn(x, y):
    x, y = (x + 0.5) % 24, (y + 0.45) % 24
    c = mix("#25457d", "#33599a", 0.5 + 0.9 * fbm(x, y, 7, 7, 941, 6, 0.62))
    c = mix(c, "#7f9fcc", 0.35 * ink(0.02 - min(abs(near(x, 1)), abs(near(y, 1)))))
    w = "#dbe5ee"
    l = 0
    for X, Y, X1, Y1 in walls:
        d, t = line(x, y, X, Y, X1, Y1)
        m = max(abs(x - clamp(x, min(X, X1), max(X, X1))), abs(y - clamp(y, min(Y, Y1), max(Y, Y1))))
        l = max(l, 0.23 - m)
    c = mix(c, w, 0.92 * ink(0.055 - abs(l - 0.055) - 9 * step(l, 0.0001)) )
    c = mix(c, w, 0.5 * ink(min(l - 0.06, 0.028 - abs(near(x + y, 0.28)) * 0.7)))
    for X, Y, X1, Y1 in thin:
        d, t = line(x, y, X, Y, X1, Y1)
        c = mix(c, w, 0.8 * ink(0.034 - d))
    for X, Y, R, A in ((12, 5, 3, 3.927 - 1.571), (7, 12, 2.5, 0.7854), (17, 16, 2.5, 2.3562), (6, 22, 3, -0.7854)):
        px, py = x - X, y - Y
        c = mix(c, w, 0.7 * ink(min(0.028 - abs(hypot(px, py) - R), (0.7854 - abs(near(atan2(py, px) - A, 6.28318))) * R)))
    for X, Y in ((14.5, 4), (4, 20)):
        c = mix(c, w, 0.7 * ink(0.03 - abs(oval(x - X, y - Y, 0, 0.9, 0.6))))
    c = mix(c, w, 0.8 * ink(min(0.028 - abs(near(y, 24) - 0.0), 1)) * 0)
    return c
p    = drawn()
lay  = folded(count=(3, 3), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=84)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=85)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=86)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=87), amount=0.05, freq=4, seed=88)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.007, tile_size=0.6, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.8 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.03 * fib + 0.025 * pulp))
