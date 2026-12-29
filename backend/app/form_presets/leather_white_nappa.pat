# White nappa, 20 cm across: soft fine grain, square panels joined with a flat seam and two rows of stitches
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.55       # shine
gr   = 0.6 + 0.4 * worley(scale=90, bend=0.6, seed=1).border.smoothstep(0, 0.15) - 0.25 * scatter(count=2600, size=0.0018, scale=(0.4, 1), softness=1, seed=2)
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
@pixel(units=1, out="seam thread")
def panels(x, y):
    a, b = x * 2 - floor(x * 2) - 0.5, y * 2 - floor(y * 2) - 0.5
    s, r = 0, 0
    for d, o in [(abs(a), y), (abs(b), x)]:
        s = max(s, smoothstep(d, 0.012, 0.002))
        f = o * 44 - floor(o * 44)
        r = max(r, smoothstep(abs(d - 0.05), 0.012, 0.006) * (abs(f - 0.5) < 0.32))
    return s, r
p    = panels()
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#c9c5bc", "#dedad1", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#ece9e2", rub)
hide = mix(hide * (1 - 0.55 * p.seam), "#a39a88", p.thread)
material(relief=0.008, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.15 * gr + 0.2 * soft + 0.4 - 0.4 * p.seam + 0.2 * p.thread))
