# Crab shell, 12 cm across: brick orange carapace crowded with rounded warts, pale grooves, limy cream blotches
worn = 0.4         # worn pale high points
@pixel(units=1, out="furrow dome")
def back(x, y):
    d, who = cells(x + 0.05 * noise(x, y, 0.3, 0.3, 2271), y + 0.05 * noise(x, y, 0.3, 0.3, 2272), 0.45, 2273)
    return smoothstep(d, 0.03, 0.0), smoothstep(d, 0.0, 0.17)
b    = back()
wart = scatter(density=0.25 + 0.75 * b.dome, count=900, evenness=0.5, size=0.017, scale=(0.25, 1), value=(0.7, 1), softness=1, profile="dome", seed=2274)
r    = tile_random(wart.id, seed=2275).value
pit  = scatter(count=1500, size=0.0022, scale=(0.5, 1), softness=1, seed=2276).height
soft = fbm(freq=4, octaves=6, gain=0.6, seed=2277)
fine = fbm(freq=90, octaves=5, gain=0.8, seed=2278)
red  = mix("#9c3318", "#d96a32", 0.55 * soft + 0.35 * fine)
col  = mix(red, "#e8b483", (soft - 0.58).smoothstep(0, 0.1) * 0.7)
col  = mix(col, "#f0cfa4", wart.height.smoothstep(0.55, 0.95) * (0.3 + worn * r))
col  = mix(mix(col, "#d9a57a", b.furrow * 0.7), "#6b2614", pit * 0.5)
material(relief=0.05, tile_size=0.12, base=surface(albedo=col, roughness=0.36 + 0.18 * fine, height=0.55 * b.dome + 0.4 * wart.height - 0.05 * pit + 0.03 * fine))
