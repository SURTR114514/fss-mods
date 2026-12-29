-- 叠峰. Louise flicks the ground up: five stone columns stab out in front of her,
-- one after another, leaning forward and each taller than the last, and toss up
-- whoever stands there. 叠峰Ⅱ sends up seven, higher and farther. The rules live here, the picture in peaks_art.lua.
return function(mod,rockfall,terrain,camera,level)
    level=level or 1
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    local floor,min,max,abs=math.floor,math.min,math.max,math.abs

    -- Tuning. Ticks are 16 ms, lengths are pixels.
    -- Damage = mult/1000 x (base + half her spirit), less a quarter of the foe's resistance.
    local T={
        cost=5,               -- MP
        rate=18,              -- charge per tick out of 1000, about 0.9 s
        base=60,mult=1300,    -- one blow for each foe
        -- Each column: tick it lands its blow, the stretch of ground it covers, how
        -- high it reaches, how much harder than usual it throws, camera shake.
        columns={
            {at=6,from=14,to=60,high=32,lift=1,shake=.5},
            {at=14,from=60,to=100,high=40,lift=1.08,shake=.6},
            {at=21,from=100,to=142,high=54,lift=1.16,shake=.7},
            {at=27,from=142,to=188,high=60,lift=1.24,shake=.8},
            {at=33,from=188,to=240,high=92,lift=1.33,shake=2},
        },
        window=6,             -- ticks a column can still land its blow
        room=48,              -- with less ground than this ahead, all move back
        fall=78,              -- the first column comes apart
    }
    if level==2 then
        T.cost,T.base,T.fall=8,110,78
        T.columns={
            {at=6,from=14,to=54,high=34,lift=1,shake=.5},
            {at=13,from=54,to=91,high=44,lift=1.08,shake=.6},
            {at=19,from=91,to=130,high=58,lift=1.16,shake=.7},
            {at=25,from=130,to=171,high=58,lift=1.24,shake=.8},
            {at=30,from=171,to=218,high=70,lift=1.33,shake=1},
            {at=35,from=218,to=270,high=84,lift=1.42,shake=1.2},
            {at=41,from=270,to=325,high=124,lift=1.55,shake=3},
        }
    end
    local WIDE=level==2 and 450 or 330 -- the floor is measured this far for dust and stones
    local last=T.columns[#T.columns].at+T.window
    local U={T=T,stats={}}
    local cue=assert(loadfile(mod.dir..'peaks_audio.lua'))()(mod)
    local art=assert(loadfile(mod.dir..'peaks_art.lua'))()(mod,level)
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
    local function solid(g,x,y,edge)
        if x<0 or x>=edge then return true end
        local r=floor(y/32)
        if r<0 or r>=min(128,d(g+0x2c1034)) then return false end
        local c=g+0x140030+(floor(x/32)*128+r)*16
        if u(c)~=10 then return false end
        local ref=d(c+8)
        return ref==0 or y%32>32-byte(ref+x%32)
    end
    -- The floor on one side, column by column, up to a wall or a ledge. A wall also
    -- says where its face is and how high it goes, so nothing is painted into it.
    local function measure(o,dir,edge,wide)
        local s={y={[0]=o.y},reach=0}
        for k=1,wide do
            local top=terrain.step(o.grid,o.planks,o.x+dir*(k-1),s.y[k-1],dir,edge)
            if not top then
                if top==nil then
                    local x,y=o.x+dir*(k-1),s.y[k-1]-24
                    if not solid(o.grid,x+dir*10,y,edge) then y=y-22 end
                    local n=0
                    while n<12 and not solid(o.grid,x+dir*n,y,edge) do n=n+1 end
                    x=x+dir*n
                    local crest=y
                    while crest>y-480 and solid(o.grid,x+dir*2,crest-4,edge) do crest=crest-4 end
                    s.wall={x=x,crest=crest}
                end
                break
            end
            s.y[k],s.reach=top,k
        end
        return s
    end
    -- The back-most character: the columns go right behind.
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

    -- 岩石落 walks the same floor.
    U.measure,U.split=measure,split

    ------------------------------------------------------------------ blows
    -- The game's own resolver rolls damage, resistance, stagger and credit.
    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    local BLOW=level==2 and 0x5A0D0008 or 0x5A0D0005
    local function strike(q,list)
        local count,top,low,half=0,1e9,-1e9,0
        for _,c in ipairs(T.columns) do
            if q.t>=c.at and q.t<=c.at+T.window then
                half=max(half,c.to)
                for _,v in ipairs(list) do
                    local ahead=(v.cx-q.x)*q.dir
                    if not v.due and not q.hit[v.a] and ahead+v.w/2>c.from and ahead-v.w/2<=min(c.to,q.fore.reach)
                        and u(v.a+0x26e)==0 and byte(v.b+0x7d)==0 then
                        local y=q.fore.y[max(0,min(q.fore.reach,floor(ahead)))]
                        if v.feet>=y-c.high and v.feet<=y+16 then
                            count,v.due=count+1,c
                            top,low=min(top,v.y),max(low,v.feet)
                        end
                    end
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
        local X,Y,W,H=(q.x-half)*100,floor(top*100),2*half*100,floor((low-top)*100)
        local dx=u(b+44)==3 and i(b+4)-X or X-i(b+4)-i(b+12)+W
        m.write_u32(b+0x60,BLOW)
        for _=1,min(count,8) do
            m.write_u16(b+0x80,used)
            -- mode 9: away from the middle of the box, which is Louise, and up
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
                if v.due.lift~=1 then q.up[#q.up+1]={a=v.a,b=v.b,t=q.t,lift=v.due.lift} end
                if U.on_hit then U.on_hit(v,q) end
            end
        end
        return done
    end
    -- The farther columns throw higher. The game has already weighed the foe: only
    -- an upward speed it gave is scaled, once, and those it holds down stay down.
    local function lift(q)
        for k=#q.up,1,-1 do
            local e=q.up[k]
            local same=d(e.a+0x1d0)==1 and d(e.a+0x40)==e.b
            local speed=same and i(e.b+0x18) or 0
            if speed<0 then m.write_u32(e.b+0x18,floor(speed*e.lift)%4294967296) q.stats.lifted=(q.stats.lifted or 0)+1 end
            if speed<0 or not same or q.t-e.t>=3 then table.remove(q.up,k) end
        end
    end

    ------------------------------------------------------------------ life
    local function over(q,why)
        for k,o in ipairs(live) do if o==q then table.remove(live,k) break end end
        q.stats.ended=why
        local s=art.stats()
        mod.log('Peaks over',why,'t',q.t,'hits',q.stats.hits or 0,'frames',s.frames,'missed',s.missed,'us',floor(s.mean),s.worst,'depth',s.depth)
        if not live[1] then camera.still() art.hide() end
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
        U.stats={reach=p.fore.reach,shift=p.shift}
        if not live[1] then art.reset() end
        live[#live+1]={a=p.a,b=p.b,handle=d(p.a+0x1d8),area=p.area,room=p.room,grid=p.grid,x=p.x,dir=p.dir,shift=p.shift,
            fore=p.fore,back=p.back,t=-1,hit={},up={},stats=U.stats}
        mod.log('Peaks',p.area,p.x,p.y,'dir',p.dir,'reach',p.fore.reach,'wall',p.fore.wall and p.fore.wall.x or '-',p.fore.wall and p.fore.wall.crest or '-')
    end
    local function advance(q,list)
        q.t=q.t+1
        lift(q)
        for n,c in ipairs(T.columns) do
            -- A column that has no ground to stand on is neither heard nor felt.
            if q.t==c.at-1 and (n==1 or c.from+20<=q.fore.reach+q.shift) then camera.shake(c.shake) cue('column',#T.columns-n<2 and 5-#T.columns+n or min(n,4)) end
        end
        if q.t==T.fall then cue('fall') end
        if q.t>=T.columns[1].at and q.t<=last and able(q) and strike(q,list)>0 then cue('hit') end
        if q.t>=art.ticks-1 then over(q,'time') end
    end
    local function tick()
        local new=pending
        pending={}
        for _,p in ipairs(new) do if here(p) then start(p) end end
        for k=#live,1,-1 do if not here(live[k]) then over(live[k],'map') end end
        if not live[1] then return end
        local _,_,_,world=place()
        local list=live[#live].t<=last and terrain.foes(world) or {}
        for k=#live,1,-1 do
            for _,v in ipairs(list) do v.due=nil end
            advance(live[k],list)
        end
        camera.settle()
        if live[1] then art.show(live,split(world)) end
    end
    assert(game.script.on_tick(function()
        if not live[1] and not pending[1] then return end
        local ok,err=pcall(tick)
        if not ok then
            mod.log('Peaks error',err)
            live,pending={},{}
            pcall(camera.still)
            pcall(art.hide)
        end
    end))
    -- The game stops ticking for a conversation or a menu: the columns wait as they
    -- are. A change of map is noticed here, before anything is painted.
    function U.frame()
        if not live[1] then return end
        if not here(live[1]) then while live[1] do over(live[1],'map') end
        elseif talking() then camera.still() end
    end

    ------------------------------------------------------------------ spell
    -- GBK 叠峰. scoop: she presses the book down first and flicks it up on release.
    local s={zh=string.char(181,254,183,229)..(level==2 and string.char(162,242) or ''),en=level==2 and 'Rising Peaks II' or 'Rising Peaks',
        duration=1,id=rockfall.id,hudId=rockfall.id+(level==2 and 13 or 10),
        cost=T.cost,rate=T.rate,T=T,peaks=U,scoop=true}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.record[0x2d4/4],s.record[0x2d8/4]=T.cost,T.rate
    s.record[0xac/4]=0x10000+(level==2 and 141 or 138) -- extra cell of the private HUD sheet
    -- Only from the ground.
    function s.ready(a,b)
        if d(b+36)==0 then return false,'in the air' end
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
        local dir=u(e.b+44)==3 and -1 or 1
        local fore=measure(o,dir,edge,WIDE)
        pending[#pending+1]={a=e.a,b=e.b,area=o.area,room=o.room,grid=o.grid,x=o.x,y=o.y,dir=dir,
            fore=fore,back=measure(o,-dir,edge,120),shift=max(0,T.room-fore.reach)}
    end
    return s
end
