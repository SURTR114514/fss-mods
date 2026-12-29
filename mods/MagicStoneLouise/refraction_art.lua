-- Everything 折射 shows. LouiseGlass.dll turns the hidden members' own sprites
-- into glass that bends the picture behind them, and paints the crystal, the
-- beam, its four coloured rays and the splinters in front of the scenery.
return function(mod)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local floor,min,max,abs,sin,cos=math.floor,math.min,math.max,math.abs,math.sin,math.cos
    ffi.cdef[[
    typedef struct {int handle,grow,warn,crack,seed;} LouiseGlassPerson;
    typedef struct {int type,x,y,x2,y2,w,color,alpha;} LouiseGlassOp;
    void glass_open(uint32_t,uint32_t);
    void glass_set(int,int,const LouiseGlassPerson*,int,const LouiseGlassOp*,int);
    uint32_t glass_entry(void);
    const int* glass_stats(void);
    void glass_reset(void);
    ]]
    local lib=ffi.load(mod.dir..'LouiseGlass.dll')
    local flush=assert(loadfile(mod.dir..'flush.lua'))()(mod)
    lib.glass_open(flush.flush,mod.va.g_world)
    flush.add('glass',lib.glass_entry(),1)
    flush.next=lib.glass_entry()      -- anything drawn over the sky passes through here too

    local ICE={0x14384a,0x2a6478,0x4e9cae,0x8ccfd8,0xc4f0ee,0xf4fffc}
    local COOL=0x78e4ff
    local RAY={0xffb060,0xfff0a0,0x8cf4b8,0x78d8ff}
    local SAND={0xd8b078,0xf4dca8,ICE[5],ICE[6]}
    local LIFT=108                    -- the crystal floats this far above her feet
    local LIMIT=4096
    local A={}
    local ops=ffi.new('LouiseGlassOp[?]',LIMIT)
    local who=ffi.new('LouiseGlassPerson[8]')
    local n,clock=0,0
    local seed=9173
    local function rnd(a,b) seed=(seed*16807)%2147483647 local v=seed/2147483647 return a and a+(b-a)*v or v end
    local function round(x) return floor(x+.5) end
    local function rect(x,y,w,h,color,alpha)
        if n>=LIMIT then return end
        local o=ops[n]
        n=n+1
        o.type,o.x,o.y,o.x2,o.y2,o.w,o.color,o.alpha=0,round(x),round(y),w,h,0,color,round(255*(alpha or 1))
    end
    local function line(x,y,x2,y2,w,color,alpha)
        if n>=LIMIT then return end
        local o=ops[n]
        n=n+1
        o.type,o.x,o.y,o.x2,o.y2,o.w,o.color,o.alpha=1,round(x),round(y),round(x2),round(y2),w,color,round(255*alpha)
    end
    local function crystal(x,y,size,glow)
        if n>=LIMIT then return end
        local o=ops[n]
        n=n+1
        o.type,o.x,o.y,o.x2,o.y2,o.w,o.color,o.alpha=2,round(x),round(y),0,0,round(1000*size),glow and 1 or 0,255
    end

    local stone                       -- the crystal: grows, shines, bursts
    local bits={}                     -- grains of sand and splinters of glass
    function A.gather(on)
        if on then stone={t=0,size=0}
        elseif stone and not stone.shine then A.burst(12) stone=nil end
    end
    function A.burst(count)
        if not stone or not stone.x then return end
        for k=1,count do
            bits[#bits+1]={x=stone.x+rnd(-8,8),y=stone.y+rnd(-15,15)*stone.size,vx=rnd(-1.3,1.3),vy=rnd(-1.1,.1),g=.14,
                t=0,life=16+floor(rnd()*8),size=1+k%3,look=k}
        end
    end
    function A.shine(x,y,order)
        stone=stone or {t=0}
        stone.x,stone.y,stone.size,stone.shine=x,y-LIFT,1,0
        stone.to={}
        for _,p in ipairs(order) do if p.a~=0 and p.hp>0 and d(p.a+0x1d0)==1 then stone.to[#stone.to+1]=p.id end end
    end
    -- Splinters come off where the crack has just passed, from the head down.
    function A.shed(a,from,to,s)
        local b=d(a+0x40)
        if b==0 then return end
        local x,feet=(i(b+4)+i(b+12)/2)/100,(i(b+8)+i(b+16))/100
        for k=1,2 do
            local at=rnd(from,to)/1000
            if at>0 and at<1 then
                bits[#bits+1]={x=x+rnd(-10,10),y=feet-64+at*62,vx=rnd(-.9,.9),vy=rnd(-1.3,-.4),g=.18,floor=feet,
                    t=0,life=30,size=1+(k+s)%3,look=k+s}
            end
        end
    end
    function A.step(ours,hidden)
        clock=clock+1
        n=0
        if stone then
            stone.t=stone.t+1
            if not stone.shine then
                -- She is still chanting: the crystal follows her and the charge.
                local w=game.roster.world()
                local lead=w and w.room~=0 and d(w.room+0x200c) or 0
                local a=lead~=0 and d(lead+0xa14) or 0
                local b=a~=0 and d(a+0x40) or 0
                if b==0 or u(b+72)~=20951 then A.gather(false)
                else
                    stone.x,stone.y=floor((i(b+4)+i(b+12)/2)/100),floor((i(b+8)+i(b+16))/100)-LIFT
                    local p=min(1000,u(b+102))/1000
                    stone.size=max(0,min(1,(p-.12)/.8))
                    if p<.9 and clock%2==0 then
                        local r,g=rnd(0,6.283),rnd(28,54)
                        bits[#bits+1]={home=stone,r=r,far=g,t=0,life=20}
                    end
                end
            else stone.shine=stone.shine+1 end
        end
        if stone and stone.x then
            local bob=round(1.5*sin(clock*.09))
            local x,y,t=stone.x,stone.y+bob,stone.shine
            if t then
                if t<46 then
                    local f,k=min(1,t/9),t<36 and 1 or .5
                    local x0,y0=x-150,y-230
                    line(x0,y0,x0+146*f,y0+226*f,3,ICE[6],k)
                    line(x0-3,y0,x0-3+146*f,y0+226*f,2,ICE[5],k*.6)
                end
                if t>=9 and t<50 then
                    for k,id in ipairs(stone.to) do
                        local a=ours[id]
                        local b=a and d(a+0x40) or 0
                        local f=min(1,max(0,(t-9-(k-1)*4)/7))
                        if b~=0 and f>0 then
                            local p=t<38 and 1 or .45
                            local ex,ey=(i(b+4)+i(b+12)/2)/100,(i(b+8)+i(b+16))/100-46
                            local sx,sy=x+(({-6,-3,0,4})[k] or 0),y+12
                            local c=RAY[(k-1)%4+1]
                            line(sx,sy,sx+(ex-sx)*f,sy+(ey-sy)*f,2,c,p*.9)
                            line(sx-1,sy,sx-1+(ex-sx)*f,sy+(ey-sy)*f,1,ICE[6],p*.75)
                        end
                    end
                end
                if t==52 then A.burst(22) stone=nil end
            end
            if stone and stone.size>.2 then crystal(x,y,stone.size,t and t>=6 and t<42) end
        end
        for id,q in pairs(hidden) do
            local a=ours[id]
            local b=a and d(a+0x40) or 0
            if b~=0 and not q.gone and q.wait==0 and q.grow<1000 then       -- a ring of light at the feet
                local k=q.grow/1000
                local r=floor(6+14*k)
                local x,y=(i(b+4)+i(b+12)/2)/100,(i(b+8)+i(b+16))/100
                for z=-r,r do
                    if abs(z)>r-5 or (z+clock)%5==0 then rect(x+z,y-(abs(z)<r*.6 and 2 or 1),1,1,abs(z)>r-3 and ICE[6] or COOL,1-.6*k) end
                end
            end
        end
        local keep={}
        for _,p in ipairs(bits) do
            p.t=p.t+1
            if p.home then
                if stone==p.home and stone.x and p.t<p.life then
                    local k=(1-p.t/p.life)^1.4*p.far
                    rect(stone.x+k*cos(p.r+p.t*.06),stone.y+.8*k*sin(p.r+p.t*.06),1,1,SAND[min(4,1+floor(p.t/5))])
                    keep[#keep+1]=p
                end
            else
                p.x,p.y,p.vy=p.x+p.vx,p.y+p.vy,p.vy+p.g
                if p.t<p.life and (not p.floor or p.y<p.floor) then
                    local side=1+(p.look+floor(p.t/4))%3
                    for q=0,side-1 do for z=0,side-1-q do
                        rect(p.x+z,p.y+q,1,1,(p.look+floor(p.t/4))%2==1 and ICE[q==0 and 6 or 4] or ICE[z>0 and 5 or 6])
                    end end
                    keep[#keep+1]=p
                end
            end
        end
        bits=keep
    end
    function A.busy() return stone~=nil or #bits>0 or n>0 end
    function A.clear() stone=nil bits={} n=0 end
    function A.frame(hidden,off)
        local c=0
        if not off then
            for id,q in pairs(hidden) do
                if c<8 and (q.grow>0 or q.gone) then
                    local p=who[c]
                    c=c+1
                    p.handle,p.grow,p.warn,p.crack,p.seed=id,q.grow,q.warn or 0,q.crack,q.seed
                end
            end
        end
        local on=not off and (c>0 or n>0)
        if on and not flush.route('glass',true) then on=false end
        lib.glass_set(on and 1 or 0,clock,who,c,ops,on and n or 0)
        if not on then flush.route('glass',false) end
        A.on=on
    end
    function A.stats()
        local s=lib.glass_stats()
        return {frames=s[0],missed=s[1],sprites=s[2],us=s[3],worst=s[4],mean=s[0]>0 and s[5]*10/s[0] or 0,cell=s[6],layer=s[7],soft=s[8],ops=n}
    end
    A.reset=lib.glass_reset
    mod.log('Refraction art ready')
    return A
end
