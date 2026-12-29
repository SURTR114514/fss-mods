-- 五光十色 / Seven Gems. While X stays held a new stone sets itself into the seal
-- every second. Released together, each of them takes one blow for Louise.
return function(mod,rockfall,louise)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local floor,min,max=math.floor,math.min,math.max
    local sin,cos,sqrt,pi=math.sin,math.cos,math.sqrt,math.pi
    local TAU=2*pi

    -- Tuning. Ticks are 16 ms.
    local T={
        base=4,           -- MP, plus one for every stone
        charge=3000/16,   -- 3 s until the seal is open and the first stone is there
        every=1000/16,    -- one more each second
        most=7,
        mercy=40,         -- ticks without another hit after a stone broke (a party member's own value)
        spark=26,         -- ticks of the light that flies up before a stone appears
        turn=200,         -- ticks for one round
        arc=94,           -- radius on the seal
        orbit={47,15,-.20,-32}, -- half width, half height, tilt, height of the centre
    }
    local G={T=T,stats={born=0,cast=0,broken=0,lost=0,ended=0}}
    local art=assert(loadfile(mod.dir..'gems_art.lua'))()(mod)
    local cue=assert(loadfile(mod.dir..'gems_audio.lua'))()(mod)
    G.art=art
    local chant            -- the stones of the running chant
    local owner            -- whom the released stones protect
    local stones={}        -- released: {k=colour, ph=angle, t=ticks, ...}
    local events={}        -- breaking, at a place in the world
    local tick,serial=0,0

    ------------------------------------------------------------------ rules
    local function place()
        local w,map=game.roster.world(),game.map.get()
        if not w or w.room==0 or not map then return end
        return map.area,w.room,d(w.world+0x1048)
    end
    local function feet(b) return floor((i(b+4)+i(b+12)*.5)/100),floor((i(b+8)+i(b+16))/100) end
    local function same(q)
        if d(q.a+0x40)~=q.b or d(q.a+0x1d8)~=louise then return false end
        local area,room,grid=place()
        return area==q.area and room==q.room and grid==q.grid
    end
    function G.count() return #stones end
    function G.waiting() return chant and chant.n or 0 end
    function G.stones() return stones end
    local function on(k) local a=pi-(k-1)*pi/6 return T.arc*cos(a),-36-T.arc*sin(a) end
    local function round1(ph)
        local o=T.orbit
        return o[1]*cos(ph),o[4]+o[2]*sin(ph)+o[3]*o[1]*cos(ph),sin(ph)
    end
    local function spot(g,t)
        local x,y,z=round1(g.ph-(g.t-t)*TAU/T.turn)
        local k=(t-6-g.order*2)/46
        if k>=1 then return x,y,z end
        k=min(1,max(0,k)) k=k*k*(3-2*k)
        -- Off the seal: turn and close in on the ring round her.
        local ax,ay=on(g.k)
        ay=ay+36
        local th,r1=math.atan2(ay,ax),sqrt(x*x+(y+36)^2)
        local dd=math.atan2(y+36,x)-th
        dd=dd+TAU*floor((g.wind-dd)/TAU+.5)
        local r=T.arc*(1-.45*sin(pi*k))+(r1-T.arc)*k
        return (T.arc+(r1-T.arc)*k)*cos(th+dd*k),min(-9,-36+r*sin(th+dd*k)),k<.5 and 1 or z
    end
    local function event(q,x,y)
        serial=serial+1
        q.at,q.X,q.Y,q.seed=tick,x,y,serial
        events[#events+1]=q
        if #events>3 then table.remove(events,1) end
    end
    local function shatter(list,b)
        if #list==0 then return end
        local x,y=feet(b)
        event({stones=list},x,y)
        cue('cancel')
    end
    -- Every stone she still has, as it is on screen now.
    local function fall(why)
        local list={}
        for _,g in ipairs(stones) do local x,y=spot(g,g.t) list[#list+1]={k=g.k,x=x,y=y} end
        if owner and #list>0 then shatter(list,owner.b) end
        G.stats.ended=G.stats.ended+1
        mod.log('Gems end',why,#list)
        stones,owner={},nil
    end
    local function drop()
        local c=chant
        chant=nil
        if not c or c.n==0 then return end
        local list={}
        for k=1,c.n do local x,y=on(c.colours[k]) list[k]={k=c.colours[k],x=x,y=y} end
        G.stats.lost=G.stats.lost+c.n
        mod.log('Gems lost',c.n)
        if d(c.a+0x40)==c.b then shatter(list,c.b) end
    end
    function G.clear() chant,owner,stones,events=nil,nil,{},{} end

    ------------------------------------------------------------------ the blow
    assert(mod.hook.typed(mod.va.char_take_hit,'int __thiscall(uint32_t)',{pre=function(ctx)
        if not owner or #stones==0 or ctx.args[1]~=owner.a or ctx.blocked then return end
        local a,b=owner.a,owner.b
        local by,src=d(a+0x15acc),d(a+0x15ad0)
        -- Poison and the like have nobody behind them: no stone can stand in its way.
        if by==0 and src==0 then return end
        -- A guard that takes the whole blow by itself (the rock wall) leaves the stones alone.
        if u(b+0x38)==5 and d(a+0x15a30)~=0 and (d(a+0x15b00)==0 or d(a+0x15a48)==3) and u(a+0x15a34)>=1000 then return end
        ctx.blocked,ctx.ret=true,0
        m.write_u16(a+0x26e,T.mercy)
        -- The nearest stone meets it on the side it came from.
        local from=src~=0 and src or by
        local fb=d(from+0x40)
        local side=u(b+44)==3 and -1 or 1
        if fb~=0 then side=i(fb+4)+i(fb+12)/2<i(b+4)+i(b+12)/2 and -1 or 1 end
        local X,Y=27*side,-28
        local best,far
        for n,g in ipairs(stones) do
            local x,y=spot(g,g.t)
            local q=(x-X)^2+(y-Y)^2
            if not far or q<far then best,far=n,q end
        end
        local g=table.remove(stones,best)
        local x0,y0=spot(g,g.t)
        local x,y=feet(b)
        event({hit=true,k=g.k,x0=x0,y0=y0,x=X,y=Y},x,y)
        G.stats.broken=G.stats.broken+1
        mod.log('Gem broken',g.k,#stones)
        cue('break')
        if #stones==0 then owner=nil end
    end}))

    ------------------------------------------------------------------ time
    local function step()
        if #events>0 then
            local keep={}
            for _,q in ipairs(events) do if tick-q.at<art.LAST then keep[#keep+1]=q end end
            events=keep
        end
        -- Whatever ended the chant (cancel, a blow, a fall), the stones go with it.
        local c=chant
        if c and tick-c.seen>2 then
            if not same(c) then chant=nil
            elseif d(c.b+96)~=c.serial or u(c.b+72)~=rockfall.id then drop() end
        end
        if not owner then return end
        if not same(owner) then stones,owner={},nil mod.log('Gems end','map') return end
        local st=d(owner.a+0x760)
        if st==0 or i(st+0x54)<=0 then fall('down') return end
        for _,g in ipairs(stones) do g.t=g.t+1 g.ph=g.ph+TAU/T.turn end
        -- The ring closes up where a stone is missing.
        local n=#stones
        if n>1 then
            local o={}
            for k,g in ipairs(stones) do o[k]=g end
            table.sort(o,function(p,q) return p.ph%TAU<q.ph%TAU end)
            local gap={}
            for k,g in ipairs(o) do gap[k]=(o[k%n+1].ph-g.ph)%TAU end
            for k,g in ipairs(o) do g.ph=g.ph+(gap[k]-gap[(k-2)%n+1])*.02 end
        end
    end
    local function guarded(fn,...)
        local ok,err=pcall(fn,...)
        if not ok then mod.log('Gems error',err) G.clear() end
    end
    assert(game.script.on_tick(function()
        tick=tick+1
        if chant or owner or #events>0 then guarded(step) end
    end))

    ------------------------------------------------------------------ spell
    -- GBK 五光十色
    local s={zh=string.char(206,229,185,226,202,174,201,171),en='Seven Gems',duration=1,id=rockfall.id,hudId=rockfall.id+8,
        cost=T.base+1,rate=floor(1000/T.charge),T=T,gems=G}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.record[0x2d4/4],s.record[0x2d8/4]=s.cost,s.rate
    s.record[0xac/4]=0x10000+136 -- extra cell of the private HUD sheet
    -- The game adds a whole number per tick: 5, 5, 6 make 3 seconds.
    function s.pace(age)
        local per=1000/T.charge
        return floor((age+1)*per)-floor(age*per)
    end
    function s.ready()
        if not chant and #stones>=T.most then return false,'all seven are out' end
        return true
    end
    function s.deny() cue('deny') end
    -- Called on every tick of the chant, before the game's own stage machine.
    -- That machine reads the price from the record when the key is let go.
    function s.hold(a,b,record)
        local serial0=d(b+96)
        if not chant or chant.a~=a or chant.b~=b or chant.serial~=serial0 then
            if chant then drop() end
            local area,room,grid=place()
            local out,left={},{}
            for _,g in ipairs(stones) do out[g.k]=true end
            for k=1,T.most do if not out[k] then left[#left+1]=k end end
            chant={a=a,b=b,serial=serial0,area=area,room=room,grid=grid,colours=left,n=0,t=0,held=true}
        end
        local c=chant
        c.seen=tick
        local phase=u(b+88)
        c.held=phase<4
        if phase==2 or phase==3 then
            if c.t==0 then cue('charge') end
            c.t=c.t+1
            local want=u(b+102)>=1000 and 1+floor(max(0,c.t-T.charge)/T.every) or 0
            if want>c.n and c.n<#c.colours then
                -- No further than her MP goes.
                if T.base+c.n+1<=i(d(a+0x760)+0x5c) then
                    c.n=c.n+1
                    c[c.n]=tick
                    G.stats.born=G.stats.born+1
                    cue('gem'..c.colours[c.n])
                else c.poor=true end
            end
        end
        m.write_u32(record+0x2d4,T.base+max(1,c.n))
    end
    function s.aim() end
    function s.step() end
    function s.draw() end
    function s.launch(e)
        local c=chant
        chant=nil
        if not c or c.n==0 then mod.log('Gems','nothing to release') return end
        if owner and (owner.a~=e.a or owner.b~=e.b) then stones={} end
        owner={a=e.a,b=e.b,area=e.area,room=e.room,grid=e.grid}
        local first=#stones==0
        for k=1,c.n do
            local ph
            if first then ph=(k-1)*TAU/c.n
            else
                -- Into the widest gap.
                local wide=-1
                for _,p in ipairs(stones) do
                    local near=TAU
                    for _,q in ipairs(stones) do if q~=p then near=min(near,(q.ph-p.ph)%TAU) end end
                    if near>wide then wide,ph=near,p.ph+near/2 end
                end
            end
            -- wind: how far round she it travels on its way in, fixed once.
            local g={k=c.colours[k],ph=ph,t=0,order=k-1}
            local x,y=round1(ph+52*TAU/T.turn)
            local ax,ay=on(g.k)
            local dd=math.atan2(y+36,x)-math.atan2(ay+36,ax)
            g.wind=dd+TAU*floor((3.6-dd)/TAU+.5)
            stones[#stones+1]=g
        end
        G.stats.cast=G.stats.cast+1
        cue('cast')
        mod.log('Gems out',c.n,#stones)
    end

    ------------------------------------------------------------------ picture
    local event_=game.map.event or function() return false end
    local function smooth(v) v=min(1,max(0,v)) return v*v*(3-2*v) end
    local ink,dot=art.ink,art.dot
    local function one(g,x,y,shade)
        -- A short tail of its own colour.
        for j=g.t<56 and 1 or 2,g.t<56 and 6 or 4 do
            local X,Y=spot(g,g.t-j*(g.t<56 and 2.3 or 2.2))
            local n=g.t<56 and j or j-1
            dot(X,Y,ink(g.k,n<3 and 6 or 5),.75-.11*n)
            if n<3 then dot(X,Y+1,ink(g.k,5),.5) end
        end
        art.stone(g.k,x,y,floor(g.t/11)+g.k*5,shade,g.t>=g.order*3 and g.t<g.order*3+11 and .5 or 0)
    end
    local shown={}
    function G.draw(a,w,rl,look)
        local mine=owner and owner.a==a
        local c=chant and chant.a==a and chant or nil
        if not mine and not c and #events==0 then return end
        if rl==0 or d(rl+20)~=0 or u(rl+44)~=0 or d(w.world+0x3760)~=0 or event_() then return end
        -- The F1 menu lies under this layer: stay out of its way.
        if d(rl+0x20)==1 then return end
        local cam=game.camera.get()
        local b=d(a+0x40)
        if not cam or b==0 then return end
        local left,top=floor(cam.left/100),floor(cam.top/100)
        if mine or c then
            local fx,fy=feet(b)
            local dir=u(b+44)==3 and -1 or 1
            -- Repaint for a new tick or a new figure only.
            if shown.tick~=tick or shown.frame~=look.frame or shown.mask~=look.mask or shown.dir~=dir or shown.n~=#stones or shown.c~=c then
                shown.tick,shown.frame,shown.mask,shown.dir,shown.n,shown.c=tick,look.frame,look.mask,dir,#stones,c
                art.open()
                local front={}
                for _,g in ipairs(stones) do
                    local x,y,z=spot(g,g.t)
                    if z<0 then one(g,x,y,true) else front[#front+1]={g,x,y} end
                end
                if #front<#stones then art.behind(look.mask,look.frame) end
                if c then
                    for n=1,c.n do
                        local k,e=c.colours[n],tick-c[n]
                        local x,y=on(k)
                        if e<4 then art.star(floor(x),floor(y),4+e*2,ink(k,6)) end
                        art.stone(k,x,y+(e>20 and floor(sin((tick+k*17)*.05)+.5) or 0),0,e>16,.9-e/12)
                        if e>=4 and e<8 then art.star(floor(x),floor(y),14-e,ink(k,8)) end
                    end
                    -- The next one: a spark leaves the book and draws a bow up to its place.
                    local e=c.t-T.charge-c.n*T.every
                    if c.held and c.n<#c.colours and not c.poor and e>=-T.spark and e<0 then
                        local k=c.colours[c.n+1]
                        local ax,ay=on(k)
                        local sx,sy=17*dir,-33
                        local mx,my=(sx+ax)/2+(ay-sy)*.25,(sy+ay)/2-math.abs(ax-sx)*.18-8
                        for j=6,0,-1 do
                            local f=(e+T.spark-j*1.3)/T.spark
                            if f>=0 then
                                f=smooth(f)
                                local X=(1-f)^2*sx+2*f*(1-f)*mx+f*f*ax
                                local Y=(1-f)^2*sy+2*f*(1-f)*my+f*f*ay
                                local col=ink(k,j<2 and 8 or j<4 and 6 or 5)
                                dot(X,Y,col,1-.12*j)
                                if j==0 then dot(X+1,Y,col) dot(X,Y+1,col) dot(X+1,Y+1,col) end
                            end
                        end
                    end
                end
                for _,p in ipairs(front) do one(p[1],p[2],p[3],false) end
            end
            art.show(fx-left,fy-top)
        end
        for n,q in ipairs(events) do art.event(n,q,tick-q.at,q.X-left,q.Y-top) end
        G.stats.frames=(G.stats.frames or 0)+1
    end
    mod.log('Gems ready')
    return s
end
