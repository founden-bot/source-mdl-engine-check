import struct,sys,collections
base=sys.argv[1]
b=open(base+'.dx90.vtx','rb').read()
u=lambda o,f='<i':struct.unpack_from(f,b,o)[0]
print('vtx ver',u(0),'cache',u(4),'bps',u(8,'<H'),'bpt',u(10,'<H'),'bpv',u(12),'chk',hex(u(16)&0xffffffff),'lods',u(20),'mrl',u(24),'nbp',u(28),u(32),'len',len(b))
print('mrl',u(u(24)),u(u(24)+4))
for i in range(u(28)):
    bp=u(32)+8*i; print('bp',i,u(bp),u(bp+4))
    for m in range(u(bp)):
        mo=bp+u(bp+4)+8*m; print(' model lods',u(mo),u(mo+4))
        for l in range(u(mo)):
            lo=mo+u(mo+4)+12*l; print('  lod meshes',u(lo),u(lo+4),'switch',u(lo+8,'<f'))
            for k in range(min(4,u(lo))):
                me=lo+u(lo+4)+9*k; print('   mesh sg',u(me),u(me+4),'flags',b[me+8])
                for g in range(u(me)):
                    sg=me+u(me+4)+25*g; nv,vo,ni,io,ns,so=struct.unpack_from('<6i',b,sg)
                    print('    sg verts',nv,vo,'idx',ni,io,'strips',ns,so,'flags',b[sg+24], 'abs v',sg+vo,'i',sg+io,'s',sg+so)
                    for s in range(min(ns,4)):
                        st=sg+so+27*s; a=struct.unpack_from('<4i',b,st); print('     strip',a,'bones',u(st+16,'<h'),'fl',b[st+18],'bsc',u(st+19),u(st+23), [struct.unpack_from('<2i',b,st+u(st+23)+8*q) for q in range(min(6,u(st+19)))])
                    print('     v',[struct.unpack_from('<3BBH3b',b,sg+vo+9*q) for q in range(min(4,nv))],'idx',struct.unpack_from('<%dH'%min(12,ni),b,sg+io))
v=open(base+'.vvd','rb').read()
print('vvd',v[:4],struct.unpack_from('<3i',v,4)[0],hex(struct.unpack_from('<I',v,8)[0]),struct.unpack_from('<i8i4i',v,12),len(v))
vs=struct.unpack_from('<i',v,56)[0]; ts=struct.unpack_from('<i',v,60)[0]
for q in range(3): print(struct.unpack_from('<3f3BB',v,vs+48*q),struct.unpack_from('<8f',v,vs+48*q+16),'tan',struct.unpack_from('<4f',v,ts+16*q))
