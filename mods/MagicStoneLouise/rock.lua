-- MagicStoneLouise: page, stone, flight and impact. All distances in
-- the simulation are hundredths of a world pixel. No changes to learned
-- spells, party data, shared clips, inventory or the game RNG for effects.
return function(mod)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local floor,abs,min,max=math.floor,math.abs,math.min,math.max
    local function round(x) return floor(x+.5) end
    local R={}
    local size=2.5
    local half,foot=round(700*size),round(800*size)
    -- Launch offsets, path velocity, original path time, actual flight steps.
    -- Double the *rounded* 24/8/22 steps without extending the hit volume.
    local paths={{30,26,8,0,18,48},{28,20,6,-2,6,16},{26,40,6,6,16,44}}
    -- A new wind-up may begin while the last stone is still airborne.
    -- Keep each shot's copied skill row alive until its last native query.
    local shots={}
    function R.clear() if shots[1] then shots={} end end
    local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
    function R.isShot(sk)
        for _,q in ipairs(shots) do if q.skillAddr==sk then return true end end
        return false
    end

    -- Three takes, each with gather / launch / contact / free fracture.
    -- Keep the take on its projectile: the next attack can start mid-flight.
    local sound=game.sound
    local function loadBank()
        local f=assert(io.open(mod.dir..'amber.sfx','rb'))
        local bytes=f:read('*a')
        f:close()
        assert(bytes:sub(1,4)=='AS01','wrong amber bank')
        local clips,pos={},5
        for j=1,12 do
            local a,b,c,d=bytes:byte(pos,pos+3)
            local n=a+256*(b+256*(c+256*d))
            pos=pos+4
            local wav=bytes:sub(pos,pos+n-1)
            assert(n>44 and #wav==n and wav:sub(1,4)=='RIFF' and wav:sub(9,12)=='WAVE','bad amber clip')
            clips[j],pos=wav,pos+n
        end
        assert(pos==#bytes+1,'amber bank size')
        for j,wav in ipairs(clips) do clips[j]=assert(sound.add(wav,{voices=2})) end
        return clips
    end
    local ready,bank=pcall(loadBank)
    if ready then mod.log('Amber audio ready',bank[1],bank[12])
    else mod.log('Amber audio unavailable',bank) end
    local take=0
    local function play(q,k,volume)
        if ready then sound.play(bank[q.take+k],volume) end
    end

    -- Hard-edged sprites for the wind-up, the flight and the fracture.
    local amber=assert(loadfile(mod.dir..'amber.lua'))()(mod)
    local breakTime=amber.duration
    local phase=0
    local function center(b)
        return i(b+4)+floor(i(b+12)/2),i(b+8)+i(b+16)
    end
    function R.start(a,b,aim,skill)
        local w=game.roster.world()
        local area=game.map.get()
        if not w or not area then return end
        local record=ffi.new("uint32_t[192]")
        ffi.copy(record,ffi.cast('void*',skill),0x300)
        record[0x2dc/4],record[0x2e0/4],record[0x2e8/4]=1,1,1
        -- +0x2f4 is what the blow does to things in the room: 0 breaks pots, 1 is
        -- Stella's fire (burns dead vines, lights torches), 2 is water. A stone does
        -- none of these, so 3, a value the game's switch test ignores.
        record[0x2f4/4]=3
        record[0x2c4/4],record[0x2c8/4]=1000,0
        shots[#shots+1]={record=record,skillAddr=tonumber(ffi.cast("uintptr_t",record)),
              actor=a,body=b,serial=d(b+0x60),aim=aim,sign=u(b+44)==3 and -1 or 1,
              t=1,take=take,orbitPhase=phase,area=area.area,room=w.room,grid=d(w.world+0x1048)}
        phase=(phase+.89)%(2*math.pi)
        take=(take+4)%12
        play(shots[#shots],1,-160)
    end
    local function owns(q,a,b)
        return q and q.actor==a and b==q.body and d(b+0x60)==q.serial and u(b+0x48)==10301
    end
    function R.pose(a,b)
        local q=shots[#shots]
        if not owns(q,a,b) then return end
        local t=q.t
        if t<=8 then return 368+floor((t-1)/2) end
        if t<=24 then
            local first=q.aim==1 and 372 or q.aim==2 and 400 or 408
            return first+floor((t-9)/2)
        end
        if t<=28 then return 380 end
        if t<=34 then return 381 end
        if t<=37 then return 382 end
        if t<=40 then return 383 end
        return t<=43 and 368 or 0
    end
    -- Same clip_seq_step and clip bases as Stella 10301 in JP SE.
    local sequence=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,uint32_t,int,int)',mod.va.clip_seq_step)
    local reset=ffi.cast('void (__thiscall *)(uint32_t,uint32_t)',mod.va.clip_reset)
    local combos={
        [0]={1,mod.va.orb_forward,4}, [3]={2,mod.va.orb_high,3}, [1]={3,mod.va.orb_low,4}
    }
    function R.advance(a,b,real)
        local path=combos[u(b+84)] or combos[0]
        if u(b+88)==0 and real then R.start(a,b,path[1],d(b+76)) end
        if sequence(a,b,path[2],path[3],0)~=0 and u(b+88)>path[3] then reset(a,b) end
    end
    function R.smash(b,frames)
        -- Preserve the book's lift and recovery around the actual hit frame.
        local ranges={{1,7},{8,17},{18,24},{25,36}}
        local span=ranges[u(b+88)]
        if not span then return 104 end
        local c=d(b+108)
        local dur=max(1,u(c+68))
        local elapsed=u(b+114)*dur+u(b+112)
        local length=dur*max(1,u(c+66))
        return frames[min(span[2],span[1]+floor(elapsed*(span[2]-span[1]+1)/length))]
    end
    local function solid(g,x,y,down)
        local col,row=floor(x/3200),floor(y/3200)
        if g==0 or col<0 or row<0 or col>=min(512,d(g+0x2c1030)) or row>=min(128,d(g+0x2c1034)) then return true end
        local cell=g+0x140030+(col*128+row)*16
        local kind=u(cell)
        if kind~=10 and (kind~=1 or not down) then return false end
        local slope=d(cell+8)
        local top=slope==0 and 0 or (33-m.read_u8(slope+floor(x%3200/100)))*100
        return y%3200>=top
    end
    local function finish(q,why)
        q.stop,q.why=q.t,why
        -- Let fragments kick upwards if there is a floor just below the orb.
        for y=20,40,2 do
            if solid(q.grid,q.x,q.y+100*y,true) then
                q.floorY=y-6
                break
            end
        end
        -- Reduce overlap when the stone hits on or just after release.
        local flightSteps=q.t-17
        local gain=flightSteps<3 and -810 or flightSteps<8 and -390 or -270
        play(q,why=='fade' and 4 or 3,gain)
    end
    local function flight(q,a,b)
        local p=paths[q.aim]
        local elapsed=q.t-17
        if elapsed==0 then
            q.x0,q.y0=center(b)
            q.duration=p[6]
            -- With a bigger stone, keep the palm and the ground contact
            -- point fixed. Airborne downshots retain their full descent.
            q.floorLift=q.aim==2 and d(b+36)~=0 and foot-800 or 0
            mod.voice.attack('orb')
            play(q,2,-345)
        end
        local age=elapsed*p[5]/q.duration
        local drop=q.aim==1 and round(600*(max(0,age-9)/9)^2) or 0
        local x=q.x0+q.sign*round((p[1]+p[3]*age)*100)
        -- The soles on the character sheet sit above the physics origin.
        -- Ease from the visible palm onto the intended trajectory.
        local lift=(q.aim==2 and 3 or 6)*max(0,1-age/6)
        local y=q.y0-round((p[2]+p[4]*age+lift)*100+q.floorLift*elapsed/q.duration)+drop
        -- Test the path out of the caster's hands as well as the leading
        -- edge, so a wall flush with the character cannot be bypassed.
        local x1,y1=q.x or q.x0+q.sign*900,q.y or y
        local count=max(1,math.ceil(max(abs(x-x1),abs(y-y1))/400))
        for j=1,count do
            q.x,q.y=x1+round((x-x1)*j/count),y1+round((y-y1)*j/count)
            if solid(q.grid,q.x+q.sign*half,q.y,false) or solid(q.grid,q.x,q.y+foot,y>=y1)
                or solid(q.grid,q.x,q.y-half,false) then
                finish(q,'wall')
                return
            end
        end
        -- Engine box coordinates are relative to the live body, even
        -- when a hit has knocked the caster away from her launch point.
        local dx=u(b+44)==3 and i(b+4)-q.x+half or q.x-i(b+4)-i(b+12)+half
        local dy=q.y-i(b+8)-half
        local result=hit(a,1,b,dx,dy,2*half,2*half,q.aim==3 and 2 or 0,0,q.skillAddr,1000,8)
        if result~=0 then finish(q,'enemy')
        elseif elapsed>=q.duration then finish(q,'fade') end
    end
    function R.step(a,b,action)
        if not shots[1] then return end
        local map,w=game.map.get(),game.roster.world()
        local first=shots[1]
        if a~=first.actor or b~=first.body or not map or map.area~=first.area or not w
            or w.room~=first.room or d(w.world+0x1048)~=first.grid then R.clear() return end
        for j=#shots,1,-1 do
            local q=shots[j]
            q.t=q.t+1
            if not q.x and (action~=10301 or not owns(q,a,b)) then
                table.remove(shots,j)
            elseif q.stop and q.t>48 and q.t-q.stop>=breakTime then
                table.remove(shots,j)
            elseif q.t>=17 and not q.stop then flight(q,a,b) end
        end
    end
    local function drawShot(q,a,cam)
        if q.t<5 or (q.stop and q.t-q.stop>=breakTime) then return end
        local function put(im,x,y)
            mod.gfx.image(im,round(x)-floor(im.w/2),round(y)-floor(im.h/2))
        end
        local t,dir,p=q.t,q.sign,paths[q.aim]
        if t<17 then
            if not owns(q,a,q.body) then return end
            local cx,cy=center(q.body)
            local f=min(1,max(0,(t-8)/7))
            local x=(cx-cam.left)/100+dir*(13+(p[1]-13)*f)
            local y=(cy-cam.top)/100-31-(p[2]+(q.aim==2 and 3 or 6)-31)*f
            amber.gather(q,x,y,put)
            return
        end
        if not q.x then return end
        local x,y=(q.x-cam.left)/100,(q.y-cam.top)/100
        amber.draw(q,x,y,put)
    end
    function R.draw(a,w,rl)
        local q=shots[1]
        if not q then return end
        local map=game.map.get()
        if a~=q.actor or w.room~=q.room or not map or map.area~=q.area or d(w.world+0x1048)~=q.grid
            or d(a+0x40)~=q.body then R.clear() return end
        if rl==0 or d(rl+0x14)~=0 or u(rl+0x2c)~=0 or d(w.world+0x3760)~=0 then return end
        local cam=game.camera.get()
        if not cam then return end
        for _,shot in ipairs(shots) do drawShot(shot,a,cam) end
    end
    return R
end
