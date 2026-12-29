-- 土崩瓦解. Louise drives her strength into the ground: three waves of rock burst
-- out to both sides, throw up every foe who stands there, and fall apart again.
-- The rules live here, the picture in quake_art.lua and LouiseStone.dll.
return function(mod,rockfall,terrain)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    local floor,min,max,abs=math.floor,math.min,math.max,math.abs

    -- Tuning. Ticks are 16 ms, lengths are pixels.
    -- Damage = mult/1000 x (base + half her spirit), less a quarter of the foe's resistance.
    local T={
        cost=6,               -- MP
        rate=25,              -- 40 charge ticks, excluding the opening and release
        base=60,mult=1300,    -- one blow for each foe
        waves={               -- tick, how far it reaches to each side, camera shake
            {at=4,reach=46,shake=1},
            {at=11,reach=82,shake=1.6},
            {at=20,reach=150,shake=2.6},
        },
        last=34,              -- nobody is hit after this tick
        high=40,              -- feet further above the floor than this are out of reach
        shakeX=62,shakeY=94,shakeFor=26, -- 62 is about one pixel
        fall=78,              -- the first rock comes apart
    }
    local WIDE=300            -- the floor is measured this far for dust and stones
    local U={T=T,stats={}}
    local cue=assert(loadfile(mod.dir..'quake_audio.lua'))()(mod)
    local art=assert(loadfile(mod.dir..'quake_art.lua'))()(mod)
    U.art,U.attach=art,art.attach
    local live,pending={},{}

    local row=ffi.new('uint32_t[192]')
    ffi.copy(row,rockfall.record,0x300)
    row[0x2c8/4],row[0x2c4/4]=T.base,T.mult
    local rowAt=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',row)))
    U.row=row

    ------------------------------------------------------------------ place
    local place=terrain.place
    local function here(q)
        local area,room,grid,world=place()
        return area==q.area and room==q.room and grid==q.grid,world
    end
    -- Her actor must still be there, alive, to land a blow.
    local function able(q)
        local a=q.a
        if d(a+0x1d0)~=1 or d(a+0x1d8)~=q.handle or d(a+0x40)~=q.b then return false end
        local st=d(a+0x760)
        return st~=0 and i(st+0x54)>0
    end
    -- The floor on one side, column by column, up to a wall or a ledge.
    local function measure(o,dir,edge)
        local s={y={[0]=o.y},reach=0,wall=false}
        for k=1,WIDE do
            local top=terrain.step(o.grid,o.planks,o.x+dir*(k-1),s.y[k-1],dir,edge)
            if not top then s.wall=top==nil break end
            s.y[k],s.reach=top,k
        end
        return s
    end
    -- The back-most character: the rocks go right behind.
    local function split(world)
        local k=27
        for n=0,31 do
            local p=d(world+0x1160+4*n)
            if p~=0 and d(p+0x1d0)~=0 then
                local z=u(p+0xfc)
                if z>0 then k=min(k,z) end
            end
        end
        return k
    end

    ------------------------------------------------------------------ shake
    -- The camera's own earthquake block, once for x and once for y:
    -- on, length, ticks so far, phase, offset, strength. The game steps it, fades
    -- it over its last 20 ticks, keeps it inside the map and switches it off.
    local AXES={{0x24,T.shakeX},{0x3c,T.shakeY}}
    local shaking
    local look=game.camera.get
    local function shake(power)
        local cam=look()
        if not cam then return end
        local v=cam.view
        -- An earthquake of the story has the camera to itself.
        if not shaking and (d(v+0x24)~=0 or d(v+0x3c)~=0) then return end
        for _,x in ipairs(AXES) do
            local at=v+x[1]
            m.write_u32(at+4,T.shakeFor)
            m.write_u32(at+8,0)
            m.write_u32(at+20,floor(x[2]*power))
            m.write_u32(at,1)
        end
        shaking=v
    end
    local function still()
        local v=shaking
        shaking=nil
        local cam=v and look()
        if not cam or cam.view~=v then return end
        for _,x in ipairs(AXES) do m.write_u32(v+x[1],0) m.write_u32(v+x[1]+16,0) end
    end
    -- What Louise's other effects paint over the picture has to move along with it.
    game.camera.get=function()
        local cam=look()
        if cam and shaking==cam.view then
            cam.left,cam.top=cam.left+i(shaking+0x34),cam.top+i(shaking+0x4c)
        end
        return cam
    end

    -- 叠峰 shakes the same camera.
    U.camera={shake=shake,still=still}
    function U.camera.settle()
        if shaking and d(shaking+0x24)==0 and d(shaking+0x3c)==0 then shaking=nil end
    end

    ------------------------------------------------------------------ blows
    -- The game's own resolver rolls damage, resistance, stagger and credit.
    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    local BLOW=0x5A0D0004
    local function strike(q,list,reach)
        local count,top,low=0,1e9,-1e9
        for _,v in ipairs(list) do
            local side=v.cx<q.x and q.left or q.right
            local near=max(0,abs(v.cx-q.x)-v.w/2)
            if near<=min(reach,side.reach) and not q.hit[v.a] and u(v.a+0x26e)==0 and byte(v.b+0x7d)==0 then
                local y=side.y[min(side.reach,floor(abs(v.cx-q.x)))]
                if v.feet>=y-T.high and v.feet<=y+16 then
                    count,v.due=count+1,true
                    top,low=min(top,v.y),max(low,v.feet)
                end
            end
        end
        -- Never ask with nobody there: an empty box would press switches.
        if count==0 then return 0 end
        local b=q.b
        local used,landed,flag,mine=u(b+0x80),u(b+0x5a),byte(b+0x7f),d(b+0x60)
        if used>=8 then return 0 end
        -- The box takes whoever stands in it. Those it must not touch sit out.
        local out={}
        for _,v in ipairs(list) do
            if not v.due and byte(v.b+0x7d)==0 then out[#out+1]=v.b m.write_u8(v.b+0x7d,1) end
        end
        local X,Y,W,H=(q.x-reach)*100,floor(top*100),2*reach*100,floor((low-top)*100)
        local dx=u(b+44)==3 and i(b+4)-X or X-i(b+4)-i(b+12)+W
        m.write_u32(b+0x60,BLOW)
        for _=1,min(count,8) do
            m.write_u16(b+0x80,used)
            -- mode 9: away from the middle of the box, and up
            if hit(q.a,1,b,dx,Y-i(b+8),W,H,9,0,rowAt,1000,2)==0 then break end
        end
        m.write_u32(b+0x60,mine)
        m.write_u16(b+0x80,used) m.write_u16(b+0x5a,landed) m.write_u8(b+0x7f,flag)
        for _,at in ipairs(out) do m.write_u8(at+0x7d,0) end
        local done=0
        for _,v in ipairs(list) do
            if v.due and u(v.a+0x26e)~=0 then
                q.hit[v.a]=q.t
                done=done+1
                q.stats.hits=(q.stats.hits or 0)+1
                if U.on_hit then U.on_hit(v,q) end
            end
        end
        return done
    end

    ------------------------------------------------------------------ life
    local function over(q,why)
        for k,o in ipairs(live) do if o==q then table.remove(live,k) break end end
        q.stats.ended=why
        local s=art.stats()
        mod.log('Quake over',why,'t',q.t,'hits',q.stats.hits or 0,'frames',s.frames,'missed',s.missed,'us',floor(s.mean),s.worst,'depth',s.depth)
        if not live[1] then still() art.hide() end
    end
    local function talking() return game.map.event~=nil and game.map.event() and true or false end
    function U.clear()
        -- Louise may be out of the party's sight for the length of a scene.
        if live[1] and talking() and here(live[1]) then return end
        while live[1] do over(live[1],'clear') end
        pending={}
    end
    function U.state() return live[#live] end
    local function start(p)
        U.stats={left=p.left.reach,right=p.right.reach}
        if not live[1] then art.reset() end
        live[#live+1]={a=p.a,b=p.b,handle=d(p.a+0x1d8),area=p.area,room=p.room,grid=p.grid,x=p.x,left=p.left,right=p.right,t=-1,hit={},stats=U.stats}
        mod.log('Quake',p.area,p.x,p.y,'left',p.left.reach,p.left.wall,'right',p.right.reach,p.right.wall)
    end
    local function advance(q,list)
        q.t=q.t+1
        local reach
        for n,w in ipairs(T.waves) do
            if q.t>=w.at then reach=w.reach end
            if q.t==w.at then shake(w.shake) cue('wave',n) end
        end
        if q.t==T.fall then cue('fall') end
        if reach and q.t<=T.last and able(q) and strike(q,list,reach)>0 then cue('hit') end
        if q.t>=art.ticks-1 then over(q,'time') end
    end
    local function tick()
        local new=pending
        pending={}
        for _,p in ipairs(new) do if here(p) then start(p) end end
        for k=#live,1,-1 do if not here(live[k]) then over(live[k],'map') end end
        if not live[1] then return end
        local _,_,_,world=place()
        local list=live[#live].t<=T.last and terrain.foes(world) or {}
        for k=#live,1,-1 do advance(live[k],list) end
        if shaking and d(shaking+0x24)==0 and d(shaking+0x3c)==0 then shaking=nil end
        if live[1] then art.show(live,split(world)) end
    end
    assert(game.script.on_tick(function()
        if not live[1] and not pending[1] then return end
        local ok,err=pcall(tick)
        if not ok then
            mod.log('Quake error',err)
            live,pending={},{}
            pcall(still)
            pcall(art.hide)
        end
    end))
    -- The game stops ticking for a conversation or a menu: the rocks wait as they
    -- are. A change of map is noticed here, before anything is painted.
    function U.frame()
        if not live[1] then return end
        if not here(live[1]) then while live[1] do over(live[1],'map') end
        elseif shaking and talking() then still() end
    end

    ------------------------------------------------------------------ spell
    -- GBK 土崩瓦解
    local s={zh=string.char(205,193,177,192,205,223,189,226),en='Earthshatter',duration=1,id=rockfall.id,hudId=rockfall.id+9,
        cost=T.cost,rate=T.rate,T=T,quake=U}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.record[0x2d4/4],s.record[0x2d8/4]=T.cost,T.rate
    s.record[0xac/4]=0x10000+137 -- extra cell of the private HUD sheet
    function s.ready(a,b)
        local o,why=terrain.footing(b)
        return o~=nil,why
    end
    function s.deny() cue('deny') end
    function s.aim() end
    function s.step() end
    function s.draw() end
    function s.launch(e)
        local o=terrain.footing(e.b) or terrain.last()
        if not o then return end
        local edge=terrain.bounds(o.grid)
        pending[#pending+1]={a=e.a,b=e.b,area=o.area,room=o.room,grid=o.grid,x=o.x,y=o.y,left=measure(o,-1,edge),right=measure(o,1,edge)}
    end
    return s
end
