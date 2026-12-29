# Old parchment, 30 cm across: scraped calfskin with hair follicles in drifts, faint veins, ruled lines and prick marks, cockled and browned
age = 0.5          # browning
flow = vec2(fbm(freq=2, octaves=3, gain=0.5, seed=2911) - 0.5, fbm(freq=2, octaves=3, gain=0.5, seed=2912) - 0.5)
wav  = warp(fbm(freq=2, octaves=3, gain=0.45, seed=2913), by=flow, amount=0.2)
drift = fbm(freq=3, octaves=4, gain=0.55, seed=2914).smoothstep(0.42, 0.68)
hair = scatter(density=0.15 + 0.85 * drift, count=5200, evenness=0.3, size=0.0022, scale=(0.4, 1), shape="line", aspect=0.35, angle=80, angle_spread=50, softness=0.6, seed=2915).height
vein = fractures(mode="network", scale=3, width=0.005, width_var=0.8, wiggle=1, branches=1, reach=0.25, rough=0.05, seed=2916).depth.blur(0.002)
@pixel(units=1, out="rule prick")
def ruled(x, y):
    v = y * 16
    f = (v - floor(v) - 0.5) / 16 + 0.0006 * noise(x, y, 0.2, 0.2, 2917)
    a = min(abs(x - 0.1), abs(x - 0.9))
    line = max(smoothstep(abs(f), 0.0018, 0.0007) * (x > 0.1) * (x < 0.9), smoothstep(a, 0.0018, 0.0007))
    return line * (0.6 + 0.4 * noise(x, y, 0.1, 0.03, 2918)), smoothstep(hypot(min(abs(x - 0.045), abs(x - 0.955)), f), 0.0042, 0.0022)
u    = ruled()
scrape = scratches(count=260, length=(0.05, 0.3), width=0.0016, angle=12, angle_spread=30, curve=0.3, seed=2919)
fine = fbm(freq=60, octaves=6, gain=0.8, seed=2920)
soft = fbm(freq=3, octaves=6, gain=0.58, seed=2921)
skin = palette(colors=[(0, "#e6d6b0"), (0.4, "#d9c496"), (0.75, "#ecdfc0"), (1, "#c9ae7c")], size=0.25, seed=2922) * (0.86 + 0.24 * fine)
skin = mix(skin, "#a87c46", soft.smoothstep(0.45, 0.75) * age)
col  = mix(mix(skin, "#8f7048", (0.5 * hair + 0.4 * vein).clamp()), "#7a5a3a", u.rule * 0.9)
material(relief=0.012, tile_size=0.3, base=surface(albedo=mix(col, "#4a3322", u.prick * 0.85), roughness=0.62 + 0.14 * fine, height=0.8 * wav + 0.05 * vein - 0.04 * hair - 0.05 * scrape - 0.03 * u.rule - 0.12 * u.prick))
