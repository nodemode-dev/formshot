# Felt scroll mosaic rug, 80 cm across: inlaid ram horn scrolls cut from two layers of felt, outlined with twisted cord, central asian nomad carpet in red and dark brown
corded = 0.6       # height of the cord along the outlines
@pixel(units=2, out="height id cord way")
def scrolls(x, y):
    x, y = (x + 0.27) % 2, (y + 0.27) % 2
    u, v = floor(x), floor(y)
    a, b = abs(x - u - 0.5), abs(y - v - 0.5)
    if b > a:
        a, b = b, a
    d1, t1 = line(a, b, 0.0, 0.0, 0.3, 0.0)
    f = 0.055 - d1
    cx, cy = 0.29, 0.125
    r, t = hypot(a - cx, b - cy), atan2(b - cy, a - cx)
    q = (t + 1.5708 + 6.2832) % 6.2832
    arm = 0.125 - 0.0135 * q
    f = max(f, 0.031 - 0.0012 * q - abs(r - arm) if q < 5.2 else 0 - 1)
    f = max(f, 0.042 - hypot(a - cx - arm * 0.02, b - cy) * 1.0)
    f = max(f, 0.06 - abs(a + b * 0.0 - 0.0) - abs(b))
    g = 0.03 - abs(0.5 - a) 
    h = 0.085 - (0.5 - a) - (0.5 - b) * 1.0
    f = max(f, max(g, h))
    w = smoothstep(abs(f), 0.013, 0.004)
    return smoothstep(f, -0.006, 0.006), 1 + u + 2 * v + 10 * (f > 0), sqrt(max(1 - (f / 0.012) ** 2, 0)), (a - b) * 1.0 + 0.6 * t * r
k    = scrolls()
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=441)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=442)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=443)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=444)
cord = k.cord.smoothstep(0.05, 0.3)
ply  = 0.5 + 0.5 * aniso_noise(scale=(130, 130), octaves=2, gain=0.6, seed=445)
quilt = 0.5 + 0.5 * aniso_noise(scale=(60, 60), octaves=1, gain=0.5, seed=446)
wool = mix("#3d2c28", "#a8342c", k.height) * (0.6 + 0.3 * mat_ + 0.35 * fuzz + 0.1 * quilt)
wool = mix(mix(wool, "#d3b9a4", h1 * 0.2), "#2f2020", h2 * 0.25)
material(relief=0.012, tile_size=0.8, base=surface(albedo=mix(wool, "#e3cf9f" * (0.6 + 0.45 * ply), cord), roughness=0.95 - 0.06 * cord, height=0.4 + 0.12 * k.height + corded * 0.5 * k.cord + 0.1 * mat_ * (1 - cord) + 0.05 * fuzz + 0.03 * h1))
