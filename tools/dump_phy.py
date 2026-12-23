import struct,sys
b=open(sys.argv[1],'rb').read()
u=lambda o,f='<i':struct.unpack_from(f,b,o)[0]
print('hdr',[u(4*i) for i in range(3)],hex(u(12)&0xffffffff)); o=16
for s in range(u(8)):
    size=u(o); p=o+4
    print('solid',s,'size',size,b[p:p+4],'ver',hex(u(p+4,'<H')),'type',u(p+6,'<H'),'surf',u(p+8),'drag',struct.unpack_from('<3f',b,p+12),'axis',u(p+24))
    c=p+28
    bf=u(c+28,'<I'); print('  mc',struct.unpack_from('<3f',b,c),'inertia',struct.unpack_from('<3f',b,c+12),'r',u(c+24,'<f'),'dev',bf&255,'bytes',bf>>8,'tree',u(c+32),'dummy',u(c+36),u(c+40),b[c+44:c+48])
    def node(n,d=0):
        print('  '+' '*d+'node at',n-c,'right',u(n),'ledge',u(n+4),'c',struct.unpack_from('<3f',b,n+8),'r',u(n+20,'<f'),'box',list(b[n+24:n+28]))
        if u(n+4):
            L=n+u(n+4); fl=u(L+8,'<I'); nt=u(L+12,'<h')
            print('  '+' '*d+' ledge at',L-c,'pts',u(L),'client',u(L+4),'flags',hex(fl&255),'size16',fl>>8,'tris',nt,u(L+14,'<h'))
            if s==0 and d<2:
                pmax=0
                for t in range(nt):
                    T=L+16+16*t; w=u(T,'<I'); e=[u(T+4+4*k,'<I') for k in range(3)]
                    def opp(x):
                        x=(x>>16)&0x7fff; return x-0x8000 if x&0x4000 else x
                    if t<6: print('     tri',w&0xfff,(w>>12)&0xfff,(w>>24)&0x7f,w>>31,[(x&0xffff,opp(x),x>>31) for x in e])
                    pmax=max(pmax,*[x&0xffff for x in e])
                for q in range(min(3,pmax+1)): print('     pt',struct.unpack_from('<4f',b,L+u(L)+16*q))
        if u(n) and d<6: node(n+28,d+1); node(n+u(n),d+1)
    if s<3: node(c+u(c+32))
    o+=4+size
print(b[o:].decode('latin1')[:int(sys.argv[2]) if len(sys.argv)>2 else 1500])
