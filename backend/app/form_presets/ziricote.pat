# Ziricote, 40 cm across: black spider-web lines drawn over grey-brown wood like a landscape in ink
web   = 0.7  # strength of the web
fib  = aniso_noise(scale=(210, 5), octaves=4, gain=0.7, seed=528)

@pixel(units=1, out="ink band")
def web_(x, y):
    f = 3.4 * fbm(x, y, 0.5, 1.6, 401, 3, 0.4) + 14 * x + 0.1 * fbm(x, y, 0.03, 0.1, 402, 3)
    g = 5 * fbm(x, y, 0.3, 0.5, 403, 3, 0.4)
    ink = 0
    for k in range(3):
        p = f * (1 + k) + 0.37 * k
        n = floor(p)
        s = abs(p - n - 0.5) / (1 + k)
        ink = max(ink, (0.35 + 0.65 * rnd(n, k, 404)) * smoothstep(s, 0.07 - 0.015 * k, 0.015) * smoothstep(noise(x, y, 0.1, 0.3, 405 + k), -0.45 + 0.25 * k, 0.1))
    q = g - floor(g)
    ink = max(ink, smoothstep(abs(q - 0.5), 0.05, 0.01) * smoothstep(noise(x, y, 0.14, 0.14, 409), -0.1, 0.25))
    return ink, 0.5 + 0.5 * sin(f * 2.2)
f    = web_()
wood = ramp((0.55 * fib + 0.4 * f.band).clamp(), [(0.1, "#4a3b30"), (0.4, "#6e5a47"), (0.7, "#8f785b"), (1, "#ae956e")])
material(relief=0.0004, tile_size=0.4, base=surface(albedo=mix(wood, "#211b18", (f.ink * (0.35 + 0.8 * web)).clamp()), roughness=0.22 + 0.1 * fib, height=0.5 + 0.09 * fib - 0.03 * f.ink))
