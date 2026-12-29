# Snakebark maple, 30 cm across: green bark with chalk-white wavy lines running up the stem like the back of a snake, red breathing pores

lines = 0.5        # how thick the white lines are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=12, out="line")
def chalk(x, y):
    best = 0
    for lay in range(2):
        px = x + 0.55 * fbm(x, y, 2.4, 3.6, 512 + 9 * lay, 3) + 0.12 * fbm(x, y, 0.4, 1, 530, 3) + 0.37 * lay
        i = floor(px)
        for m in range(3):
            k = i + m - 1
            a = (k + 48) % 12
            c = k + 0.2 + 0.6 * rnd(a, lay, 513)
            w = (0.05 + 0.13 * lines) * (0.4 + 0.9 * (0.5 + 0.5 * noise(x, y, 0.5, 1.7, 514 + a))) 
            best = max(best, smoothstep(abs(px - c), w, w * 0.45) * smoothstep(noise(x, y + 3 * a, 0.9, 2.2, 540 + lay), -0.5, -0.15))
    return best
w    = chalk()
pore = scatter(count=260, shape="line", size=0.011, scale=(0.4, 1), aspect=0.4, angle=0, angle_spread=10, evenness=0.4, seed=515)
fib  = aniso_noise(scale=(130, 9), octaves=4, gain=0.7, seed=516)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=517)
d    = fine_detail(size=0.03, specks=0.3, pits=0.15, seed=518)
skin = ramp(0.6 * soft + 0.4 * fib, [(0.2, "#3f5a30"), (0.5, "#5f7d42"), (0.8, "#8a9a5a")]) * (0.65 + 0.6 * d.tone)
chalky = mix("#c9d2bf", "#edeee3", fib) * (0.75 + 0.4 * d.tone)
on   = (w.line - 0.25 * (1 - d.tone)).smoothstep(0.1, 0.35)
col  = mix(mix(skin, chalky, on), "#8a4030", pore.height.smoothstep(0.2, 0.5) * 0.85)
material(relief=0.008 * (0.5 + depth), tile_size=0.3, base=surface(albedo=col, roughness=0.5 + 0.3 * on, height=0.5 + 0.2 * soft + 0.12 * on + 0.35 * pore.height + 0.08 * fib + 0.05 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
