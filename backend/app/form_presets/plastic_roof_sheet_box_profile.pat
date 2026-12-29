# Box-profile plastic roof sheet, 60 cm across: see-through greenish panel with flat raised ribs and thin stiffeners, screws with washers on the ribs, algae in the valleys, haze
algae = 0.4        # green algae and dirt
depth = 0.5        # depth of the relief
@pixel(units=8, out="wave screw lap")
def corr(x, y):
    f = fract(x / 2) * 2 - 1
    a = abs(f)
    w = smoothstep(a, 0.52, 0.3) + 0.22 * smoothstep(abs(a - 0.78), 0.07, 0.02)
    yy = y - 2 - 4 * floor(y / 4)
    s = hypot(f, yy) + (0 if fract(x / 4) < 0.5 else 9)
    s = smoothstep(s, 0.2, 0.17) * (0.6 + 0.4 * smoothstep(s, 0.1, 0.08))
    return w, s, smoothstep(abs(x - 6.62), 0.03, 0.0)
p    = corr()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=841)
fib  = scratches(count=2600, length=(0.01, 0.06), width=0.0011, angle_spread=180, curve=0.5, seed=849)
run  = aniso_noise(scale=(70, 4), octaves=5, gain=0.7, seed=860)
dirt = ((1 - p.wave) * 0.6 + 0.5 * soft + 0.4 * run - 1.05 + 0.55 * algae).smoothstep(0, 0.35)
sheet = mix("#8fb0a4", "#dbe8df", 0.45 * p.wave + 0.3 * soft + 0.25 * fib)
sc   = p.screw.smoothstep(0.2, 0.5)
material(relief=0.045, tile_size=0.6, base=surface(albedo=mix(mix(mix(sheet, "#5a6b3c", dirt * 0.8), "#a9bdb4", p.lap * 0.5), mix("#4c5052", "#9da3a5", p.screw.smoothstep(0.7, 0.95)), sc),
    roughness=mix(0.14 + 0.2 * soft + 0.45 * dirt, 0.4, sc), height=(p.wave + 0.16 * p.screw + 0.012 * fib + 0.05 * p.lap) * (0.4 + 1.2 * depth)))
