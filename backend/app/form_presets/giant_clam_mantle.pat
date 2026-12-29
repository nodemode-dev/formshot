# Giant clam mantle, 20 cm across: thick velvet folds in electric blue and green, rows of dark eyes and golden freckles
bright = 0.7       # glow of the colours
flow = vec2(fbm(freq=3, octaves=2, gain=0.4, seed=2421) - 0.5, fbm(freq=2, octaves=2, gain=0.4, seed=2422) - 0.5)
@pixel(units=1, out="fold v")
def lips(x, y):
    w = y * 3 + 0.33 * sin(6.2832 * 2 * x) + 0.13 * sin(6.2832 * 5 * x + 2) + 0.3 * noise(x, y, 0.4, 0.4, 2423)
    return 0.5 - 0.5 * cos(6.2832 * w), w - floor(w)
l    = lips()
iris = scatter(count=700, evenness=0.4, size=0.0075, scale=(0.4, 1), softness=0.5, seed=2424)
eye  = scatter(density=(0.14 - abs(l.v - 0.3)).smoothstep(0, 0.05), count=700, evenness=0.8, size=0.011, scale=(0.7, 1), softness=0.7, seed=2425).height
vein = warp(fbm(freq=12, octaves=4, gain=0.6, mode="ridged", seed=2426), by=flow, amount=0.1)
soft = fbm(freq=3, octaves=4, gain=0.5, seed=2427)
fine = fbm(freq=90, octaves=4, gain=0.8, seed=2428)
hue  = ramp(l.v + 0.25 * (soft - 0.5), [(0.0, "#1f3f9f"), (0.2, "#2f7ad0"), (0.4, "#2fb0a8"), (0.6, "#3f8a5a"), (0.8, "#4a3a8a"), (1, "#1f3f9f")])
dull = mix("#5a4a34", "#8a7a52", soft)
col  = mix(dull, hue, 0.3 + bright) * (0.65 + 0.45 * vein + 0.15 * fine)
col  = mix(col, "#d9b84a", iris.height * 0.65 * l.v.smoothstep(0.45, 0.6))
col  = mix(col, "#1f2030", eye.smoothstep(0.1, 0.5))
col  = mix(col, "#7fe0e6", eye.smoothstep(0.8, 1) * 0.8)
material(relief=0.1, tile_size=0.2, base=surface(albedo=col, roughness=0.3 + 0.2 * fine, height=0.85 * l.fold + 0.08 * vein + 0.04 * eye))
