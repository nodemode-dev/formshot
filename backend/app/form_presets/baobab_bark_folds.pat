# Baobab bark, 1.5 m across: grey-pink trunk sagging in thick folds and rolls like melted wax, shiny on the swellings, cut marks and pocks

sag  = 0.6         # how deep the folds hang
rain = 0.08        # wet after rain
@pixel(units=6, out="h fold")
def rolls(x, y):
    py = y + 1.0 * noise(x, y, 3, 2.6, 601) + 0.25 * noise(x, y, 1.2, 1, 602)
    t = py - floor(py)
    other = py * 2 + 0.7 * noise(x, y, 1.8, 1.8, 603)
    s = other - floor(other)
    on = smoothstep(noise(x, y, 1.6, 1.2, 604), -0.1, 0.35)
    deep = smoothstep(noise(x, y, 2.2, 1.6, 600), -0.45, 0.25)
    big = sqrt(max(1 - (2 * t - 1) ** 2, 0)) * (0.7 + 0.3 * t)
    small = sqrt(max(1 - (2 * s - 1) ** 2, 0))
    return 0.62 * mix(0.75, big, deep) + 0.16 * mix(1, small, on), max(deep * (1 - smoothstep(big, 0.05, 0.5)), 0.6 * on * (1 - smoothstep(small, 0.05, 0.45)))
f    = rolls()
soft = fbm(freq=4, octaves=6, gain=0.6, seed=605)
wr   = warp(aniso_noise(scale=(12, 90), octaves=4, gain=0.65, seed=606), amount=0.04, freq=4, seed=607)
pock = scatter(count=150, shape="disc", size=0.012, scale=(0.2, 1), profile="dome", outline="natural", seed=608)
d    = fine_detail(size=0.02, specks=0.3, pits=0.35, cracks=0.3, seed=609)
skin = palette(colors=[(0, "#8f8580"), (0.4, "#a89a92"), (0.75, "#94827a"), (1, "#b5a69a")], size=0.2, detail=0.7, seed=610) * (0.6 + 0.6 * d.tone + 0.15 * wr)
material(relief=0.02 + 0.06 * sag, tile_size=1.5, base=surface(albedo=mix(mix(skin, "#4e4039", f.fold.clamp() * 0.7), "#5b4b42", pock.height * 0.6), roughness=0.52 + 0.2 * d.tone, height=f.h + 0.12 * soft + 0.03 * wr - 0.05 * pock.height + 0.015 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
