-- Five-core Bedrock Ward. Each strike has its own reach, measured from the feet.
return function(mod,rockfall)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local floor,min,max,abs=math.floor,math.min,math.max,math.abs
    local function round(x) return floor(x+.5) end

    -- Runtime tuning. Ticks are 16 ms simulation steps.
    local T={
        cost=6,            -- MP, charged by the native stage only on release
        rate=40,              -- 25 charge ticks, excluding the opening and release
        duration=60000/16, -- 60 seconds of active simulation (3750 steps)
        windup=40,         -- heavy strike wind-up, about twice the book smash
        contact=6,         -- contact frames held after the strike
        hitStop=6,         -- extra freeze when at least one target is struck
        recover=30,        -- recovery, no super armour, no guard
        armour=230,        -- body priority during wind-up/contact (230 = native no-flinch)
        normal=210,        -- body priority in recovery (native default)
        power=2000,        -- hit rate per mille on the borrowed Stella slash row
        targets=8,         -- at most this many enemies per strike
        -- Pixels from foot centre. Enclose the moving cores, excluding distant dust.
        box={
            sweep={reach=120, top=70,  bottom=10},
            lift ={reach=90,  top=132, bottom=8},
            slam ={reach=114, top=64,  bottom=-4},
        },
        block=1000,        -- guard damage cut per mille while the wall is fresh
        blockMin=500,      -- after a long hold the wall only halves damage
        blockFull=90,      -- ticks at full strength before it weakens
        blockFade=180,     -- ticks to weaken from block to blockMin
        parry=8,           -- ticks after raising the wall that count as a counter
        counterBox={4000,1600,4000,4000,0}, -- 40 px ahead, lower body height
        counterPower=1500,
    }
    -- What sets the two levels apart: price, blows, how long the wall holds in full.
    local LEVELS={
        {cost=T.cost,power=T.power,blockFull=T.blockFull,blockMin=T.blockMin,counterPower=T.counterPower},
        {cost=10,power=2600,blockFull=125,blockMin=600,counterPower=2000},
    }

    -- Spell row: same stage machine and action id as 岩石落 so the native
    -- probe path keeps working. Cost, charge rate, label and HUD id differ.
    -- s.duration only retires the spell book's empty release visual in ticks.
    -- The independently ticking guard below uses T.duration.
    local s={zh=string.char(197,205,209,210,188,211,187,164),en='Bedrock Ward',duration=30}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.id=rockfall.id
    s.hudId=rockfall.id+1
    s.record[0x2d4/4]=T.cost
    s.record[0x2d8/4]=T.rate
    s.record[0xac/4]=0x10000+128 -- first extra cell of the private HUD sheet
    s.cost,s.rate=T.cost,T.rate
    s.T=T

    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    local reset=ffi.cast('void (__thiscall *)(uint32_t,uint32_t)',mod.va.clip_reset)
    local slashRow=mod.va.skill_table+13*768
    assert(d(slashRow)==10302,'unexpected Stella slash row')
    -- Every ward attack is unblockable (native +0x2e4, as Archer's Downstab).
    -- Use a private copy. Stella and unbuffed Louise share the native row.
    assert(d(slashRow+0x2e4)==0,'unexpected Stella slash flags')
    s.strikeRecord=ffi.new('uint32_t[192]')
    ffi.copy(s.strikeRecord,ffi.cast('void*',slashRow),0x300)
    s.strikeRecord[0x2e4/4]=1
    local strikeRow=tonumber(ffi.cast('uintptr_t',s.strikeRecord))

    local art=assert(loadfile(mod.dir..'ward.lua'))()(mod)
    local dust,paint,ground,clean=assert(loadfile(mod.dir.."dust.lua"))()(mod)
    local cue=assert(loadfile(mod.dir..'ward_audio.lua'))()(mod)
    s.cue=cue
    local tail
    local B={art=art}
    local buff,heavy,guard,counter
    -- Only the silhouette survives loss of the ward. No attacks, timers,
    -- damage reduction or orbit effects are kept after the native KO.
    local emptyHands
    function B.fallen(a)
        return emptyHands==a
    end
    local tick=0
    local player,companionGuard
    function B.attach(isPlayer,guarding) player,companionGuard=isPlayer,guarding end
    local function place()
        local w,map=game.roster.world(),game.map.get()
        if not w or w.room==0 or not map then return end
        return map.area,w.room,d(w.world+0x1048)
    end
    local function restoreGuard()
        if guard and guard.saved then
            m.write_u16(guard.a+0x15a34,guard.saved[1])
            m.write_u32(guard.a+0x15a48,guard.saved[2])
        end
        guard=nil
    end
    local function stop(why)
        if buff then
            if why=='time' then cue('dismiss') end
            mod.log('Bedrock end',why,buff.left)
        end
        restoreGuard()
        buff,counter,tail=nil,nil,nil
    end
    function B.active(a) return buff~=nil and buff.a==a end
    function B.remaining(a,level) return B.active(a) and (not level or buff.level==level) and buff.left or 0 end
    function B.level() return buff and buff.level or 0 end
    function B.clear() emptyHands=nil if buff then stop('clear') end heavy=nil end

    -- A paid recast refills the same ward without resetting its orbit.
    function s.aim() end
    -- The two levels are one ward: the later cast decides what it is.
    local function launch(e,level)
        if B.active(e.a) then
            buff.level=level
            local left=buff.left
            buff.left=T.duration
            cue('summon')
            mod.log('Bedrock refresh',left,buff.left,'level',level)
            return
        end
        local area,room,grid=place()
        buff={a=e.a,b=e.b,left=T.duration,area=area,room=room,grid=grid,born=tick,phase=0,level=level}
        cue('summon')
        mod.log('Bedrock start',T.duration,'level',level)
    end
    function s.launch(e) launch(e,1) end
    function s.step() end
    function s.draw() end

    -- 磐岩攻击. Use the JP horizontal mover that Archer's slash calls.
    -- Spread the 16 px step over the swing. Louise's custom poses are
    -- foot-relative, so no weapon-track offset or snap back is needed.
    local move=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,int,int,int,int,int,int)',mod.va.ent_move_h)
    local stride={40,100,160,220,280,280,220,160,100,40}
    local function owns(a,b)
        return heavy and heavy.a==a and heavy.b==b and d(b+96)==heavy.serial and u(b+72)==10302
    end
    local function strike(a,b,box)
        -- The engine mirrors dx from the facing edge and measures dy from
        -- the body top. One contact per target even during the hit freeze.
        local k=math.sqrt(1.35)
        local w,h=floor(floor(box.reach*100*k+.5)*1.10+.5),floor((box.top-box.bottom)*100*k+.5)
        -- Shift only the attack. Keep the facing-relative size and the slam's low edge.
        local dx,dy=w-floor(i(b+12)/2)-1600,i(b+16)-min(0,box.bottom)*100-h
        local n=0
        for _=1,T.targets do
            if u(b+0x80)>=8 then break end
            if hit(a,1,b,dx,dy,w,h,0,0,strikeRow,LEVELS[heavy.level].power,1)==0 then break end
            n=n+1
        end
        return n
    end
    local function advance(a,b)
        local q=heavy
        if q.stop>0 then q.stop=q.stop-1 return end
        q.t=q.t+1
        local t=q.t
        -- Let the engine retain and decelerate entering run speed normally.
        local dx=stride[t-(T.windup+1-#stride)]
        if dx then move(a,b,u(b+44)==3 and -dx or dx,1,1,0,0,0) end
        -- Follow the step up to contact, then leave the cloud on that terrain.
        -- Never attach a midair strike to a lower floor during recovery.
        if buff and t<=T.windup+1 and dust[q.kind][t-1] and d(b+36)~=0 then
            local x=floor((i(b+4)+i(b+12)*.5)/100)
            local y=floor((i(b+8)+i(b+16))/100)
            q.soil=ground(buff.grid,x,y,u(b+44)==3,floor(i(b+12)/200),q.soil)
        end
        -- Only the live action advances this clock. Do not replay on hit stop.
        if t==1 then cue('gather')
        elseif t==T.windup-8 then mod.voice.attack(q.kind) cue(q.kind)
        elseif t==T.windup+T.contact+7 then cue('return') end
        if buff and t>=36 then buff.phase=(79+t)%240 end
        if t<=T.windup then
            m.write_u16(b+0x56,T.armour)
            m.write_u16(b+88,1)
        elseif t==T.windup+1 and not q.struck then
            q.struck=true
            q.hits=strike(a,b,T.box[q.kind])
            if q.hits>0 then
                q.stop=T.hitStop
                cue(q.kind..'Hit')
            elseif q.kind=='slam' then cue('soil') end
            mod.log('Bedrock strike',q.kind,q.hits)
            m.write_u16(b+0x56,T.armour)
            m.write_u16(b+88,3)
        elseif t<=T.windup+T.contact then
            m.write_u16(b+0x56,T.armour)
        elseif t<=T.windup+T.contact+T.recover then
            m.write_u16(b+0x56,T.normal)
            m.write_u16(b+88,4)
        else
            -- Do not prolong recovery. Remaining dust stays where the strike ended.
            if buff and q.soil and dust[q.kind][76] then
                tail={kind=q.kind,at=tick,soil=q.soil}
            end
            heavy=nil
            m.write_u16(b+0x56,T.normal)
            reset(a,b)
        end
    end
    -- Called first from the caster attack hook. Returns true when it owns
    -- this tick (the caller then blocks the native routine).
    function B.sword(z,real,isPlayer)
        local a,b=z[1],z[2]
        if owns(a,b) then
            if real then advance(a,b) end
            m.write_u32(z[4],2)
            return true
        end
        if heavy and real and heavy.a==a then heavy=nil end
        if not (real and isPlayer and B.active(a)) then return false end
        local action=u(b+72)
        if (action~=10301 and action~=10302) or u(b+88)~=0 then return false end
        local dir=action==10301 and u(b+84) or 0
        local kind=dir==1 and 'lift' or dir==3 and 'slam' or 'sweep'
        m.write_u16(b+72,10302)
        heavy={a=a,b=b,serial=d(b+96),kind=kind,level=buff.level,t=0,stop=0,entry=floor((buff.phase+2)/5)%48}
        advance(a,b)
        m.write_u32(z[4],2)
        return true
    end
    -- First contact is simulation tick 41, preview time 40. Hit stop freezes both layers.
    function B.frame(a,b,left,idle)
        if owns(a,b) then return art.attackPose(heavy.kind,heavy.t-1,left) end
        if idle and B.active(a) and not guard then return art.pose(buff.phase,left) end
    end

    -- Per simulation tick for the live Louise ------------------------------
    function B.step(a,b)
        tick=tick+1
        if emptyHands then
            local st=d(a+0x760)
            if a~=emptyHands or st==0 or (u(st+0x44e)==0 and i(st+0x54)>0) then emptyHands=nil end
        end
        if tail and tick-tail.at>11 then tail=nil end
        if not buff or buff.a~=a then return end
        local area,room,grid=place()
        if buff and (area~=buff.area or room~=buff.room or grid~=buff.grid) then stop('map') return end
        local st=d(a+0x760)
        if st==0 or i(st+0x54)<=0 then
            if st~=0 then emptyHands=a end
            stop('down')
            return
        end
        buff.left=buff.left-1
        buff.phase=(buff.phase+1)%240
        if buff.left<=0 then stop('time') return end
        -- Rock wall guard: native look-up guard state while ↑ is held (the
        -- retail auto-guard against contact keeps its own 50 % cut and never
        -- counts as a counter), stronger cut, magic too.
        local pad=d(a+0x158c4)
        local held=pad~=0 and d(pad+0x114)~=0
        local controlled=player and player(a)
        local state,action=u(b+0x38),u(b+72)
        local guarding=state==5 and action==0 and ((controlled and held)
            or (not controlled and companionGuard and companionGuard(a,b)))
        -- Movement accents only on transitions, never on the rotating idle pose.
        if controlled then
            if action==0 then
                if state==4 and u(b+0x3a)==1 and not buff.landed then
                    cue('land')
                    buff.landed=true
                elseif state~=buff.motion then
                    if state==1 then cue('move')
                    elseif state==2 then cue('crouch')
                    elseif state==3 then cue('jump') end
                end
            elseif action~=buff.action then
                if action==2 then cue('turn')
                elseif action==10303 then cue('hop') end
            end
        end
        if state~=4 then buff.landed=false end
        buff.motion,buff.action=state,action
        if guarding then
            if not guard then
                guard={a=a,from=tick,saved={u(a+0x15a34),d(a+0x15a48)},used=false}
                cue('rise',buff.raised and tick-buff.raised<16 and -450 or 0)
                buff.raised=tick
                mod.log('Bedrock guard',guard.saved[1],guard.saved[2],d(a+0x15a30))
            end
            local held=tick-guard.from
            if held==14 then cue('lock') end
            local L=LEVELS[buff.level]
            local fade=min(1,max(0,(held-L.blockFull)/T.blockFade))
            m.write_u16(a+0x15a34,round(T.block-(T.block-L.blockMin)*fade))
            m.write_u32(a+0x15a48,3)
        elseif guard then
            if controlled then cue('lower',tick-guard.from<14 and -400 or 0) end
            restoreGuard()
        end
        if counter then
            local box=T.counterBox
            local n=0
            for _=1,T.targets do
                if u(b+0x80)>=8 then break end
                if hit(a,1,b,box[1],box[2],box[3],box[4],box[5],0,strikeRow,LEVELS[buff.level].counterPower,1)==0 then break end
                n=n+1
            end
            if n>0 then cue('counter') end
            mod.log('Bedrock counter',n)
            counter=nil
        end
    end
    -- Struck while the wall is fresh: queue one counter for Louise's next tick.
    assert(mod.hook.typed(mod.va.char_take_hit,'int __thiscall(uint32_t)',{
        pre=function(ctx)
            local a=ctx.args[1]
            if d(a+0x1d8)==100050220 and (d(a+0x15acc)~=0 or d(a+0x15ad0)~=0) then
                local body,st=d(a+64),d(a+0x760)
                if body~=0 and st~=0 then
                    ctx.louiseHp=i(st+0x54)
                    ctx.louiseBlock=u(body+56)==5 and d(a+0x15a30)~=0
                        and (d(a+0x15b00)==0 or d(a+0x15a48)==3)
                end
            end
            if not guard or guard.a~=a then return end
            local b=d(a+0x40)
            if b==0 or u(b+0x38)~=5 or d(a+0x15a30)==0 then return end
            if not guard.used and tick-guard.from<=T.parry then
                guard.used=true
                counter=true
                cue('parry')
                guard.lastSound=tick
            elseif not guard.lastSound or tick-guard.lastSound>=6 then
                cue('block')
                guard.lastSound=tick
            end
        end,
        post=function(ctx)
            if ctx.louiseHp and not ctx.blocked then
                local a=ctx.args[1]
                local st=d(a+0x760)
                if st~=0 then mod.voice.contact(a,ctx.louiseBlock,ctx.louiseHp-i(st+0x54)) end
            end
        end
    }))

    -- Bake once. The four opaque grit sprites are redrawn pixel by pixel; their
    -- sizes and stacking order are unchanged. Keep both orientations intact.
    -- 磐岩加护Ⅱ raises its own wall: larger, faceted, with the same molten cracks as
    -- the rocks around her (guard2.bin). Pieces 5-8 are those four with the cracks
    -- alight, for the rise and for every blow the wall stops.
    local wall={}
    local settle=21
    local WALLS={
        {file='grit.bin',count=4,size=64,step=12,jet=43,spread=1,
            depth={45,43,39,33,26,19,13,8,4,1,-2,-3,-2,-1,0}},
        {file='guard2.bin',count=8,size=88,step=14,foot=9,jet=57,ahead=25,spread=1.5,
            depth={62,59,53,45,35,26,17,11,5,1,-3,-4,-3,-1,0}},
    }
    for level,W in ipairs(WALLS) do
        local pieces={}
        do
            local f=assert(io.open(mod.dir..W.file,'rb'))
            local bytes=f:read('*a')
            f:close()
            assert(bytes:sub(1,4)=='GRT1','invalid '..W.file)
            local at=ffi.cast('const uint8_t*',bytes)+4
            for k=1,W.count do
                local v=ffi.cast('const int16_t*',at)
                local im=mod.image.new(v[0],v[1])
                ffi.copy(im.px,at+8,v[0]*v[1]*4)
                pieces[k]={im=im,x=v[2],y=v[3]}
                at=at+8+v[0]*v[1]*4
            end
            assert(at==ffi.cast('const uint8_t*',bytes)+#bytes,'truncated '..W.file)
        end
        local depth=W.depth
        local function bake(t,lit)
            -- Origin on the soil line. No hidden section can show below it.
            local w,h=W.size,W.size
            local mid,low=w/2,h-1
            local im=mod.image.new(w,h)
            local dest=ffi.cast('uint32_t*',im.px)
            ffi.fill(dest,w*h*4)
            local function dot(x,y,c,alpha)
                x,y=mid+round(x),low+round(y)
                if x<0 or x>=w or y<0 or y>=h or alpha<1 then return end
                im:set(x,y,floor(c/65536),floor(c/256)%256,c%256,min(255,round(alpha)))
            end
            -- A narrow fault opens under the cap. Two short jets of grit
            -- trail behind it. All positions are functions of simulation age.
            local depthNow=depth[t+1] or 0
            if t<8 then
                local half=round(14*W.spread)
                for x=1-half,half-1 do
                    local a=(1-t/8)*(1-(abs(x)/half)^2)
                    dot(x,-1,0xff9d31,240*a)
                    dot(x,0,0xffec98,255*a)
                end
            end
            for side=-1,1,2 do
                for j=0,2 do
                    local u=t-j*2-1
                    if u>=0 and u<9 then
                        local x=side*(round(8*W.spread)+j*2+floor(u*.62))
                        for k=0,6-j do
                            dot(x,-W.jet+depthNow+j*6+k,0xffbb55,156*(1-u/9)*(1-k/7))
                        end
                    end
                end
            end
            -- The cap leads; the foot stays planted during the overshoot.
            -- A flash catches the exposed upper facets, then fades to the
            -- original pixels. The orbit is rendered separately afterwards.
            for k=1,4 do
                local p=pieces[lit and k+4 or k]
                local lag=k-1
                local lift=depthNow
                if lift<0 then lift=round(lift*lag/3) end
                local shift=round((k%2==0 and 1 or -1)*min(1,max(0,lift)/13)*2)
                local x0=mid+p.x+shift
                local y0=low-(W.foot or 7)-W.step*(k-1)+p.y+lift
                local src=ffi.cast('const uint32_t*',p.im.px)
                local glint=max(0,1-abs(t-(6+lag*2))/3)
                for row=0,min(p.im.h-1,low-y0) do
                    for col=0,p.im.w-1 do
                        local n=row*p.im.w+col
                        local color=src[n]
                        if color>=0x01000000 then
                            local x,y=x0+col,y0+row
                            dest[y*w+x]=color
                            if glint>0 and (row==0 or src[n-p.im.w]<0x01000000) then
                                local v=glint*(.7+.3*math.cos(col*1.6+k))
                                im:set(x,y,round((color%256)*(1-v)+255*v),
                                    round((floor(color/256)%256)*(1-v)+203*v),
                                    round((floor(color/65536)%256)*(1-v)+95*v),255)
                            end
                        end
                    end
                end
            end
            -- Small ballistic chips and low dust, with fixed, irregular
            -- offsets. No use of the combat RNG, no extra hit tests.
            for side=-1,1,2 do
                for j=0,3 do
                    local u=t-j*2
                    if u>=0 and u<14 then
                        local x=side*(4*W.spread+j+u*(1.35-.15*j)*W.spread)
                        local y=-1-u*(3.9-.55*j+.18*side)+.30*u*u
                        if y<=0 then
                            dot(x,y,0x593a39,255)
                            dot(x+side,y,0xc38958,255)
                            dot(x,y-1,0xffcf79,244)
                            if j==0 or j==2 then dot(x-side,y,0x87524a,227) end
                        end
                    end
                end
                for j=0,2 do
                    local u=t-1-3*j
                    if u>=0 and u<14 then
                        local cx=side*(4*W.spread+j*3+u*(.95+.2*j)*W.spread)
                        local r=min(5,2+floor(u/2))-j
                        local a=(1-u/14)^1.4
                        for x=-r,r do
                            local high=round(.8*r+.9*math.sin(1.4*x+j)-x*x/(r+1))
                            for y=0,high do
                                dot(cx+x,-y-floor(u/5),y==high and 0xffd396 or y>1 and 0xc28b61 or 0x885645,202*a)
                            end
                        end
                    end
                end
            end
            return clean(im,im)
        end
        local set={}
        for t=0,settle do set[t]=bake(t,level==2 and t<14) end
        if level==2 then set.lit=bake(settle,true) end
        set.half,set.ahead=W.size/2,W.ahead or 16
        wall[level]=set
    end
    function B.draw(a,w,rl)
        if not buff and not heavy then return end
        -- A warp rebuilds the actor: a different Louise means the old buff is gone.
        if buff and buff.a~=a then stop('actor') return end
        -- Towns and events may not run Louise's combat tick: check the map here too.
        local area,room,grid=place()
        if buff and (area~=buff.area or room~=buff.room or grid~=buff.grid) then stop('map') return end
        if rl==0 or d(rl+20)~=0 or u(rl+44)~=0 or d(w.world+0x3760)~=0 then return end
        local cam=game.camera.get()
        local b=d(a+0x40)
        if not cam or b==0 then return end
        local dir=u(b+44)==3 and -1 or 1
        local cx=(i(b+4)+i(b+12)/2-cam.left)/100
        local cy=(i(b+8)+i(b+16)-cam.top)/100-30
        local fade=buff and buff.left<120 and 255*buff.left/120 or 255
        local swing=owns(a,b)
        local fx,soil,dx,dy
        if tail then
            fx=dust[tail.kind][76+tick-tail.at]
            soil=tail.soil
        end
        if not swing and not buff then return end
        local id=swing and art.track(heavy.kind,heavy.entry,heavy.t-1) or buff.phase
        local x=floor((i(b+4)+i(b+12)*.5)/100)-floor(cam.left/100)
        local y=floor((i(b+8)+i(b+16))/100)-floor(cam.top/100)-7
        if swing and heavy.t>31 then
            fx=dust[heavy.kind][heavy.t-1]
            soil=heavy.soil
        end
        if fx and soil then
            dx,dy=soil.x-floor(cam.left/100),soil.y-floor(cam.top/100)
        else
            fx=nil
        end
        if fx then
            paint(fx.back,soil,dx,dy)
            paint(fx.clods,soil,dx,dy)
        end
        if guard and not swing then
            local age=min(settle,tick-guard.from)
            local set=wall[buff and buff.level or 1]
            local lit=set.lit and age==settle and guard.lastSound and tick-guard.lastSound<9
            mod.gfx.image(lit and set.lit or set[age],round(cx)+dir*set.ahead-set.half,round(cy)+23-(2*set.half-1))
        end
        art.draw(id,dir<0,x,y,swing and 255 or fade,swing and heavy.level or buff.level)
        if fx then paint(fx.front,soil,dx,dy) end
    end
    s.buff=B
    -- 磐岩加护Ⅱ
    local s2={zh=s.zh..string.char(162,242),en='Bedrock Ward II',duration=s.duration,id=s.id,hudId=rockfall.id+12,
        cost=LEVELS[2].cost,rate=s.rate,T=T,cue=cue,buff=B,aim=s.aim,step=s.step,draw=s.draw}
    s2.record=ffi.new('uint32_t[192]')
    ffi.copy(s2.record,s.record,0x300)
    s2.record[0x2d4/4]=s2.cost
    s2.record[0xac/4]=0x10000+140
    function s2.launch(e) launch(e,2) end
    s.LEVELS=LEVELS
    return s,s2
end
