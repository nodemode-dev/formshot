# Shearling jacket hide, 50 cm across: brown sueded panels with thick curly cream wool bursting out along every seam
wool = 0.5         # how far the wool stands out
@pixel(units=1, out="tuft_ lap")
def seams(x, y):
    a = abs(x * 2 - round(x * 2)) / 2 
    j = floor(y * 2)
    b = abs(y * 2 - round(y * 2)) / 2
    side = (floor(x * 2) + round(y * 2)) % 2
    if side > 0.5:
        b = 9
    d = min(a, b) + 0.009 * fbm(x, y, 0.06, 0.06, 2741, 3)
    return d, smoothstep(d, 0.09, 0.0)
s    = seams()
p    = pile(count=46, kind="cut", lean=0.5, angle=270, stray=1, clump=0.9, splay=1, fibres=26, twist=0.9, uneven=0.9, seed=2742)
fuzz = fbm(freq=100, octaves=4, gain=0.9, seed=2743)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=2744)
crk  = fractures(mode="network", scale=16, width=0.0022, wiggle=0.6, branches=0.8, rough=0.4, seed=2745).depth
w    = 0.02 + 0.035 * wool
on   = (w - s.tuft_ + 0.012 * (p.height - 0.5)).smoothstep(0, 0.006)
hide = mix("#5c3a24", "#9a6a43", 0.6 * soft + 0.4 * fuzz)
hide = mix(hide, "#3a2416", crk * 0.6)
fur  = ramp(0.7 * p.tone + 0.3 * fuzz, [(0.1, "#8a714c"), (0.45, "#d6c39c"), (0.8, "#efe6d0")])
material(relief=0.05, tile_size=0.5, base=surface(albedo=mix(hide, fur, on), roughness=0.75 + 0.18 * on, height=mix(0.45 + 0.1 * soft - 0.06 * crk - 0.2 * s.lap, 0.45 + 0.55 * p.height, on)))
