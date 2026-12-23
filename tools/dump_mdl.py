import struct,sys
b=open(sys.argv[1],'rb').read()
u=lambda o,f='<i':struct.unpack_from(f,b,o)[0]
v3=lambda o:struct.unpack_from('<3f',b,o)
def s(o):
    e=b.index(b'\0',o); return b[o:e].decode('latin1')
print('id',b[:4],'ver',u(4),'chk',hex(u(8)&0xffffffff),'name',s(12),'len',u(76),len(b))
for n,o in [('eye',80),('illum',92),('hullmin',104),('hullmax',116),('viewmin',128),('viewmax',140)]: print(n,v3(o))
print('flags',hex(u(152)))
names='numbones boneidx nbctl bctl nhbs hbs nanim anim nseq seq actver evidx ntex tex ncd cd nskinref nskinfam skin nbp bp natt att nnodes node nodename nflexdesc flexdesc nfc fc nfr fr nik ik nmouth mouth npp pp surfprop kv kvsize nikauto ikauto'.split()
h={}
for i,n in enumerate(names): h[n]=u(156+4*i)
print(h); print('mass',u(328,'<f'),'contents',hex(u(332)),'ninc',u(336),u(340),'virt',u(344),'animblk',u(348),u(352),u(356),u(360),'bonetable',u(364),'vb',u(368),u(372),'dl',b[376:380].hex(),'u4',u(380),'fcui',u(384),u(388),'vas',u(392,'<f'),'u3',u(396),'hdr2',u(400),'u2',u(404))
print('surfaceprop',s(h['surfprop'])); print('kv',b[h['kv']:h['kv']+h['kvsize']][:300])
h2=u(400)
if h2: print('hdr2',[u(h2+4*i) for i in range(8)],'maxeye',u(h2+12,'<f'))
nb=h['numbones']
print('bonetable',list(b[u(364):u(364)+nb])[:40])
def bone(i):
    o=h['boneidx']+216*i
    return s(o+u(o)),u(o+4),struct.unpack_from('<6i',b,o+8),v3(o+32),struct.unpack_from('<4f',b,o+44),v3(o+60),v3(o+72),v3(o+84),struct.unpack_from('<12f',b,o+96),struct.unpack_from('<4f',b,o+144),hex(u(o+160)),u(o+164),u(o+168),u(o+172),s(o+u(o+176)),hex(u(o+180))
for i in range(min(nb,int(sys.argv[2]) if len(sys.argv)>2 else 4)):
    print(i,bone(i))
for i in range(h['nhbs']):
    o=h['hbs']+12*i; print('hbset',s(o+u(o)),u(o+4),u(o+8))
    for j in range(min(4,u(o+4))):
        q=o+u(o+8)+68*j; print('  box',u(q),u(q+4),v3(q+8),v3(q+20),u(q+32))
for i in range(min(6,h['nanim'])):
    o=h['anim']+100*i
    print('anim',i,'base',u(o),s(o+u(o+4)),'fps',u(o+8,'<f'),'flags',hex(u(o+12)),'nf',u(o+16),'mov',u(o+20),u(o+24),'block',u(o+52),u(o+56),'ik',u(o+60),u(o+64),u(o+68),'lh',u(o+72),u(o+76),'sec',u(o+80),u(o+84),'zf',u(o+88,'<h'),u(o+90,'<h'),u(o+92),u(o+96,'<f'))
    a=o+u(o+56)
    if u(o+52)==0 and u(o+56):
        for k in range(4):
            nx=u(a+2,'<h'); print('   ',b[a],hex(b[a+1]),nx,b[a+4:a+4+20].hex())
            if nx==0: break
            a+=nx
for i in range(min(6,h['nseq'])):
    o=h['seq']+212*i
    print('seq',i,'base',u(o),s(o+u(o+4)),repr(s(o+u(o+8))),'flags',hex(u(o+12)),'act',u(o+16),u(o+20),'ev',u(o+24),u(o+28),'bb',v3(o+32),v3(o+44),'blends',u(o+56),'animidx',u(o+60),'mov',u(o+64),'gs',u(o+68),u(o+72),'par',struct.unpack_from('<2i4fi',b,o+76),'fade',struct.unpack_from('<2f',b,o+104),'nodes',struct.unpack_from('<3i',b,o+112),'ph',struct.unpack_from('<3f',b,o+124),'next',u(o+136),'pose',u(o+140),'nik',u(o+144),'al',u(o+148),u(o+152),'wl',u(o+156),'pk',u(o+160),'ikl',u(o+164),u(o+168),'kv',u(o+172),u(o+176),'cyc',u(o+180),'am',u(o+184),u(o+188),[u(o+192+4*k) for k in range(5)])
    print('   blends',struct.unpack_from('<%dh'%max(1,u(o+56)),b,o+u(o+60)),'w',struct.unpack_from('<%df'%min(nb,6),b,o+u(o+156)))
for i in range(h['ntex']):
    o=h['tex']+64*i; print('tex',s(o+u(o)),[u(o+4*k) for k in range(1,16)])
for i in range(h['ncd']): print('cd',repr(s(u(h['cd']+4*i))))
print('skin',struct.unpack_from('<%dh'%(h['nskinref']*h['nskinfam']),b,h['skin'])[:20])
for i in range(h['nbp']):
    o=h['bp']+16*i; print('bp',s(o+u(o)),u(o+4),u(o+8),u(o+12))
    for m in range(u(o+4)):
        q=o+u(o+12)+148*m; print('  model',s(q),'type',u(q+64),'rad',u(q+68,'<f'),'meshes',u(q+72),u(q+76),'nv',u(q+80),'vi',u(q+84),'ti',u(q+88),'att',u(q+92),u(q+96),'eye',u(q+100),u(q+104),[u(q+108+4*k) for k in range(10)])
        for k in range(min(5,u(q+72))):
            r=q+u(q+76)+116*k; print('    mesh mat',u(r),'mi',u(r+4),'nv',u(r+8),'vo',u(r+12),'flex',u(r+16),u(r+20),'mt',u(r+24),u(r+28),'id',u(r+32),'c',v3(r+36),'vd',[u(r+48+4*z) for z in range(9)],[u(r+84+4*z) for z in range(8)])
for i in range(h['npp']):
    o=h['pp']+20*i; print('pp',s(o+u(o)),u(o+4),v3(o+8))
for i in range(h['nik']):
    o=h['ik']+16*i; print('ik',s(o+u(o)),u(o+4),u(o+8),[ (u(o+u(o+12)+28*k),v3(o+u(o+12)+28*k+4)) for k in range(u(o+8))])
for i in range(h['natt']):
    o=h['att']+92*i; print('att',s(o+u(o)),u(o+4),u(o+8),struct.unpack_from('<12f',b,o+12))
for i in range(u(336)):
    o=u(340)+8*i; print('include',repr(s(o+u(o))),s(o+u(o+4)))
