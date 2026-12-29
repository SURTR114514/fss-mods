-- 岩石落 and 岩石落Ⅱ. One boulder, or a small one and then a big one on the same
-- spot. Damage is rolled by the JP SE resolver, including the caster's equipment,
-- enemy defences, hit immunity, faction, credit and combat UI. The rules live
-- here, the picture in rockfall_art.lua and LouiseCrag.dll.
return function(mod)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local floor,abs,min,max=math.floor,math.abs,math.min,math.max

    -- Tuning. Ticks are 16 ms, lengths are pixels.
    -- Damage = mult/1000 x (base + half her spirit), less a quarter of the foe's resistance.
    -- mode 0 staggers, 9 throws up and away from the middle.
    local LEVELS={
        {zh=string.char(209,210,202,175,194,228),en='Rockfall',cost=3,rate=30,frame=129,hud=0,duration=87,
            rocks={{at=23,base=30,mult=1300,half=96,high=96,mode=9,shake=1.3}}},
        {zh=string.char(209,210,202,175,194,228,162,242),en='Rockfall II',cost=6,rate=30,frame=139,hud=11,duration=119,
            rocks={
                {at=23,base=40,mult=1300,half=96,high=96,mode=0,shake=1,blow=0x5A0D0006},
                {at=47,base=70,mult=1300,half=104,high=108,mode=9,shake=2.6,blow=0x5A0D0007},
            }},
    }
    local WINDOW=8            -- ticks a rock of the second level can still catch a foe
                              -- who was immune at first, from the blow before it
    local WIDE=230            -- the floor is measured this far for the pieces

    -- Private working row, never mutate Sana. Copy the verified L1 numbers
    -- and hit flags. No ice status roll, targeting menu or borrowed name.
    local ice=mod.va.diamond_dust
    assert(d(ice)==20101 and d(ice+0x2c4)==1300 and d(ice+0x2c8)==10
        and d(ice+0x2d4)==3 and u(ice+0x2d8)==20,'unexpected Diamond Dust L1')
    local function record()
        local r=ffi.new('uint32_t[192]')
        r[0]=20951
        r[0xa8/4]=1
        r[0xc0/4]=0xf00000
        r[0x2f8/4],r[0x2fc/4]=1,1
        for _,k in ipairs({0x2c4,0x2c8,0x2d4,0x2d8,0x2dc,0x2e0,0x2e4,0x2e8,0x2f4}) do r[k/4]=d(ice+k) end
        return r
    end
    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    local U={LEVELS=LEVELS}
    local terrain,camera,peaks,art

    -- Same map tiles and sloped surfaces as the three short-range stones.
    -- Only look below the intended landing spot, so an overhead platform
    -- doesn't steal a cast aimed at an enemy on Louise's own floor.
    local function surface(g,x,y,air)
        if g==0 then return end
        local col=floor(x/3200)
        if col<0 or col>=min(512,d(g+0x2c1030)) then return end
        local first=max(0,floor((y-4800)/3200))
        local best
        for row=first,min(127,d(g+0x2c1034)-1,first+(air and 10 or 5)) do
            local cell=g+0x140030+(col*128+row)*16
            local kind=u(cell)
            if kind==10 or kind==1 then
                local slope=d(cell+8)
                local top=row*3200+(slope==0 and 0 or (33-m.read_u8(slope+floor(x%3200/100)))*100)
                if top>=y-4800 and (not best or abs(top-y)<abs(best-y)) then best=top end
            end
        end
        return best
    end
    local function aim(e,companion)
        local b=e.b
        local dir=u(b+44)==3 and -1 or 1
        local x,y=i(b+4)+floor(i(b+12)/2),i(b+8)+i(b+16)
        -- During a jump the ground can be well below the old 112 px band.
        -- Keep the same forward reach, but look down to the visible floor.
        local air=d(b+36)==0
        -- The player keeps the 280 px assist. The companion can use the
        -- visible part of the lane, but only for the native combat target.
        local target=companion and d(e.a+0x14298)
        local distance
        e.x,e.y=x+dir*14000,y
        local cam=game.camera.get()
        for _,v in ipairs(game.actors.list() or {}) do
            local tx,ty=v.x+floor(v.w/2),v.y+v.h
            local ahead=(tx-x)*dir
            local score=ahead+floor(abs(ty-y)*.5)
            if (not companion or v.ptr==target) and not v.party and d(v.ptr+0x1dc)==2 and ahead>=0
                and (ahead<=28000 or (companion and cam and ahead<=cam.width)) and ty>=y-11200
                and (ty<=y+11200 or (air and ty<=y+28000 and cam and ty<=cam.top+cam.height))
                and (not cam or (tx>=cam.left and tx<cam.left+cam.width))
                and (not distance or score<distance) and (game.actors.hp(v) or 0)>0 then
                e.x,e.y,distance=tx,ty,score
            end
        end
        local floorY=surface(e.grid,e.x,e.y,air and not distance)
        if floorY and (not distance or abs(floorY-e.y)<=2800) then e.y=floorY end
        e.grounded=floorY~=nil and floorY==e.y -- choose debris physics only
        -- One fixed world-space aim. An airborne enemy can be caught in midair.
        e.height=max(320,cam and (e.y-cam.top)/100+60 or 0)
    end

    ------------------------------------------------------------------ blows
    local function box(e,r)
        local b=e.b
        local half,high=r.half*100,r.high*100
        return u(b+44)==3 and i(b+4)-e.x+half or e.x-i(b+4)-i(b+12)+half,e.y-i(b+8)-high+800,half*2,high
    end
    local function near(e,r)
        local _,_,_,world=terrain.place()
        local list=world and terrain.foes(world) or {}
        local x,y=e.x/100-r.half,e.y/100+8-r.high
        for k=#list,1,-1 do
            local v=list[k]
            if not (v.x<x+2*r.half and v.x+v.w>x and v.y<y+r.high and v.feet>y) then table.remove(list,k) end
        end
        return list
    end
    local function strike(e,r)
        local b=e.b
        local dx,dy,w,h=box(e,r)
        local mine=d(b+0x60)
        local list=r.blow and near(e,r) or {}
        for _,v in ipairs(list) do v.free=u(v.a+0x26e)==0 end
        if r.blow then m.write_u32(b+0x60,r.blow) end
        -- One native hit box picks one target, marking it hit for this tick.
        -- Submit the same area until empty or the eight-box body limit.
        for _=1,8 do
            if u(b+0x80)>=8 then break end
            if hit(e.a,1,b,dx,dy,w,h,r.mode,0,r.address,1000,12)==0 then break end
        end
        if r.blow then
            m.write_u32(b+0x60,mine)
            -- Whoever was still immune from the blow before gets it a moment later.
            for _,v in ipairs(list) do
                if not v.free then e.late=e.late or {} e.late[v.a]=r
                elseif u(v.a+0x26e)~=0 and U.on_hit then U.on_hit(v,e,r) end
            end
        end
    end
    local function late(e)
        local r=e.last
        if e.t>r.at+WINDOW then e.late=nil return end
        local due,rest=0,{}
        local list=near(e,r)
        for _,v in ipairs(list) do
            if e.late[v.a]==r and u(v.a+0x26e)==0 and m.read_u8(v.b+0x7d)==0 then v.due=true due=due+1
            elseif m.read_u8(v.b+0x7d)==0 then rest[#rest+1]=v.b end
        end
        if due==0 then return end
        for _,at in ipairs(rest) do m.write_u8(at+0x7d,1) end
        local b=e.b
        local dx,dy,w,h=box(e,r)
        local mine=d(b+0x60)
        m.write_u32(b+0x60,r.blow)
        for _=1,min(due,8) do
            if u(b+0x80)>=8 or hit(e.a,1,b,dx,dy,w,h,r.mode,0,r.address,1000,12)==0 then break end
        end
        m.write_u32(b+0x60,mine)
        for _,at in ipairs(rest) do m.write_u8(at+0x7d,0) end
        for _,v in ipairs(list) do if v.due and u(v.a+0x26e)~=0 then
            e.late[v.a]=nil
            if U.on_hit then U.on_hit(v,e,r) end
        end end
    end

    ------------------------------------------------------------------ sound
    -- Two separate pools keep the impact sample locked to the damage tick.
    -- A muted or unavailable sound device must never prevent a cast.
    local sound=game.sound
    local function cues()
        local f=assert(io.open(mod.dir..'crag.sfx','rb'))
        local bytes=f:read('*a')
        f:close()
        local function size(k)
            local a,b,c,d=bytes:byte(k,k+3)
            return a+256*(b+256*(c+256*d))
        end
        local na,nb=size(5),size(9)
        assert(bytes:sub(1,4)=='SFX1' and #bytes==12+na+nb,'incompatible crag.sfx')
        local fall=assert(sound.add(bytes:sub(13,12+na),{voices=2}))
        local land=assert(sound.add(bytes:sub(13+na),{voices=2}))
        return fall,land
    end
    local ok,air,crash=pcall(cues)
    if ok then mod.log('Rockfall C ready',air,crash)
    else mod.log('Rockfall audio unavailable',air) end

    ------------------------------------------------------------------ life
    local falls={}
    local function paint()
        if not falls[1] then art.hide() return end
        local _,_,_,world=terrain.place()
        if world then art.show(falls,peaks.split(world)) end
    end
    -- Once 沙暴, 土崩瓦解 and 叠峰 are there to lend the floor, the camera and the list.
    function U.attach(chain,ground,shaker,columns)
        terrain,camera,peaks=ground,shaker,columns
        art=assert(loadfile(mod.dir..'rockfall_art.lua'))()(mod)
        for k,L in ipairs(LEVELS) do assert(art.length(k)<=L.duration+1,'Louise: rockfall.bin and its timing differ') end
        art.attach(chain)
        U.art=art
    end
    function U.state() return falls[#falls] end
    local function spell(level)
        local L=LEVELS[level]
        local s={zh=L.zh,en=L.en,id=20951,hudId=20951+L.hud,cost=L.cost,rate=L.rate,duration=L.duration,rockfall=U,aim=aim}
        s.record=record()
        s.record[0xac/4]=0x10000+L.frame -- extra cell of the private HUD sheet
        s.record[0x2d4/4],s.record[0x2d8/4]=L.cost,L.rate
        s.record[0x2c8/4],s.record[0x2c4/4]=L.rocks[1].base,L.rocks[1].mult
        for _,r in ipairs(L.rocks) do
            r.row=ffi.new('uint32_t[192]')
            ffi.copy(r.row,s.record,0x300)
            r.row[0x2c8/4],r.row[0x2c4/4]=r.base,r.mult
            r.address=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',r.row)))
        end
        function s.launch(e)
            e.rocks,e.rank=L.rocks,level
            e.px,e.py=floor(e.x/100),floor(e.y/100)
            if e.grounded then
                local o=terrain.footing(e.b) or terrain.last()
                local at={grid=e.grid,planks=o and o.planks or {},x=e.px,y=e.py}
                local edge=terrain.bounds(e.grid)
                e.fore,e.back=peaks.measure(at,1,edge,WIDE),peaks.measure(at,-1,edge,WIDE)
            end
            falls[#falls+1]=e
            paint()
            if ok then sound.play(air,-110) end
        end
        function s.step(e)
            if e.late then late(e) end
            for k,r in ipairs(L.rocks) do
                if e.t==r.at then
                    e.last=r
                    strike(e,r)
                    camera.shake(r.shake)
                    if ok then sound.play(crash,k<#L.rocks and -420 or -110) end
                end
            end
            camera.settle()
            paint()
        end
        -- Gone, for whatever reason: the time is up, or the map has changed.
        function s.over(e)
            for k,o in ipairs(falls) do if o==e then table.remove(falls,k) break end end
            if not falls[1] then camera.still() end
            paint()
        end
        -- The game stops ticking for a conversation: the rocks wait as they are.
        function s.draw() if game.map.event~=nil and game.map.event() then camera.still() end end
        return s
    end
    return spell(1),spell(2)
end
