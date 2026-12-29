# Sewing pattern tissue, 60 cm across: thin tan tissue with cutting lines, dashed seams, notches, darts and grain arrows for a dress, creased from the envelope
folds = 0.8   # how far the folds stand up
aged = 0.12   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
cut_ = [
    (0.08, 0.1, 0.2, 0.06), (0.2, 0.06, 0.24, 0.12), (0.24, 0.12, 0.255, 0.173), (0.255, 0.173, 0.282, 0.21), (0.282, 0.21, 0.322, 0.232), (0.322, 0.232, 0.37, 0.24),
    (0.37, 0.24, 0.36, 0.5), (0.36, 0.5, 0.09, 0.52), (0.09, 0.52, 0.08, 0.1), (0.52, 0.3, 0.561, 0.219), (0.561, 0.219, 0.613, 0.165), (0.613, 0.165, 0.672, 0.138),
    (0.672, 0.138, 0.734, 0.138), (0.734, 0.138, 0.795, 0.165), (0.795, 0.165, 0.852, 0.219), (0.852, 0.219, 0.9, 0.3), (0.9, 0.3, 0.84, 0.56), (0.84, 0.56, 0.58, 0.56),
    (0.58, 0.56, 0.52, 0.3), (0.12, 0.62, 0.34, 0.62), (0.34, 0.62, 0.373, 0.717), (0.373, 0.717, 0.408, 0.809), (0.408, 0.809, 0.438, 0.891), (0.438, 0.891, 0.46, 0.96),
    (0.46, 0.96, 0.355, 0.983), (0.355, 0.983, 0.253, 0.99), (0.253, 0.99, 0.153, 0.982), (0.153, 0.982, 0.06, 0.96), (0.06, 0.96, 0.12, 0.62)]
arrows = [
    (0.29, 0.38, 1.57, 0.1), (0.71, 0.32, 1.57, 0.12), (0.17, 0.8, 1.5, 0.1)]
notches = [
    (0.365, 0.37, 3.142), (0.085, 0.4, 0), (0.6, 0.16, 1), (0.83, 0.15, 2.2), (0.395, 0.78, 2.8)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#cfb286"
    for X, Y, X1, Y1 in cut_:
        px, py = near(x - X, 1), near(y - Y, 1)
        l = hypot(X1 - X, Y1 - Y)
        d, t = line(px, py, 0, 0, X1 - X, Y1 - Y)
        s = (px * (Y1 - Y) - py * (X1 - X)) / l
        c = mix(c, "#3f3a38", ink(0.0018 - d))
        c = mix(c, "#4f4843", 0.8 * ink(min(0.0011 - abs(abs(s) - 0.016), min(t, 1 - t) * l - 0.001)) * step(0.4, fract(t * l * 70)) * step(s * -1, 0))
    for X, Y, A, L in arrows:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        c = mix(c, "#3f3a38", ink(min(0.0012 - abs(v), L - abs(u))))
        c = mix(c, "#3f3a38", ink(min((abs(u) - L + 0.022) * -0.35 + 0.0077 - abs(v), min(abs(u) - L + 0.022, L - abs(u)))))
    for X, Y, A in notches:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        c = mix(c, "#3f3a38", ink(min(0.013 - abs(v) - u, u)))
    for X, Y, W, L in ((0.23, 0.51, 0.018, 0.13), (0.23, 0.62, 0.014, -0.1)):
        px, py = near(x - X, 1), (near(y - Y, 1)) * -1
        c = mix(c, "#4f4843", 0.9 * ink(min(0.0012 - abs(abs(px) - W * (1 - py / L)), min(py / L, 1 - py / L))) * step(0.35, fract(py * 60)))
    for X, Y in ((0.13, 0.3), (0.7, 0.45), (0.27, 0.82)):
        r = hypot(near(x - X, 1), near(y - Y, 1))
        c = mix(c, "#3f3a38", ink(0.0014 - abs(r - 0.013)))
        c = mix(c, "#3f3a38", ink(min(0.0012 - abs(near(x - X, 1)), 0.02 - abs(near(y - Y, 1)))))
    return c
p    = drawn()
lay  = folded(count=(4, 3), fold=0.5, rumple=0.5, crumple=0.55, stiff=0.85, uneven=0.3, seed=293)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=294)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=295)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=296), amount=0.05, freq=4, seed=297)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0085, tile_size=0.6, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.66 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.03 * fib + 0.025 * pulp))
