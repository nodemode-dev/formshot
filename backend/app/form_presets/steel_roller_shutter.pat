# Roller shutter, 1.6 m across: shop front closed for the night, curved interlocking slats, scuffed grey paint, rust along the hooks, dents and grime
rust = 0.35        # rust in the joints
dents = 0.5        # dents
@pixel(units=16, out="h1 id f")
def lay(x, y):
    x, y = (x + 0) % 16, (y + 0.5) % 16
    j = floor(y)
    f = y - j
    c = sqrt(max(1 - ((f - 0.56) / 0.44) ** 2, 0))
    hook = 0.18 * sqrt(max(1 - ((f - 0.06) / 0.08) ** 2, 0))
    return max(0.15 + 0.75 * c * (f > 0.12), hook), 1 + j, f
w    = lay()
own  = tile_random(w.id, seed=1741).value
soft = fbm(freq=4, octaves=9, gain=0.68, seed=1742)
dent = fbm(freq=4, octaves=3, gain=0.45, seed=1743)
run  = warp(aniso_noise(scale=(60, 3), octaves=5, gain=0.68, seed=1744), amount=0.010, freq=7, seed=1745)
fine = fbm(freq=70, octaves=6, gain=0.85, seed=1746)
low  = w.f.smoothstep(0.20, 0.05)
r    = (0.5 * low + 0.5 * soft + 0.35 * run + 0.2 * fine - 1.02 + 0.6 * rust).smoothstep(0, 0.12)
scr  = scratches(count=260, length=(0.02, 0.12), width=0.0014, angle_spread=50, seed=1747)
wall = mix("#7d8586", "#9aa1a0", 0.3 * own + 0.7 * soft) * (0.85 + 0.3 * fine)
wall = mix(wall, "#c1c5c3", 0.5 * scr)
wall = mix(wall, "#4a4742", (0.55 * low + 0.6 * run.smoothstep(0.55, 0.85)).clamp(0, 0.8))
wall = mix(wall, ramp(fine, ["#5a3220", "#8c4f2c", "#b0723f"]), r)
material(relief=0.024, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.42 + 0.2 * soft, 0.9, r), height=w.h1 + 0.45 * dents * dent + 0.03 * fine * r))
