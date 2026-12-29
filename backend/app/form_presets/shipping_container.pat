# Shipping container side, 2.4 m across: pressed trapezoid ribs, oxide-red paint, scrapes on the ribs, rust at the scars
damage = 0.4       # scrapes and rust
@pixel(units=8, out="height face")
def ribs(x, y):
    a = abs(x - floor(x) - 0.5) * 2
    return smoothstep(a, 0.62, 0.38), smoothstep(a, 0.36, 0.34)
b    = ribs()
soft = fbm(freq=4, octaves=9, gain=0.68, seed=1)
scr  = scratches(count=int(40 + 160 * damage), bundle_size=4, bundle_width=0.012, length=(0.05, 0.45), width=0.0022, angle_spread=14, breakup=0.4, seed=2) * b.height.smoothstep(0.7, 1)
hurt = max(scr.smoothstep(0.18, 0.4), (soft + 0.1 * b.height - 0.86 + 0.25 * damage).smoothstep(0, 0.02))
halo = hurt.blur(0.006).auto_levels()
run  = trickle(hurt, length=0.12, spacing=0.008, chance=0.35, width=0.004, seed=3)
d    = fine_detail(size=0.03, specks=0.3, pits=0.2, seed=4)
paint = mix("#7b2f24", "#9c4637", 0.5 * d.tone + 0.5 * soft)
paint = mix(paint, "#b58a7c", soft.smoothstep(0.5, 0.75) * 0.35)
rust = mix("#4a2616", "#96552f", d.tone)
material(relief=0.02, tile_size=2.4, base=surface(albedo=mix(mix(paint, "#6b3b22", max(0.6 * halo, 0.55 * run.out)), rust, hurt), roughness=mix(0.48 + 0.14 * d.tone + 0.2 * soft, 0.88, hurt), height=0.9 * b.height + 0.02 * d.height - 0.01 * hurt))
