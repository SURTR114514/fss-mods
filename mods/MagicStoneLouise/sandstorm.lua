-- 沙暴. Tornadoes of sand that wander over the ground for six seconds each and
-- wear down whatever they run over. They fall off ledges and only turn back at
-- walls and at the edge of the map. The rules live here, the picture in
-- sandstorm_art.lua, the status it leaves behind in weathering.lua.
-- 沙暴Ⅱ is a second set of the same, larger and heavier; `first` is the first one's.
return function(mod,rockfall,first)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    local floor,min,max,abs=math.floor,math.min,math.max,math.abs

    -- Tuning. Ticks are 16 ms, lengths are pixels.
    -- Damage = mult/1000 x (base + half her spirit), less a quarter of the foe's resistance.
    local T={
        cost=6,               -- MP
        rate=25,              -- 40 charge ticks, excluding the opening and release
        life=375,             -- 6 s on the move
        base=30,mult=800,     -- one blow
        again=50,             -- the same foe is not hit again within 0.8 s
        half=32,high=128,     -- what it reaches to each side and upward
        ahead=60,             -- where it starts, in front of her
        sight=230,            -- how far to each side it notices foes
        keep=.65,             -- share of its decisions that keep its heading
        pull=.35,fall=10,     -- free fall: gain per tick, top speed
        seek=.45,             -- share of its decisions that turn towards a foe
        climb=14,             -- the steepest step it can take
        drop=280,             -- vertical reach when tracking enemies below the storm
        recheck=8,            -- ticks an answer about her footing stays good
    }
    if first then T.cost,T.base,T.half,T.high=10,70,46,180 end
    local U={T=T,stats={}}
    local cue=assert(loadfile(mod.dir..'sandstorm_audio.lua'))()(mod)
    local art=assert(loadfile(mod.dir..'sandstorm_art.lua'))()(mod,first and 2 or 1)
    local worn=first and first.worn or assert(loadfile(mod.dir..'weathering.lua'))()(mod)
    U.worn=worn
    -- Every storm on the field, oldest first, and those cast since the last tick.
    local live,pending,clock={},{},0

    -- Private noise, so that the game's own dice never notice.
    local seed=15485
    local function rnd() seed=(seed*16807)%2147483647 return seed/2147483647 end

    local row=ffi.new('uint32_t[192]')
    ffi.copy(row,rockfall.record,0x300)
    row[0x2c8/4],row[0x2c4/4]=T.base,T.mult
    local rowAt=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',row)))
    U.row=row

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
    -- Wooden bridges, crates and shelves that never move. Walking the whole object
    -- list is slow: guarded reads inside a game hook cost a system call each.
    -- Gather them once, then ask about as many columns as needed.
    local function shelves(world)
        local out,things={},d(world+0x3790)
        if things==0 then return out end
        local first=d(things+4)
        for k=0,u(things+8)-1 do
            local e=d(first+k*4)
            if e~=0 and d(e+0x104)==3 and fixed[d(e+0x1d4)] then
                local b=d(e+0x40)
                if byte(b)~=0 and byte(b+0x7c)==0 then
                    local x=i(b+4)
                    out[#out+1]={x=x,to=x+i(b+12),top=floor((i(b+8)+i(b+20))/100)}
                end
            end
        end
        return out
    end
    -- The floor in this column closest to height y, between y-up and y+down.
    local function surface(g,planks,x,y,up,down)
        x=floor(x)
        local cols,rows=min(512,d(g+0x2c1030)),min(128,d(g+0x2c1034))
        if x<0 or x>=cols*CELL then return end
        local best
        local function take(top)
            if top>=y-up and top<=y+down and (not best or abs(top-y)<abs(best-y)) then best=top end
        end
        for r=max(0,floor((y-up)/CELL)-1),min(rows-1,floor((y+down)/CELL)) do
            local c=g+0x140030+(floor(x/CELL)*128+r)*16
            local k=u(c)
            if k==1 or k==10 then
                local ref=d(c+8)
                local h=ref==0 and 33 or byte(ref+x%CELL)
                -- A tile seam deep inside a wall is not a floor.
                local buried=k==10 and h>=32 and r>0 and u(c-16)==10 and (d(c-8)==0 or byte(d(c-8)+x%CELL)>1)
                if h>1 and not buried then take(r*CELL+33-h) end
            end
        end
        for _,p in ipairs(planks) do if x*100>=p.x and x*100<p.to then take(p.top) end end
        return best
    end
    local function solid(g,x,y,edge)
        x,y=floor(x),floor(y)
        if x<0 or x>=edge then return true end
        local r=floor(y/CELL)
        if r<0 or r>=min(128,d(g+0x2c1034)) then return false end
        local c=g+0x140030+(floor(x/CELL)*128+r)*16
        if u(c)~=10 then return false end
        local ref=d(c+8)
        return ref==0 or y%CELL>32-byte(ref+x%CELL)
    end
    -- One pixel to the side: the new floor height, false over a drop, or nothing at
    -- a wall. Ahead of it only solid rock and the edge of the map count as walls.
    local function stepTo(g,planks,x,y,dir,edge,air)
        local nx=x+dir
        local top=surface(g,planks,nx,y,T.climb,air and 0 or T.climb)
        local foot=top or y
        if solid(g,nx+dir*9,foot-24,edge) or solid(g,nx+dir*9,foot-46,edge) then return end
        if top then return top end
        if solid(g,nx,y-T.climb-1,edge) or solid(g,nx,y-1,edge) then return end
        return false
    end
    -- The map ends where the camera's map does, or with the last column of tiles.
    local function bounds(g)
        local wide,deep=min(512,d(g+0x2c1030))*CELL,min(128,d(g+0x2c1034))*CELL
        local cam=game.camera.get()
        if cam and (cam.map_w or 0)>=6400 then wide=min(wide,floor(cam.map_w/100)) end
        if cam and (cam.map_h or 0)>=6400 then deep=min(deep,floor(cam.map_h/100)) end
        return wide,deep
    end
    -- The first floor under her feet. Asked on every tick of the chant, so the answer
    -- is kept while she stands still, and the list of planks for a few ticks at least.
    local known,kept,good={},nil,nil
    local function footing(b)
        local area,room,g,world=place()
        if not area then return nil,'map' end
        local x=floor((i(b+4)+i(b+12)/2)/100)
        local feet=floor((i(b+8)+i(b+16))/100)
        local air=d(b+36)==0
        local o=known
        if o.grid==g and o.room==room and o.x==x and o.feet==feet and o.air==air and clock-o.at<T.recheck then return o.y and o or nil,'no floor' end
        if not kept or kept.grid~=g or clock-kept.at>=T.recheck then kept={grid=g,at=clock,list=shelves(world)} end
        U.asked=(U.asked or 0)+1
        known={area=area,room=room,grid=g,x=x,feet=feet,air=air,at=clock,planks=kept.list,
            y=surface(g,kept.list,x,feet,air and 0 or 24,air and min(128,d(g+0x2c1034))*CELL-feet or 24)}
        if known.y then good=known return known end
        return nil,'no floor'
    end
    -- Where it rises. Walks the floor from her feet once, when the spell is let go,
    -- so it never starts behind a wall or beyond a ledge.
    local function spot(b)
        local o,why=footing(b)
        -- The MP is paid by now: use the last good floor if she has just slid off it.
        if not o and good and good.grid==d(((game.roster.world() or {}).world or 0)+0x1048) then o=good end
        if not o then return nil,why end
        local dir=u(b+44)==3 and -1 or 1
        local edge,deep=bounds(o.grid)
        local y,far=o.y,0
        for k=1,T.ahead do
            local top=stepTo(o.grid,o.planks,o.x+dir*(k-1),y,dir,edge)
            if not top then break end
            y,far=top,k
        end
        return {area=o.area,room=o.room,grid=o.grid,x=o.x+dir*far,y=y,dir=dir,edge=edge,deep=deep}
    end
    local function foes(world)
        local list={}
        for k=0,31 do
            local p=d(world+0x1160+4*k)
            if p~=0 and d(p+0x1d0)==1 and d(p+0x1dc)==2 then
                local b,st=d(p+0x40),d(p+0x760)
                if b~=0 and byte(b)==1 and st~=0 and i(st+0x54)>0 then
                    local x,y,w,h=i(b+4)/100,i(b+8)/100,i(b+12)/100,i(b+16)/100
                    list[#list+1]={a=p,b=b,x=x,y=y,w=w,h=h,cx=x+w/2,feet=y+h}
                end
            end
        end
        return list
    end

    -- 土崩瓦解 reads the same floor.
    U.terrain={place=place,footing=footing,step=stepTo,bounds=bounds,foes=foes}
    -- The MP is paid by now: the last good floor will do if she has just slid off it.
    function U.terrain.last()
        local w=game.roster.world()
        if good and w and good.grid==d(w.world+0x1048) then return good end
    end

    ------------------------------------------------------------------ blows
    -- The game's own resolver rolls damage, resistance, stagger and credit.
    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    local BLOW=first and 0x5A0D0009 or 0x5A0D0003
    local function strike(q,list)
        local x,y,w,h=q.x-T.half,q.y-T.high,2*T.half,T.high
        local count=0
        for _,v in ipairs(list) do
            if v.x<x+w and v.x+v.w>x and v.y<y+h and v.feet>y
                and q.t-(q.hit[v.a] or -999)>=T.again and u(v.a+0x26e)==0 and byte(v.b+0x7d)==0 then
                count=count+1
                v.due=true
            end
        end
        -- Never ask with nobody there: an empty box would press switches.
        if count==0 then return 0 end
        -- The box takes whoever stands in it. Those whose turn has not come yet sit out.
        local out={}
        for _,v in ipairs(list) do
            if not v.due and byte(v.b+0x7d)==0 then out[#out+1]=v.b m.write_u8(v.b+0x7d,1) end
        end
        local b=q.b
        local used,landed,flag,mine=u(b+0x80),u(b+0x5a),byte(b+0x7f),d(b+0x60)
        if used<8 then
            local X,Y,W,H=floor(x*100),floor(y*100),w*100,h*100
            local dx=u(b+44)==3 and i(b+4)-X or X-i(b+4)-i(b+12)+W
            local dy=Y-i(b+8)
            m.write_u32(b+0x60,BLOW)
            for _=1,min(count,8) do
                m.write_u16(b+0x80,used)
                if hit(q.a,1,b,dx,dy,W,H,0,0,rowAt,1000,2)==0 then break end
            end
            m.write_u32(b+0x60,mine)
            m.write_u16(b+0x80,used) m.write_u16(b+0x5a,landed) m.write_u8(b+0x7f,flag)
        end
        for _,at in ipairs(out) do m.write_u8(at+0x7d,0) end
        local done=0
        for _,v in ipairs(list) do
            if v.due then
                v.due=nil
                if u(v.a+0x26e)~=0 then
                    q.hit[v.a]=q.t
                    done=done+1
                    q.stats.hits=(q.stats.hits or 0)+1
                    local n=worn.add(v.a)
                    if U.on_hit then U.on_hit(v,n) end
                end
            end
        end
        return done
    end

    ------------------------------------------------------------------ path
    -- Every so often it makes up its mind anew: stop, stroll, or rush, either way.
    local function decide(q,list)
        local r=rnd()
        local goal,near
        for _,v in ipairs(list) do
            local far=abs(v.cx-q.x)
            if far<=T.sight and v.y<q.y+T.drop and v.feet>q.y-T.high-20 and (not near or far<near) then goal,near=v,far end
        end
        local dir=q.want<0 and -1 or q.want>0 and 1 or rnd()<.5 and -1 or 1
        if rnd()>=T.keep then dir=-dir end
        if goal and rnd()<T.seek then dir=goal.cx<q.x and -1 or 1 end
        if r<.16 and not q.still then q.want,q.still=0,true q.turn=q.t+14+floor(16*rnd()) return end
        q.still=nil
        q.want=dir*(r<.58 and .7+.7*rnd() or 1.5+1.1*rnd())
        q.turn=q.t+22+floor(46*rnd())
        -- Close to a foe it lingers, instead of shooting past.
        if goal and near<26 and rnd()<T.seek then q.want=q.want*.45 end
    end
    local function wander(q,planks,list)
        if not q.air and q.t>=q.turn then decide(q,list) end
        q.v=q.v+(q.want-q.v)*.07
        -- A small shiver on top of the walk, so that it never glides.
        q.carry=q.carry+q.v+.28*math.sin(q.t*.31)+.18*math.sin(q.t*.83+1)
        while abs(q.carry)>=1 do
            local dir=q.carry<0 and -1 or 1
            local top=stepTo(q.grid,planks,q.x,q.y,dir,q.edge,q.air)
            if top==nil then
                q.carry=0
                if q.v*dir>0 then q.v=-.4*q.v end
                if q.want*dir>=0 then q.want=-dir*max(.8,abs(q.want)) q.turn=q.t+26+floor(24*rnd()) end
                q.stats.turned=(q.stats.turned or 0)+1
                break
            end
            q.x,q.carry=q.x+dir,q.carry-dir
            if top then q.y,q.air=top,nil
            elseif not q.air then q.air=0 q.stats.falls=(q.stats.falls or 0)+1 end
        end
        q.lean=q.lean+(-q.v*11-q.lean)*.12
    end
    -- What carried it may be gone: a glass bridge breaks, a crate is smashed.
    local function sink(q,planks)
        if not q.air then
            local top=surface(q.grid,planks,q.x,q.y,T.climb,T.climb)
            if top then q.y=top return end
            q.air=0 q.stats.falls=(q.stats.falls or 0)+1
        end
        q.air=min(T.fall,q.air+T.pull)
        local top=surface(q.grid,planks,q.x,q.y,0,q.air)
        if top then q.y,q.air=top,nil else q.y=q.y+q.air end
    end

    ------------------------------------------------------------------ life
    local function over(q,why)
        for k,o in ipairs(live) do if o==q then table.remove(live,k) break end end
        q.stats.ended=why
        mod.log('Sandstorm over',why,'t',q.t,'hits',q.stats.hits or 0,'x',q.stats.low,q.stats.high,'falls',q.stats.falls or 0,'left',#live)
    end
    -- The game stops ticking for a conversation, so the storm halts by itself. It
    -- is painted above the message box, so it also stays out of sight until then.
    local function talking() return game.map.event~=nil and game.map.event() and true or false end
    function U.clear()
        if (live[1] or worn.busy()) and talking() and place() then return end
        while live[1] do over(live[1],'clear') end
        pending={}
        worn.clear()
    end
    -- The latest storm, and all of them.
    function U.state() return live[#live] end
    function U.all() return live end
    local function start(p)
        U.stats={low=p.x,high=p.x}
        seed=(seed+os.time())%2147483646+1
        -- Each one paints on a canvas of its own.
        local canvas=1
        for _,o in ipairs(live) do if o.canvas>=canvas then canvas=o.canvas+1 end end
        live[#live+1]={a=p.a,b=p.b,handle=d(p.a+0x1d8),area=p.area,room=p.room,grid=p.grid,home=p.x,x=p.x,y=p.y,edge=p.edge,deep=p.deep,
            t=0,v=0,want=p.dir*1.1,turn=art.rise+30,carry=0,lean=0,hit={},stats=U.stats,canvas=canvas}
        cue('rise')
        mod.log('Sandstorm up',p.area,p.x,p.y,'now',#live)
    end
    local function advance(q,planks,list)
        q.t=q.t+1
        local stop=art.rise+T.life
        if q.t<=stop then
            if q.t>=art.rise*.6 then wander(q,planks,list) end
        else
            q.e=q.e+1
            q.lean=q.lean*.94
        end
        sink(q,planks)
        -- Down a pit and out of the map: nothing is left to see.
        if q.y>q.deep+180 then over(q,'pit') return end
        q.stats.low,q.stats.high=min(q.stats.low,q.x),max(q.stats.high,q.x)
        if q.t<=stop then
            if q.t>art.rise and strike(q,list)>0 then cue('hit') end
            if q.t>=46 and (q.t-46)%84==0 and q.t<stop-60 then cue('wind') end
            if q.t==stop then q.e=0 cue('fade') end
        elseif q.e>=art.fade then over(q,'time') end
    end
    local function tick()
        local area,room,grid,world=place()
        if pending[1] then
            local new=pending
            pending={}
            for _,p in ipairs(new) do if area==p.area and room==p.room and grid==p.grid then start(p) end end
        end
        for k=#live,1,-1 do
            local fine,why=intact(live[k])
            if not fine then over(live[k],why) end
        end
        if not live[1] then return end
        local planks,list=shelves(world),foes(world)
        for k=#live,1,-1 do advance(live[k],planks,list) end
    end
    assert(game.script.on_tick(function()
        clock=clock+1
        if not live[1] and not pending[1] then return end
        local ok,err=pcall(tick)
        if not ok then
            mod.log('Sandstorm error',err)
            live,pending={},{}
        end
    end))
    function U.frame()
        if not first and worn.busy() and talking() then worn.rest() end
    end
    function U.draw(w,rl)
        if not live[1] and (first or not worn.busy()) or talking() then return end
        if rl==0 or d(rl+20)~=0 or u(rl+44)~=0 or d(w.world+0x3760)~=0 then return end
        -- The room loop sets this to 1 right before it runs the F1 menu and back to 0 when
        -- the menu returns; the game's own renderer picks the still backdrop by it.
        if d(rl+0x20)~=0 then return end
        local cam=game.camera.get()
        if not cam then return end
        local left,top=floor(cam.left/100),floor(cam.top/100)
        if not first then worn.draw(left,top) end
        for _,q in ipairs(live) do art.draw(q.canvas,art.frame(q.t,q.e),q.lean,q.x-left,floor(q.y)-top) end
    end

    ------------------------------------------------------------------ spell
    -- GBK 沙暴
    local s={zh=string.char(201,179,177,169)..(first and string.char(162,242) or ''),en=first and 'Sandstorm II' or 'Sandstorm',
        duration=1,id=rockfall.id,hudId=rockfall.id+(first and 14 or 6),
        cost=T.cost,rate=T.rate,T=T,sandstorm=U}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.record[0x2d4/4],s.record[0x2d8/4]=T.cost,T.rate
    s.record[0xac/4]=0x10000+(first and 142 or 134) -- extra cell of the private HUD sheet
    function s.ready(a,b)
        local o,why=footing(b)
        return o~=nil,why
    end
    function s.deny() cue('deny') end
    function s.aim() end
    function s.step() end
    function s.draw() end
    function s.launch(e)
        local p=spot(e.b)
        if p then p.a,p.b=e.a,e.b pending[#pending+1]=p end
    end
    return s
end
