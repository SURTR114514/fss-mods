-- 障壁 / 障壁Ⅱ. A slab of rock that foes cannot pass and can tear down.
-- The slab is a party-side character with no mind of its own: the game's own
-- collision, targeting and hit routines all accept it. Rules live here.
return function(mod,rockfall,glass)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    -- The guarded reads and writes cost a system call each inside a game hook, and
    -- the rock needs hundreds a tick. These go straight to memory: only behind a
    -- pointer the game itself keeps valid and that was checked against 0. `safe` is
    -- the guarded one, for pointers that may be stale.
    local safe=m.read_u32
    local P16,P32,PI,P8=ffi.typeof('const uint16_t*'),ffi.typeof('const uint32_t*'),ffi.typeof('const int32_t*'),ffi.typeof('const uint8_t*')
    local W16,W32,W8=ffi.typeof('uint16_t*'),ffi.typeof('int32_t*'),ffi.typeof('uint8_t*')
    local cast,tobit=ffi.cast,require('bit').tobit
    local function u(a) return cast(P16,a)[0] end
    local function d(a) return cast(P32,a)[0] end
    local function i(a) return cast(PI,a)[0] end
    local function byte(a) return cast(P8,a)[0] end
    local function w8(a,v) cast(W8,a)[0]=v end
    local function w16(a,v) cast(W16,a)[0]=v end
    local function w32(a,v) cast(W32,a)[0]=tobit(v) end
    local floor,min,max,abs=math.floor,math.min,math.max,math.abs

    -- Tuning. Ticks are 16 ms, lengths are pixels.
    local T={
        {cost=5, rate=16,hp=10,w=48,h=128,life=900, magic=false,zh=string.char(213,207,177,218),en='Barrier'},
        {cost=10,rate=16,hp=24,w=64,h=176,life=1200,magic=true, zh=string.char(213,207,177,218,162,242),en='Barrier II'},
        ahead=80,near=40,     -- distance in front of her, and the least she accepts
        slope=24,             -- how uneven the floor under it may be
        drop=280,             -- in the air: how far below her feet the ground may be
        room=64,              -- least head room; a lower ceiling cuts the rock short
        rise=64,solid=8,      -- ticks to grow; foes are pushed out from this one on
        reach=160,            -- a cut-off foe this close goes for the rock
        swing=20,spell=30,    -- one swing / one spell from the same foe counts once
        push=94,trample=30,   -- leaning on it: 1 per 1.5 s; a boss 3 per half second
        boss=3,
        still=20,brace=150,   -- a conversation: open once all foes have stood this long, at the latest after that
        recheck=8,            -- ticks an answer about the floor ahead stays good
        flyLift=8,            -- a flyer this far below the top is lifted over it
    }
    T.shiftX,T.shiftY=28,40
    local BODY=51012          -- the carrier; its own look and mind are never used
    local RISE,HOLD0,HURT1,HOLD1,HURT2,HOLD2,BREAK,GLOW=0,32,33,64,65,114,142,194

    local cue=assert(loadfile(mod.dir..'barrier_audio.lua'))()(mod)
    local art=assert(loadfile(mod.dir..'barrier_art.lua'))()(mod)

    local B={T=T,stats={}}
    local walls={}            -- at most one stands, older ones may still be falling
    local pending
    local talk=false          -- someone is speaking: the rock stands, its clock does not run
    local clock=0
    local chars={}            -- live characters, refreshed every tick
    local casters={}          -- foes seen attacking from afar
    local flyers={}
    for _,c in ipairs({51061,51062,51081,51082,51083,51090,51091,51092,51261,51262,100185,100186,100203,100204}) do flyers[c]=true end

    local function place()
        local w,map=game.roster.world(),game.map.get()
        if not w or w.room==0 or not map then return end
        local grid=safe(w.world+0x1048) or 0
        if grid~=0 then return map.area,w.room,grid,w.world end
    end
    local function intact(q,area,room,grid,world)
        if not area then area,room,grid,world=place() end
        return area~=nil and area==q.area and room==q.room and grid==q.grid
            and d(world+0x1160+4*q.slot)==q.a and d(q.a+0x1d0)==1 and d(q.a+0x1d8)==q.handle and d(q.a+0x40)==q.b
    end
    local function standing() for _,q in ipairs(walls) do if not q.broken then return q end end end
    B.standing=standing

    ------------------------------------------------------------------ footing
    local CELL=32
    local function cellAt(g,c,r) return g+0x140030+(c*128+r)*16 end
    local fixed={}
    for _,c in ipairs({70270,70280,70281,70282,70290,70303,70352,70355,70367,70380}) do fixed[c]=true end
    local glassFrom=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',glass.levels)))
    -- Wooden bridges and shelves that never move, gathered once for each look
    -- around: guarded reads inside a game hook cost a system call each.
    local function shelves(world)
        local out,list={},d(world+0x3790)
        if list==0 then return out end
        local first=d(list+4)
        for k=0,u(list+8)-1 do
            local e=d(first+k*4)
            if e~=0 and d(e+0x104)==3 and fixed[d(e+0x1d4)] then
                local b=d(e+0x40)
                if b~=0 and byte(b)~=0 and byte(b+0x7c)==0 then
                    local x=i(b+4)
                    out[#out+1]={x=x,to=x+i(b+12),top=floor((i(b+8)+i(b+20))/100)}
                end
            end
        end
        return out
    end
    local function surface(g,cols,rows,planks,x,y0,y1)
        if x<0 or x>=cols*CELL then return end
        local best,ours
        for r=max(0,floor(y0/CELL)),min(rows-1,floor(y1/CELL)) do
            local c=cellAt(g,floor(x/CELL),r)
            local k=u(c)
            if k==1 or k==10 then
                local ref=d(c+8)
                local h=ref==0 and 33 or byte(ref+x%CELL)
                local top=r*CELL+33-h
                if h>1 and top>=y0 and top<=y1 then best,ours=top,ref>=glassFrom and ref<glassFrom+1024 break end
            end
        end
        for _,p in ipairs(planks) do
            if x*100>=p.x and x*100<p.to and p.top>=y0 and p.top<=y1 and (not best or p.top<best) then best,ours=p.top,nil end
        end
        return best,ours
    end
    local function solid(g,cols,rows,x,y)
        if x<0 or x>=cols*CELL then return true end
        local r=floor(y/CELL)
        if r<0 or r>=rows then return false end
        local c=cellAt(g,floor(x/CELL),r)
        if u(c)~=10 then return false end
        local ref=d(c+8)
        return ref==0 or y%CELL>32-byte(ref+x%CELL)
    end
    local function free()
        local w=game.roster.world()
        for k=0,31 do
            local p=d(w.world+0x1160+4*k)
            if p~=0 and d(p+0x1d0)==0 then return true end
        end
    end
    local function spot(a,b,L)
        local area,room,g,world=place()
        if not area then return nil,'map' end
        if not free() then return nil,'crowded' end
        local cols,rows=min(512,d(g+0x2c1030)),min(128,d(g+0x2c1034))
        local dir=u(b+44)==3 and -1 or 1
        local mid=floor((i(b+4)+i(b+12)/2)/100)
        local feet=floor((i(b+8)+i(b+16))/100)
        -- On the ground the floor ahead must be about level with her. In the air
        -- the rock still grows out of the first real floor below, never in midair.
        local below=d(b+36)==0 and T.drop or 40
        local why='no floor'
        local planks=shelves(world)
        for far=T.ahead,T.near,-8 do
            local cx,half=mid+dir*far,L.w/2
            local low,high
            for _,off in ipairs({6-half,0,half-6}) do
                local top,ours=surface(g,cols,rows,planks,cx+off,feet-40,feet+below)
                if not top then low=nil why='no floor' break end
                if ours then low=nil why='on glass' break end
                low,high=max(low or top,top),min(high or top,top)
            end
            if low and low-high>T.slope then low=nil why='uneven' end
            if low then
                for x=mid,cx,dir*8 do
                    if solid(g,cols,rows,x,feet-46) or solid(g,cols,rows,x,min(feet,high)-26) then low=nil why='wall' break end
                end
            end
            if low then
                local space=L.h
                for _,off in ipairs({6-half,0,half-6}) do
                    for y=26,L.h,4 do
                        if solid(g,cols,rows,cx+off,low-y) then space=min(space,y-2) break end
                    end
                end
                if space>=T.room then
                    return {L=L,area=area,room=room,grid=g,cx=cx,base=low,space=space,dir=dir,cols=cols,rows=rows}
                end
                why='low ceiling'
            end
        end
        return nil,why
    end

    ------------------------------------------------------------------ the rock
    local function show(q)
        local f
        local an,t=q.anim,q.at
        if an=='rise' then f=RISE+min(31,floor(t/2))
        elseif an=='break' then f=BREAK+min(51,floor(t/2))
        elseif an=='hurt1' then f=HURT1+min(30,floor(t/2))
        elseif an=='hurt2' then f=HURT2+min(48,floor(t/2))
        else
            f=q.tier==0 and HOLD0 or q.tier==1 and HOLD1 or HOLD2+floor(q.t/2)%28
            if q.glow>0 and q.L.magic then f=GLOW+q.tier*2+(q.glow>13 and 1 or 0) end
        end
        local bank,cell=art.locate(q.level,f)
        local c=q.clip
        ffi.cast('int16_t*',c.buf)[0]=cell
        local wob=q.shake>0 and ({1,-1,1,0})[floor(q.shake/2)%4+1] or 0
        w16(q.a+0x48,bank)
        w32(q.a+0x50,(q.ox+wob)%4294967296)
        w32(q.a+0x54,(q.ox+wob)%4294967296)
        w32(q.a+0x58,q.oy%4294967296)
        w32(q.b+0x6c,c.ptr) w16(q.b+0x70,0) w16(q.b+0x72,0)
        q.frame=f
    end
    -- Everything the engine recomputes for a character, put back every tick.
    local function hold(q)
        local a,b,L=q.a,q.b,q.L
        w32(a+0x28,L.w*100) w32(a+0x2c,q.h*100)
        w32(b+4,q.x*100) w32(b+8,(q.base-q.h)*100) w32(b+12,L.w*100) w32(b+16,q.h*100)
        w32(b+20,0) w32(b+0x18,0) w32(b+0x28,0) w16(b+0x2c,1)
        local st=d(a+0x760)
        if st~=0 then w32(st+0x58,999) w32(st+0x54,999) end
        local up=not q.broken and not q.open and q.t>=T.solid -- a scene's actors walk through
        w32(a+0x104,up and 2 or 0) w32(a+0x108,up and 1 or 0)
        w8(b+0x7e,1)                       -- friends never pick it to heal or follow
        if q.broken then w8(b+0x7d,1) end  -- nothing left to hit
        show(q)
    end
    local function drop(q)
        if intact(q) then game.actors.remove(q.slot) end
    end
    local function talking() return game.map.event~=nil and game.map.event() and true or false end
    function B.clear()
        -- Louise may be out of the party's sight for the length of a scene.
        if #walls>0 and (talk or talking()) and intact(walls[#walls]) then return end
        pending=nil
        if #walls==0 then return end
        for _,q in ipairs(walls) do drop(q) end
        walls={}
        art.clear()
        mod.log('Barrier cleared')
    end
    local function shatter(q,why)
        if q.broken then return end
        q.broken,q.anim,q.at,q.glow,q.shake=why,'break',0,0,0
        cue('shatter')
        B.stats.ended=why
        mod.log('Barrier broken',q.level,why,q.t)
    end
    local function wear(q,n,x,y,magic)
        if q.broken or talk then return end
        q.hp=q.hp-n
        B.stats.wear=(B.stats.wear or 0)+n
        if magic then q.glow=22 art.absorb(q,x,y) cue('absorb')
        else art.chips(q,x,y) cue('hit') end
        q.shake=8
        if q.hp<=0 then shatter(q,'broken') return end
        local tier=q.hp*5<=q.L.hp and 2 or q.hp*2<=q.L.hp and 1 or 0
        if tier>q.tier then
            q.tier=tier
            if q.anim~='rise' then q.anim,q.at='hurt'..tier,0 end
            cue('crack')
        end
    end
    local function build(p)
        local old=standing()
        if old then shatter(old,'recast') end
        local L=p.L
        local level=L==T[1] and 1 or 2
        local slot,why=game.actors.spawn(BODY,{x=p.cx*100,y=p.base*100})
        local w=slot and game.roster.world()
        local a=w and safe(w.world+0x1160+4*slot) or 0
        if a==0 or safe(a+0x1d0)~=1 then mod.log('Barrier refused at release',why) return end
        art.crop(level,p.space)
        local own=i(a+0x50)..' '..i(a+0x58)
        local q={a=a,b=d(a+0x40),slot=slot,handle=d(a+0x1d8),level=level,L=L,area=p.area,room=p.room,grid=p.grid,
            cols=p.cols,rows=p.rows,cx=p.cx,x=p.cx-L.w/2,base=p.base,h=p.space,t=0,at=0,anim='rise',tier=0,hp=L.hp,
            glow=0,shake=0,lean=0,side={},land={},air={},struck={},given={},shots={},clip=art.clip()}
        -- Measured in game: the carrier's own sprite offset is still added by the draw pass.
        q.ox,q.oy=L.w/2-art.ax(level)+T.shiftX,q.h-art.ay(level)+T.shiftY
        w32(a+0x1dc,1)
        game.sprites.set_clips(a,{stand=q.clip,walk=q.clip,run=q.clip,air=q.clip})
        if p.caster and safe(p.caster+0x1d0)==1 then w32(a+0xfc,max(1,d(p.caster+0xfc)-1)) end
        walls[#walls+1]=q
        hold(q)
        cue('rise')
        B.stats.built=(B.stats.built or 0)+1
        mod.log('Barrier up',level,p.area,p.cx,p.base,p.space,own)
    end

    ------------------------------------------------------------------ foes
    local function boss(v) return v.code>=100000 end
    local function keepOut(q)
        local l,r,top=q.x*100,(q.x+q.L.w)*100,(q.base-q.h)*100
        local base=q.base*100
        local lean,stomp=false,false
        for _,v in ipairs(chars) do
            local a=v.ptr
            if v.foe then
                local b=v.body
                local x,y,w,h=i(b+4),i(b+8),i(b+12),i(b+16)
                local feet,cx=y+h,x+w/2
                local grounded=d(b+36)~=0
                if grounded then q.land[a],q.air[a]=feet,0 else q.air[a]=(q.air[a] or 0)+1 end
                local fly=flyers[v.code] or q.air[a]>150
                local here=cx<(l+r)/2 and -1 or 1
                local over
                if y>=base-400 then over=true                                -- a floor below
                elseif fly then
                    over=feet<=top
                    if not over and feet<=top+T.flyLift*100 and x<r and x+w>l and q.t>=T.rise then
                        w32(b+8,(y-(feet-top))%4294967296) over=true
                    end
                else
                    -- Whoever set off from a ledge above the rock may pass over it.
                    local from=q.land[a] or feet
                    over=from<=top+1600 and feet<=top+1600
                end
                if over then q.side[a]=here
                else
                    local s=q.side[a]
                    if not s then
                        s=here
                        -- Pushed out of the spot where the rock comes up: not into a wall.
                        local want=s<0 and l-w or r
                        local px=floor((s<0 and want or want+w)/100)+s*2
                        if x<r and x+w>l and solid(q.grid,q.cols,q.rows,px,floor((y+h/2)/100)) then s=-s end
                        q.side[a]=s
                    end
                    local want=s<0 and l-w or r
                    local deep=s<0 and x-want or want-x
                    if deep>0 then
                        local step=min(deep,q.t<T.rise and 600 or 3200)
                        w32(b+4,(x+s*step)%4294967296)
                        B.stats.pushed=(B.stats.pushed or 0)+1
                    end
                    if deep>-200 and feet>top then
                        if boss(v) then stomp=true else lean=true end
                    end
                end
            end
        end
        if q.t<T.rise then return end
        if stomp then
            q.stomp=(q.stomp or 0)+1
            if q.stomp>=T.trample then q.stomp=0 wear(q,T.boss,q.cx,q.base-q.h/3) end
        elseif lean then
            q.lean=q.lean+1
            if q.lean>=T.push then q.lean=0 wear(q,1,q.cx,q.base-24) end
        end
    end

    -- 障壁Ⅱ swallows a hostile projectile once it has gone halfway in.
    local endShot=ffi.cast('void (__thiscall *)(uint32_t,uint32_t,int)',mod.va.shot_end)
    local function swallow(q,world)
        for k=0,63 do
            local s=d(world+0x1060+4*k)
            if s~=0 then
                local b=d(s+0x40)
                if d(s+0x1d0)==0 or b==0 then q.shots[s]=nil
                elseif d(s+0x1dc)==2 then
                    local id=d(s+0x1d8)
                    local cx=(i(b+4)+i(b+12)/2)/100-q.cx
                    local o=q.shots[s]
                    if not o or o.id~=id or o.code~=d(s+0x1d4) then
                        -- Something conjured inside the rock's own outline is not a shot at it.
                        o={id=id,code=d(s+0x1d4),side=abs(cx)>q.L.w/2 and (cx<0 and -1 or 1) or 0}
                        q.shots[s]=o
                    end
                    local y0,y1=i(b+8)/100,(i(b+8)+i(b+16))/100
                    if o.side==0 or y1<=q.base-q.h or y0>=q.base then
                        if abs(cx)>q.L.w/2 then o.side=cx<0 and -1 or 1 end
                    elseif cx*o.side<=q.L.w*.12 then
                        if not o.done then
                            o.done=true
                            if clock-(q.last or -99)>=T.spell or q.lastShot~=o.code then
                                q.last,q.lastShot=clock,o.code
                                wear(q,1,q.cx+o.side*q.L.w*.4,min(q.base-8,max(q.base-q.h+8,(y0+y1)/2)),true)
                            end
                        end
                        B.stats.swallowed=(B.stats.swallowed or 0)+1
                        endShot(s,0,0)
                    end
                end
            end
        end
    end

    local function refresh(world)
        chars={}
        B.kind={}
        for k=0,31 do
            local p=d(world+0x1160+4*k)
            if p~=0 and d(p+0x1d0)==1 then
                local b=d(p+0x40)
                if b~=0 and byte(b)==1 then
                    local st=d(p+0x760)
                    local v={ptr=p,body=b,code=d(p+0x1d4),foe=d(p+0x1dc)==2 and (st==0 or i(st+0x54)>0)}
                    chars[#chars+1]=v
                    B.kind[p]=v
                end
            end
        end
        for p,code in pairs(casters) do
            if not B.kind[p] or B.kind[p].code~=code then casters[p]=nil end
        end
    end
    -- A foe in the middle of a leap when someone starts to speak must still land on
    -- its own side. Once all of them stand, the rock lets a scene's actors through.
    local function settle(q)
        if not talk then
            -- Everyone may stand elsewhere by now.
            if q.open then q.side,q.land,q.air={},{},{} end
            q.open,q.still,q.quiet=nil,nil,nil
            return
        end
        if q.open then return end
        local up=false
        for _,v in ipairs(chars) do
            if v.foe and not flyers[v.code] and d(v.body+36)==0 then
                local far=abs((i(v.body+4)+i(v.body+12)/2)/100-q.cx)
                if far<q.L.w/2+320 then up=true break end
            end
        end
        q.quiet,q.still=(q.quiet or 0)+1,up and 0 or (q.still or 0)+1
        if q.still>=T.still or q.quiet>=T.brace then q.open=true end
    end
    local function tick()
        clock=clock+1
        if not pending and #walls==0 then talk=false return end
        local was=talk
        talk=talking()
        if talk~=was then mod.log(talk and 'Barrier waits' or 'Barrier goes on') end
        local area,room,grid,world=place()
        if not world then walls={} pending=nil return end
        if pending then
            local p=pending
            pending=nil
            if area==p.area and room==p.room and grid==p.grid then build(p) end
        end
        refresh(world)
        local keep={}
        for _,q in ipairs(walls) do
            if intact(q,area,room,grid,world) then
                if not talk or q.broken or q.t<T.rise then q.t=q.t+1 end
                q.at=q.at+1
                q.glow,q.shake=max(0,q.glow-1),max(0,q.shake-1)
                if q.broken then
                    if q.at>=104 then drop(q) else keep[#keep+1]=q end
                else
                    if q.anim=='rise' and q.at>=T.rise then
                        q.anim=q.tier>0 and 'hurt'..q.tier or 'hold' q.at=0
                    elseif (q.anim=='hurt1' and q.at>=62) or (q.anim=='hurt2' and q.at>=98) then q.anim='hold' end
                    settle(q)
                    if q.t>=T.solid and not q.open then keepOut(q) end
                    if q.L.magic and q.t>=T.rise/2 and not q.broken and not q.open then swallow(q,world) end
                    if q.t>=T.rise+q.L.life then shatter(q,'time') end
                    keep[#keep+1]=q
                end
            else
                mod.log('Barrier gone with its room')
            end
        end
        walls=keep
        for _,q in ipairs(walls) do hold(q) end
        art.step()
    end
    local function step()
        local ok,err=pcall(tick)
        if not ok then
            mod.log('Barrier error',err)
            pcall(B.clear)
            walls={}
        end
    end
    local beat,seen,last,idle=0,0,0,0
    assert(game.script.on_tick(function() beat=beat+1 step() end))
    -- The game stops ticking for a conversation, but the carrier still has to be
    -- held in place and in shape. Same pace as the game's own.
    function B.frame()
        if #walls==0 and not pending then return end
        local now=os.clock()
        local dt=min(.1,max(0,now-last))
        last=now
        if beat~=seen or not talking() then seen,idle=beat,0 return end
        idle=idle+dt
        while idle>=.016 do idle=idle-.016 step() end
    end

    ------------------------------------------------------------------ hooks
    local typed=mod.hook.typed
    local function mine(a)
        for _,q in ipairs(walls) do if q.a==a then return q end end
    end
    assert(typed(mod.va.actor_ai,'int __thiscall(uint32_t,int,uint32_t,int)',{pre=function(ctx)
        if #walls>0 and mine(ctx.args[1]) then ctx.blocked,ctx.ret=true,0 end
    end}))
    -- Whom a foe goes for: people first, the rock when it is what keeps them apart.
    assert(typed(mod.va.win_tick,'uint32_t __thiscall(uint32_t,int,int,uint32_t,int,int,int,int)',{post=function(ctx)
        if #walls==0 or ctx.ret==0 or ctx.args[3]~=1 then return end
        local q=standing()
        local a=ctx.args[1]
        if not q or q.t<T.rise/2 or d(a+0x1dc)~=2 or ctx.ret==q.a then return end
        if not q.L.magic and casters[a] then return end
        local b,p=d(a+0x40),d(ctx.ret+0x40)
        if b==0 or p==0 or i(b+8)+i(b+16)<=(q.base-q.h)*100 or i(b+8)>=q.base*100 then return end
        if i(p+8)>=q.base*100 then return end
        local x,w,l,r=i(b+4),i(b+12),q.x*100,(q.x+q.L.w)*100
        local px=i(p+4)+i(p+12)/2
        if (x+w/2<(l+r)/2 and px>(l+r)/2 and l-x-w<T.reach*100) or (x+w/2>(l+r)/2 and px<(l+r)/2 and x-r<T.reach*100) then
            ctx.ret=q.a
            B.stats.lured=(B.stats.lured or 0)+1
        end
    end}))
    -- Who a blow or a spell lands on.
    assert(typed(mod.va.char_hit_target,'uint32_t __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int,int,uint32_t)',{
        pre=function(ctx)
            if #walls==0 then return end
            local z=ctx.args
            local who=z[1]
            local v=B.kind and B.kind[who]
            local far=not v
            if v then
                local rec=safe(v.body+0x4c) or 0
                far=rec~=0 and safe(rec+0x2dc)~=0
            end
            local foe=d(who+0x1dc)==2
            if far and foe then
                local c=v and who or z[2]
                if c~=0 and B.kind[c] then casters[c]=B.kind[c].code end
            end
            ctx.far=far
            for _,q in ipairs(walls) do
                if not q.broken and (not foe or far and not q.L.magic) and m.read_u8(q.b+0x7d)==0 then
                    m.write_u8(q.b+0x7d,1)
                    ctx.hid=ctx.hid or {}
                    ctx.hid[#ctx.hid+1]=q
                end
            end
        end,
        post=function(ctx)
            if ctx.hid then for _,q in ipairs(ctx.hid) do m.write_u8(q.b+0x7d,0) end return end
            if #walls==0 or ctx.ret==0 then return end
            local q=standing()
            local z=ctx.args
            local who=z[1]
            if not q or not q.L.magic or q.t<T.rise/2 or d(who+0x1dc)~=2 or z[5]~=1 then return end
            if ctx.ret~=q.a then
                local rx,ry,rw,rh=i(z[4]+0x14),i(z[4]+0x18),i(z[4]+0x1c),i(z[4]+0x20)
                local l,r=q.x*100,(q.x+q.L.w)*100
                if rx>r or rx+rw<l or ry>q.base*100 or ry+rh<(q.base-q.h)*100 then return end
                local sb,tb=d(who+0x40),d(ctx.ret+0x40)
                if sb==0 or tb==0 then return end
                local o=q.shots[who]
                local from=o and o.side or 0
                if from==0 then from=i(sb+4)+i(sb+12)/2<q.cx*100 and -1 or 1 end
                local to=i(tb+4)+i(tb+12)/2<q.cx*100 and -1 or 1
                if from==to then return end
                if q.given[who]==clock then ctx.ret=0 return end
                B.stats.shielded=(B.stats.shielded or 0)+1
                ctx.ret=q.a
                if z[7]~=0 then w32(z[7],0) end
            end
            q.given[who]=clock
        end
    }))
    -- A blow on the rock wears it down instead of taking HP.
    assert(typed(mod.va.char_take_hit,'int __thiscall(uint32_t)',{pre=function(ctx)
        if #walls==0 then return end
        local a=ctx.args[1]
        local q=mine(a)
        if not q then return end
        ctx.blocked,ctx.ret=true,0
        -- Only reached with a blow waiting (+0x15ad4, cleared by the caller).
        w16(a+0x26e,0) -- no mercy time: every attacker counts
        if q.broken then return end
        local by,src=d(a+0x15acc),d(a+0x15ad0)
        local v=B.kind and B.kind[by]
        local far=src~=0 and src~=by
        if not far and v then
            local rec=safe(v.body+0x4c) or 0
            far=rec~=0 and safe(rec+0x2dc)~=0
        end
        local last=q.struck[by]
        if last and clock-last<(far and T.spell or T.swing) then return end
        if far and src~=0 and src~=by then
            -- One spell counts once, however long it lingers on the rock.
            local id=safe(src+0x1d8)
            local o=q.shots[src]
            if not o or o.id~=id or o.code~=safe(src+0x1d4) then
                o={id=id,code=safe(src+0x1d4),side=0}
                q.shots[src]=o
            end
            if o.done then return end
            o.done=true
        end
        q.struck[by]=clock
        if far then q.last,q.lastShot=clock,src~=0 and src~=by and safe(src+0x1d4) or 0 end
        local y=i(a+0x15ae4)/100
        if y<q.base-q.h+8 or y>q.base-8 then y=q.base-min(56,q.h/2) end
        local left=v and i(v.body+4)+i(v.body+12)/2<q.cx*100
        wear(q,v and boss(v) and not far and T.boss or 1,q.cx+(left and -.4 or .4)*q.L.w,y,far)
    end}))

    ------------------------------------------------------------------ spells
    local function spell(level)
        local L=T[level]
        local s={zh=L.zh,en=L.en,duration=1,id=rockfall.id,hudId=rockfall.id+2+level,cost=L.cost,rate=L.rate,T=T}
        s.record=ffi.new('uint32_t[192]')
        ffi.copy(s.record,rockfall.record,0x300)
        s.record[0x2d4/4],s.record[0x2d8/4]=L.cost,L.rate
        s.record[0xac/4]=0x10000+130+level -- extra cells of the private HUD sheet
        local good
        -- Asked on every tick of the chant: the answer holds for a few ticks
        -- while she stands still. The release always looks again.
        local o={}
        function s.ready(a,b)
            local w=game.roster.world()
            local g=w and w.room~=0 and safe(w.world+0x1048) or 0
            local x,y,face,air=i(b+4),i(b+8),u(b+44),d(b+36)==0
            if o.b~=b or o.g~=g or o.x~=x or o.y~=y or o.face~=face or o.air~=air or clock-o.at>=T.recheck then
                local p,why=spot(a,b,L)
                if p then good=p end
                o={b=b,g=g,x=x,y=y,face=face,air=air,at=clock,ok=p~=nil,why=why}
            end
            return o.ok,o.why
        end
        function s.deny() cue('deny') end
        function s.aim() end
        function s.step() end
        function s.draw() end
        function s.launch(e)
            local p=spot(e.a,e.b,L) or good
            if p then p.caster=e.a pending=p end
        end
        s.barrier=B
        return s
    end
    function B.draw(w,rl)
        if #walls==0 and not art.busy() then return end
        if rl==0 or safe(rl+20)~=0 or m.read_u16(rl+44)~=0 or safe(w.world+0x3760)~=0 then return end
        local cam=game.camera.get()
        if cam then art.draw(floor(cam.left/100),floor(cam.top/100)) end
    end
    return spell(1),spell(2)
end
