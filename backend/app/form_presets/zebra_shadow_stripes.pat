# Shadow-striped zebra coat, 80 cm across: broad black bands with a faint brown stripe between each pair, forking
shadow = 0.6       # strength of the brown shadow stripes
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=401) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=402) - 0.5))
hair = warp(aniso_noise(scale=(230, 24), octaves=3, gain=0.75, seed=403), by=flow, amount=0.04)
tuft = warp(aniso_noise(scale=(46, 16), octaves=3, gain=0.6, seed=404), by=flow, amount=0.04)

@pixel(units=1, out="black brown")
def bands(x, y):
    q = 0.16 * noise(x, y, 0.45, 0.45, 406) + 0.03 * noise(x, y, 0.12, 0.12, 407)
    v = x * 5 + y * 1 + q * 5
    f = abs(v - floor(v) - 0.5) * 2
    w = 0.5 + 0.12 * noise(x, y, 0.3, 0.2, 408)
    return smoothstep(f, w, w + 0.07), smoothstep(f, 0.17, 0.08) * smoothstep(noise(x, y, 0.2, 0.3, 409), -0.5, -0.1)
b    = bands()
blk  = warp(b.black, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.014)
brn  = warp(b.brown, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.02)
white = mix("#d8ccb6", "#efe6d4", tuft)
col  = mix(white, "#a3835f", brn * shadow)
col  = mix(col, mix("#2a2523", "#4c423c", hair), blk * 0.95) * (0.72 + 0.4 * hair)
material(relief=0.005, tile_size=0.8, base=surface(albedo=col, roughness=0.62 + 0.12 * tuft, height=0.5 * hair + 0.4 * tuft))
