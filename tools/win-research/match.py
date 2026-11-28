"""Find which exported image is drawn at a place on a real screenshot.

Usage:
    python3 match.py SCREENSHOT X Y W H [--size N] [--scale N] [--top K] LIB_DIR...

Every PNG in the LIB_DIRs whose height is N (default: any) is a candidate;
strips whose width is a multiple of their height are split into cells
(named file#index). Each candidate is composited over the screenshot at every
position inside the region X,Y,W,H, and the alpha-weighted mean difference to
the screenshot is its score (0 = identical). Prints the best K candidates
with their positions. Works on lossy (JPEG) screenshots too: the score is
relative, the best match is what matters. With --scale, candidates of
--size are resized to that size first (Windows draws some icons scaled, e.g.
32px icons at 24px in the Start menu).
"""
import glob
import os
import sys

from PIL import Image, ImageChops, ImageStat


def candidates(dirs, size):
    for d in dirs:
        for f in sorted(glob.glob(os.path.join(d, '*.png'))):
            im = Image.open(f).convert('RGBA')
            name = os.path.relpath(f)
            w, h = im.size
            if size and h != size:
                continue
            if w > h and w % h == 0:
                for k in range(w // h):
                    yield f'{name}#{k}', im.crop((k * h, 0, k * h + h, h))
            elif w == h or not size:
                yield name, im


def score(real, icon, x, y):
    crop = real.crop((x, y, x + icon.width, y + icon.height))
    comp = Image.alpha_composite(crop, icon)
    diff = ImageChops.difference(crop.convert('RGB'), comp.convert('RGB'))
    s = sum(ImageStat.Stat(diff).sum)
    a = ImageStat.Stat(icon.getchannel('A')).sum[0] / 255
    return s / max(a, 1) / 3


def main(argv):
    size, scale, top, rest = 0, 0, 5, []
    it = iter(argv)
    for a in it:
        if a == '--size':
            size = int(next(it))
        elif a == '--scale':
            scale = int(next(it))
        elif a == '--top':
            top = int(next(it))
        else:
            rest.append(a)
    shot, x, y, w, h, *dirs = rest
    x, y, w, h = map(int, (x, y, w, h))
    real = Image.open(shot).convert('RGBA')
    results = []
    for name, icon in candidates(dirs, size):
        if scale:
            icon = icon.resize((scale, scale), Image.BICUBIC)
        if icon.width > w or icon.height > h:
            continue
        a = ImageStat.Stat(icon.getchannel('A')).sum[0] / 255
        if a < icon.width * icon.height * 0.25:
            continue  # mostly transparent: would match anything
        best = min((score(real, icon, x + dx, y + dy), x + dx, y + dy)
                   for dx in range(w - icon.width + 1) for dy in range(h - icon.height + 1))
        results.append((best, name))
    results.sort()
    for (s, bx, by), name in results[:top]:
        print(f'{s:7.2f}  {name}  at {bx},{by}')


if __name__ == '__main__':
    main(sys.argv[1:])
