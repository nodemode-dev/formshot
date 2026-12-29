# Octopus arms, 20 cm across: double rows of cupped suckers growing smaller along each rusty arm, slick and wet
wet = 0.7          # wet shine
@pixel(units=1, out="arm rim cup groove")
def arms(x, y):
    sx = x * 3 + 0.22 * sin(6.2832 * y)
    i = floor(sx) % 3
    a = sx - floor(sx) - 0.5
    arm = sqrt(max(1 - (a / 0.5) ** 2, 0))
    rim, cup, gr = 0, 0, 0
    yy = y + 0.31 * i
    if i % 2 > 0.5:
        yy = -yy
    yy = yy - floor(yy)
    z = yy * 6
    for k in range(3):
        n = floor(z) + k - 1
        for side in range(2):
            m = n % 6
            size = 0.215 - 0.016 * m
            cy = n + 0.25 + 0.5 * side
            cx = (side - 0.5) * 0.42 * (1 - 0.05 * m)
            dx, dy = a - cx, (z - cy) * 0.5
            d = hypot(dx, dy) / size
            th = atan2(dy, dx)
            r = exp(-(((d - 0.8) / 0.2) ** 2))
            if r > rim:
                rim = r
                gr = (0.5 + 0.5 * cos(12 * th)) * smoothstep(d, 0.95, 0.75) * smoothstep(d, 0.25, 0.45)
            cup = max(cup, smoothstep(d, 0.72, 0.3))
    return arm, rim, cup, gr
o    = arms()
gran = worley(scale=70, bend=0.4, seed=2231)
bump = (1 - 1.4 * gran.f1).clamp()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=2232)
fine = fbm(freq=90, octaves=4, gain=0.8, seed=2233)
skin = mix("#7a3024", "#c9694a", 0.5 * soft + 0.35 * bump) 
pale = mix("#d9a890", "#f0dccb", 0.6 * fine + 0.4 * soft)
on   = max(o.rim, o.cup)
col  = mix(skin, pale, on.smoothstep(0.2, 0.6))
col  = mix(col, "#a35a48", o.cup * 0.6 + 0.25 * o.groove)
material(relief=0.075, tile_size=0.2, base=surface(albedo=col * (0.45 + 0.6 * o.arm), roughness=(0.55 - 0.42 * wet + 0.14 * fine).clamp(0.08, 1), height=0.65 * o.arm + 0.3 * o.rim - 0.25 * o.cup - 0.05 * o.groove + 0.05 * bump * (1 - on)))
