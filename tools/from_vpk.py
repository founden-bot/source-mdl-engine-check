# Reads files out of the installed game's VPKs into a temporary folder of the runner (never published).
import sys, os, glob, struct
def entries(d):
    b = open(d, 'rb').read()
    ver, tree = struct.unpack_from('<2I', b, 4); o = 12 if ver == 1 else 28; base = o + tree
    def s():
        nonlocal o
        e = b.index(b'\0', o); r = b[o:e].decode('latin1'); o = e + 1; return r
    while True:
        ext = s()
        if not ext: break
        while True:
            p = s()
            if not p: break
            while True:
                n = s()
                if not n: break
                crc, pre, arc, off, ln, term = struct.unpack_from('<IHHIIH', b, o); o += 18
                data = b[o:o + pre]; o += pre
                name = (p + '/' if p != ' ' else '') + n + '.' + ext
                yield name.lower(), data, arc, off, ln, base, d
def read(e):
    name, pre, arc, off, ln, base, d = e
    if arc == 0x7fff: f = open(d, 'rb'); f.seek(base + off)
    else: f = open(d[:-7] + '%03d.vpk' % arc, 'rb'); f.seek(off)
    return pre + f.read(ln)
root, out, want = sys.argv[1], sys.argv[2], [w.lower() for w in sys.argv[3:]]
for d in glob.glob(root + '/**/*_dir.vpk', recursive=True):
    for e in entries(d):
        if any(e[0].startswith(w) for w in want):
            q = os.path.join(out, e[0])
            if os.path.exists(q): continue
            os.makedirs(os.path.dirname(q), exist_ok=True); open(q, 'wb').write(read(e)); print(os.path.basename(d), e[0], len(e[1]) + e[4])
