-- 有顶天变. Louise's last skill: for thirty seconds the sky turns scarlet and
-- swords of rock rain over everything in view. One great sword ends it.
-- The rules live here, the picture in uchoten_art.lua and LouiseSky.dll.
return function(mod,rockfall)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    -- Inside the game's own tick the loader's reads cost several microseconds each.
    -- These look straight at the memory: only for the tables of the loaded map,
    -- behind pointers checked against 0. Everything else keeps the careful ones.
    local P16,P32,PI,P8=ffi.typeof('const uint16_t*'),ffi.typeof('const uint32_t*'),ffi.typeof('const int32_t*'),ffi.typeof('const uint8_t*')
    local cast=ffi.cast
    local function U16(a) return cast(P16,a)[0] end
    local function U32(a) return cast(P32,a)[0] end
    local function I32(a) return cast(PI,a)[0] end
    local function U8(a) return cast(P8,a)[0] end
    local floor,min,max,abs,sin,cos,rad=math.floor,math.min,math.max,math.abs,math.sin,math.cos,math.rad

    -- Tuning. Ticks are 16 ms, lengths are pixels.
    -- Damage = mult/1000 x (base + half her spirit), less a quarter of the foe's resistance.
    local T={
        cost=45,              -- MP. The dearest original spell takes 22
        rate=20,              -- 50 charge ticks, excluding the opening and release
        first=70,             -- the sky opens before the first sword lands
        life=1875,            -- 30 s of rain
        every=6.9,            -- mean ticks between swords, about nine a second
        aimed=.2,             -- this share falls near a foe, the rest anywhere in view
        scatter=50,           -- and lands within this distance of it
        base=30,mult=1000,    -- one sword
        again=52,             -- the same foe is not hit again within 0.8 s
        lastBase=250,lastMult=1400,lastHalf=130,lastHigh=220, -- the great sword
        rain=70,              -- far silhouettes, picture only
        calm=30,              -- blades wait this long after a conversation ends
    }
    local U={T=T,stats={}}
    local cue=assert(loadfile(mod.dir..'uchoten_audio.lua'))()(mod)
    local art=assert(loadfile(mod.dir..'uchoten_art.lua'))()(mod)
    local live
    local pending
    local swords={}

    -- Private noise, so that the game's own dice never notice.
    local seed=20951
    local function rnd() seed=(seed*16807)%2147483647 return seed/2147483647 end
    local function pick(t) return t[1+floor(rnd()*#t)] end

    local function row(base,mult)
        local r=ffi.new('uint32_t[192]')
        ffi.copy(r,rockfall.record,0x300)
        r[0x2c8/4],r[0x2c4/4]=base,mult
        return r,tonumber(ffi.cast('uintptr_t',ffi.cast('void*',r)))
    end
    local swordRow,swordAt=row(T.base,T.mult)
    local lastRow,lastAt=row(T.lastBase,T.lastMult)
    U.rows={swordRow,lastRow}

    ------------------------------------------------------------------ place
    local function place()
        local w,map=game.roster.world(),game.map.get()
        if not w or w.room==0 or not map then return end
        local grid=d(w.world+0x1048)
        if grid~=0 then return map.area,w.room,grid,w.world end
    end
    local function intact(q)
        local area,room,grid,world=place()
        if area~=q.area or room~=q.room or grid~=q.grid then return false,'map' end
        local a=q.a
        if d(a+0x1d0)~=1 or d(a+0x1d8)~=q.handle or d(a+0x40)~=q.b then return false,'gone' end
        local st=d(a+0x760)
        if st==0 or i(st+0x54)<=0 then return false,'down' end
        return true,world
    end
    local CELL=32
    local fixed={}
    for _,c in ipairs({70270,70280,70281,70282,70290,70303,70352,70355,70367,70380}) do fixed[c]=true end
    -- Every opening between a ceiling and a floor in this column of the view.
    local function gaps(q,world,x,y0,y1)
        local g=q.grid
        local cols,rows=min(512,U32(g+0x2c1030)),min(128,U32(g+0x2c1034))
        local list={}
        if x<0 or x>=cols*CELL then return list end
        local roof,open=y0,false
        local c=floor(x/CELL)
        for r=max(0,floor(y0/CELL)),min(rows-1,floor(y1/CELL)) do
            local at=g+0x140030+(c*128+r)*16
            local k=U16(at)
            if k==1 or k==10 then
                local ref=U32(at+8)
                local h=ref==0 and 33 or U8(ref+x%CELL)
                if open and h>1 then list[#list+1]={top=roof,y=r*CELL+33-h} end
                if k==10 then open=false end
            elseif not open then open,roof=true,max(y0,r*CELL) end
        end
        if open then list[#list+1]={top=roof,y=y1+40,pit=true} end
        -- Wooden bridges and shelves that never move.
        local things=U32(world+0x3790)
        if things~=0 and U32(things+4)~=0 then for k=0,U16(things+8)-1 do
            local e=U32(U32(things+4)+k*4)
            if e~=0 and U32(e+0x104)==3 and fixed[U32(e+0x1d4)] and U32(e+0x40)~=0 then
                local b=U32(e+0x40)
                local top=floor((I32(b+8)+I32(b+20))/100)
                if U8(b)~=0 and U8(b+0x7c)==0 and x*100>=I32(b+4) and x*100<I32(b+4)+I32(b+12) then
                    for _,s in ipairs(list) do if s.top<top-40 and s.y>top then s.y,s.pit=top,nil end end
                end
            end
        end end
        for k=#list,1,-1 do if list[k].y-list[k].top<56 then table.remove(list,k) end end
        return list
    end
    local function foes(world)
        local list={}
        for k=0,31 do
            local p=U32(world+0x1160+4*k)
            if p~=0 and U32(p+0x1d0)==1 and U32(p+0x1dc)==2 then
                local b,st=U32(p+0x40),U32(p+0x760)
                if b~=0 and U8(b)==1 and st~=0 and I32(st+0x54)>0 then
                    local x,y,w,h=I32(b+4)/100,I32(b+8)/100,I32(b+12)/100,I32(b+16)/100
                    list[#list+1]={a=p,b=b,x=x,y=y,w=w,h=h,cx=x+w/2,feet=y+h}
                end
            end
        end
        return list
    end
    local function talking() return game.map.event~=nil and game.map.event() and true or false end
    -- A scene may put its people away and bring them back as new actors.
    local function adopt(q,world)
        for k=0,31 do
            local p=d(world+0x1160+4*k)
            if p~=0 and d(p+0x1d0)==1 and d(p+0x1d8)==q.handle and d(p+0x40)~=0 then
                q.a,q.b,q.hit=p,d(p+0x40),{}
                return true
            end
        end
    end
    -- The back-most character: whatever is painted before it is scenery.
    local function split(world)
        local k=27
        for n=0,31 do
            local p=U32(world+0x1160+4*n)
            if p~=0 and U32(p+0x1d0)~=0 then
                local z=U16(p+0xfc)
                if z>0 then k=min(k,z) end
            end
        end
        return k
    end

    ------------------------------------------------------------------ blows
    -- The game's own resolver rolls damage, resistance, knock-back and credit.
    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    local SWORD,LAST=0x5A0D0001,0x5A0D0002
    -- mode 8 pushes away from the middle of the box, 9 also throws upward.
    local function strike(q,list,x,y,w,h,address,id,mode)
        if q.talk then return 0 end
        local count=0
        for _,v in ipairs(list) do
            if v.x<x+w and v.x+v.w>x and v.y<y+h and v.feet>y
                and (id==LAST or q.t-(q.hit[v.a] or -999)>=T.again) and U16(v.a+0x26e)==0 and U8(v.b+0x7d)==0 then
                count=count+1
                v.due=true
            end
        end
        -- Never ask with nobody there: an empty box would press switches.
        if count==0 then return 0 end
        local b=q.b
        local used,landed,flag,mine=u(b+0x80),u(b+0x5a),byte(b+0x7f),d(b+0x60)
        if used>=8 then return 0 end
        local X,Y,W,H=floor(x*100),floor(y*100),floor(w*100),floor(h*100)
        local dx=u(b+44)==3 and i(b+4)-X or X-i(b+4)-i(b+12)+W
        local dy=Y-i(b+8)
        -- The rain has its own blow number: her own attacks stay independent.
        m.write_u32(b+0x60,id)
        local done=0
        for _=1,min(count,8) do
            m.write_u16(b+0x80,used)
            if hit(q.a,1,b,dx,dy,W,H,mode,0,address,1000,2)==0 then break end
            done=done+1
        end
        m.write_u32(b+0x60,mine)
        m.write_u16(b+0x80,used) m.write_u16(b+0x5a,landed) m.write_u8(b+0x7f,flag)
        for _,v in ipairs(list) do
            if v.due then
                v.due=nil
                if u(v.a+0x26e)~=0 then
                    q.hit[v.a]=q.t
                    U.stats.hits=(U.stats.hits or 0)+1
                    if U.on_hit then U.on_hit(v,id) end
                end
            end
        end
        return done
    end

    ------------------------------------------------------------------ rain
    local kinds=art.frames.swords
    local per=art.frames.per
    local GIANT=#kinds
    local function add(q,world,x,view,gap,size,k)
        local f=kinds[k]
        local s={x=x,y=gap.y,top=gap.top>view.y0 and gap.top or nil,pit=gap.pit,f=f.f,L=f.L,hw=f.hw,deg=f.deg,parts=f.parts,
            size=size,seed=floor(rnd()*9000),v=size==4 and 12 or 9.5+2.5*rnd(),
            stay=size==4 and 58 or 26+floor(26*rnd())}
        s.t=q.t+math.ceil((gap.y-gap.top+10)/(cos(rad(s.deg))*s.v))
        swords[#swords+1]=s
        return s
    end
    local function look()
        local cam=game.camera.get()
        if not cam then return end
        local x0,y0=floor(cam.left/100),floor(cam.top/100)
        return {x0=x0,y0=y0,x1=x0+floor(cam.width/100),y1=y0+floor(cam.height/100)}
    end
    local function drop(q,world,list,view)
        local x,gap
        local near={}
        for _,v in ipairs(list) do if v.cx>view.x0 and v.cx<view.x1 and v.feet>view.y0 and v.y<view.y1 then near[#near+1]=v end end
        if #near>0 and rnd()<T.aimed then
            local v=pick(near)
            x=floor(v.cx+(rnd()*2-1)*T.scatter)
            for _,s in ipairs(gaps(q,world,x,view.y0,view.y1)) do
                if s.top<v.feet and s.y>=v.feet-24 and (not gap or s.y<gap.y) then gap=s end
            end
        end
        if not gap then
            for _=1,9 do
                x=floor(view.x0-10+rnd()*(view.x1-view.x0+20))
                if abs(x-(q.lastX or -9999))>90 then break end
            end
            local all=gaps(q,world,x,view.y0,view.y1)
            if #all>0 then gap=pick(all) end
        end
        if not gap then return end
        q.lastX=x
        local r=rnd()*11.6
        local size=r<5 and 1 or r<10 and 2 or 3
        if gap.y-gap.top<120 then size=1 end
        add(q,world,x,view,gap,size,(size-1)*per+1+floor(rnd()*per))
        U.stats.swords=(U.stats.swords or 0)+1
    end
    local function finale(q,world,list,view)
        -- Where it reaches the most foes, or a little in front of Louise.
        local x,best=nil,0
        for _,v in ipairs(list) do
            if v.cx>view.x0 and v.cx<view.x1 and v.feet>view.y0 and v.y<view.y1 then
                local n=0
                for _,o in ipairs(list) do if abs(o.cx-v.cx)<T.lastHalf*.8 and abs(o.feet-v.feet)<150 then n=n+1 end end
                if n>best then x,best=v.cx,n q.aim=v end
            end
        end
        local b=q.b
        local feet=(i(b+8)+i(b+16))/100
        if x then feet=q.aim.feet else x=(i(b+4)+i(b+12)/2)/100+(u(b+44)==3 and -150 or 150) end
        x=floor(max(view.x0+30,min(view.x1-30,x)))
        local gap
        for _,s in ipairs(gaps(q,world,x,view.y0,view.y1)) do
            if s.top<feet and s.y>=feet-24 and (not gap or s.y<gap.y) then gap=s end
        end
        gap=gap or {top=view.y0,y=floor(feet)}
        q.last=add(q,world,x,view,gap,4,GIANT)
        mod.voice.finale()
        cue('fall')
    end

    local function over(why)
        if live then
            live=nil
            swords={}
            local s=art.stats()
            mod.log('Uchoten over',why,'swords',U.stats.swords or 0,'hits',U.stats.hits or 0,'frames',s.frames,'missed',s.missed,'us',floor(s.mean),s.worst,'depth',s.depth,s.width)
            U.stats.ended=why
        end
        pending=nil
        art.hide()
    end
    function U.clear()
        -- Louise may be out of the party's sight for the length of a scene.
        if live and (live.talk or talking()) and place() then return end
        if live or pending then over('clear') end
    end
    function U.state() return live,swords end
    U.art=art

    local function start(p)
        local b=p.b
        local x,y=floor((i(b+4)+i(b+12)/2)/100),floor((i(b+8)+i(b+16))/100)
        art.reset()
        U.stats={}
        seed=(seed+os.time())%2147483646+1
        live={a=p.a,b=b,handle=d(p.a+0x1d8),area=p.area,room=p.room,grid=p.grid,x=x,y=y,t=0,open=0,hit={},next=0,rain=0,split=27,held=0,calm=0}
        swords={}
        local _,_,_,world=place()
        local view=look()
        live.roof=view and view.y0 or 0
        if world and view then for _,s in ipairs(gaps(live,world,x,view.y0,view.y1)) do if s.y>=y-24 then live.roof=s.top break end end end
        cue('open')
        mod.log('Uchoten opens',p.area,x,y)
    end
    local function tick()
        if pending then
            local p=pending
            pending=nil
            local area,room,grid=place()
            if area==p.area and room==p.room and grid==p.grid then start(p) end
        end
        local q=live
        if not q then return end
        -- While someone speaks the sky stays and the thirty seconds wait. Blades
        -- already in the air come down harmless, no new ones follow.
        if talking() then
            if not q.talk then mod.log('Uchoten waits',q.t) end
            q.talk,q.calm=true,T.calm
        elseif q.talk then
            q.calm=q.calm-1
            if q.calm<=0 then q.talk=nil mod.log('Uchoten goes on',q.t,'held',q.held) end
        end
        local fine,world=intact(q)
        if not fine and world=='gone' then
            local _,_,_,here=place()
            fine=adopt(q,here)
            if fine then world=here elseif q.talk then return end
        end
        if not fine then over(world) return end
        local view=look()
        if not view then
            if not q.talk then over('view') end
            return
        end
        q.t=q.t+1
        if q.talk then q.held=q.held+1 end
        q.open=floor(q.t*9.5)
        q.rain=q.t<95 and 0 or T.rain
        q.split=split(world)
        local stop=T.first+T.life+q.held
        local list=foes(world)
        if not q.talk and q.t>=T.first-40 and q.t<stop-40 then
            q.next=q.next-1
            if q.next<=0 then
                q.next=q.next+pick({.25,.5,.8,1.1,2.1})*T.every*1.053
                drop(q,world,list,view)
            end
        end
        if not q.talk and not q.last and q.t>=stop then finale(q,world,list,view) end
        local keep={}
        for _,s in ipairs(swords) do
            -- The great sword hangs in the air until the last word is said.
            if q.talk and s==q.last and q.t<=s.t then s.t=s.t+1 end
            local e=q.t-s.t
            local a=rad(s.deg)
            if s.size==4 then
                if e==0 then
                    strike(q,list,s.x-T.lastHalf,s.y-T.lastHigh,2*T.lastHalf,T.lastHigh+16,lastAt,LAST,9)
                    cue('crash')
                    q.fade=q.t+72
                end
            else
                local wide=({26,34,46})[s.size]
                if e<0 then
                    local far=-e*s.v
                    local tx,ty=s.x-sin(a)*far,s.y-cos(a)*far
                    if ty>(s.top or -1e6) and ty>view.y0
                        and strike(q,list,tx-wide/2,ty-s.v-18,wide,s.v+22,swordAt,SWORD,8)>0 then cue('hit') end
                elseif e==0 and not s.pit then
                    if strike(q,list,s.x-wide,s.y-44,2*wide,52,swordAt,SWORD,8)>0 then cue('hit') end
                    if s.x>view.x0-20 and s.x<view.x1+20 then cue('land',s.size) end
                end
            end
            if e<s.stay+5+art.gone and not (s.pit and e>0) then keep[#keep+1]=s end
        end
        swords=keep
        if q.fade and q.t>=q.fade then
            if not q.close then cue('fade') end
            q.close=1400-(q.t-q.fade)*20
            q.rain=0
            if q.close<=0 then over('time') return end
        end
        if not art.show(q,swords) and not q.dark then q.dark=true end
    end
    local function step()
        local ok,err=pcall(tick)
        if not ok then
            mod.log('Uchoten error',err)
            pcall(over,'error')
            live,pending=nil,nil
        end
    end
    local beat,seen,last,idle=0,0,0,0
    assert(game.script.on_tick(function()
        beat=beat+1
        if live or pending then step() end
    end))
    -- The game stops ticking for a conversation. Keep the sky and the blades
    -- moving at the same pace; tick() knows that nothing may be hurt meanwhile.
    function U.frame()
        if not live and not pending then return end
        if live then
            local area,room,grid=place()
            if area~=live.area or room~=live.room or grid~=live.grid then over('map') return end
        end
        local now=os.clock()
        local dt=min(.1,max(0,now-last))
        last=now
        if beat~=seen or not talking() then seen,idle=beat,0 return end
        idle=idle+dt
        while idle>=.016 and (live or pending) do idle=idle-.016 step() end
    end

    ------------------------------------------------------------------ spell
    -- GBK 有顶天变
    local s={zh=string.char(211,208,182,165,204,236,177,228),en='Uchoten',duration=1,id=rockfall.id,hudId=rockfall.id+5,
        cost=T.cost,rate=T.rate,T=T,uchoten=U}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.record[0x2d4/4],s.record[0x2d8/4]=T.cost,T.rate
    s.record[0xac/4]=0x10000+133 -- extra cell of the private HUD sheet
    function s.ready()
        if live then return false,'already open' end
        if not place() then return false,'map' end
        return true
    end
    function s.deny() cue('deny') end
    function s.aim() end
    function s.step() end
    function s.draw() end
    function s.launch(e)
        if not live then pending={a=e.a,b=e.b,area=e.area,room=e.room,grid=e.grid} end
    end
    return s
end
