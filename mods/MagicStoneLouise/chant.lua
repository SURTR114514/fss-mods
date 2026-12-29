-- The book animation owns the wind-up. The spell owns the released effect.
return function(mod,sheet,skills,wardCells,breath)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local floor,min,max=math.floor,math.min,math.max
    local function round(n) return floor(n+.5) end
    local C,q={}
    -- How tall the seal stands in each of its first 41 pictures, in pixels.
    local TALL={[0]=6,6,6,10,10,12,12,12,14,16,18,22,28,32,39,46,52,60,68,75,83,92,100,108,117,126,134,142,150,158,166,172,178,184,190,194,200,204,206,208,210}
    local rest={}                                    -- lowered cell -> the pose it belongs to
    for k,v in pairs(breath) do rest[v]=k end
    local file=assert(io.open(mod.dir..'sigil.bin','rb'))
    local data=file:read('*a')
    file:close()
    local wheel=144
    local wheelBytes=wheel*wheel
    assert(#data==28+389*50176+720*wheelBytes+16*9216 and data:sub(1,4)=='MSC3','Louise: mismatched sigil.bin')
    local px=ffi.cast('const uint8_t*',data)
    local palette=ffi.new('uint32_t[256]')
    for k=0,255 do
        local p=4+floor(k/32)*3
        palette[k]=px[p]+256*px[p+1]+65536*px[p+2]+16777216*round(k%32*255/31)
    end
    -- Add the two pre-multiplied inks at crossings, including where
    -- the gold point now sweeps across the original 60 px border.
    -- Cache the 8-colour / 32-opacity combinations once, outside play.
    local cross=ffi.new('uint32_t[65536]')
    local function mix(a,b)
        local x,y=a%32,b%32
        local sa,sb=4+floor(a/32)*3,4+floor(b/32)*3
        local z=min(31,x+y)
        local rgba=round(z*255/31)
        for k=2,0,-1 do
            rgba=rgba*256+min(255,round((px[sa+k]*x+px[sb+k]*y)/z))
        end
        return rgba
    end
    for a=0,255 do for b=1,255 do
        if b%32~=0 then cross[a*256+b]=mix(a,b) end
    end end
    local glow=assert(loadfile(mod.dir..'glow.lua'))()(mod)
    local disc=mod.image.new(224,224)
    local flash=mod.image.new(96,96)
    local star=mod.image.new(13,13)
    for y=-6,6 do for x=-6,6 do
        local r=math.sqrt(x*x+y*y)
        local v=max(0,1-r/6)
        if x==0 or y==0 then v=min(1,v*1.65) end
        star:set(x+6,y+6,255,round(206+49*v),round(75+150*v),round(255*v*v))
    end end
    -- Drive the original JP 20101 stage machine with Louise's own
    -- runtime record. The body owns all charge/release timing and motion.
    local stage=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,int,uint32_t,uint32_t,uint32_t,uint32_t,int,int,int)',mod.va.skill_stage)
    local reset=ffi.cast('void (__thiscall *)(uint32_t,uint32_t)',mod.va.clip_reset)
    local clips=mod.va.chant_clip
    -- Only the ward skips the release clip. Let the native stage check
    -- charge, cancellation and MP, then return control on the payment tick.
    local instant=ffi.new('uint16_t[1212]')
    ffi.copy(instant,ffi.cast('const void*',clips),ffi.sizeof(instant))
    instant[639]=0
    local function owns(a,b)
        return q and a==q.a and b==q.b and d(b+96)==q.serial and
            (u(b+72)==q.spell.id or (u(b+72)==8 and q.aborted) or
             (q.fading and u(b+72)==0 and q.spell.buff.active(a)))
    end
    function C.clear() mod.voice.cancel(q) q=nil end
    function C.cancel()
        if q and not q.committed then q.abort=true mod.voice.cancel(q) end
    end
    function C.other(a,b)
        if not owns(a,b) then C.clear() return end
        if q.fading then
            q.age,q.exit,q.t=q.age+1,q.exit+1,q.t+1
            if q.t>=130 then q=nil end
            return
        end
        if q.aborted then q.exit=q.exit+1 q.age=q.age+1 end
    end
    function C.advance(z,real,leader,bot)
        local a,b,probe,ctl,cmd,dt=z[1],z[2],z[3],z[4],z[5],z[7]
        local record=d(b+76)
        local phase=u(b+88)
        if record==0 or d(record)~=skills.current().id then reset(a,b) return 0 end
        if real and phase==0 then
            local w,map=game.roster.world(),game.map.get()
            local picked=not leader and bot and bot.take(a,b) or nil
            if not (leader or picked) or not w or not map then reset(a,b) return 0 end
            -- A spell may need a particular footing. Refuse before the book opens.
            local spell=picked or skills.current()
            if spell.ready then
                local fits,why=spell.ready(a,b)
                if not fits then
                    mod.log('Refused',spell.en,why)
                    skills.refuse()
                    spell.deny()
                    reset(a,b)
                    return 0
                end
            end
            q={a=a,b=b,serial=d(b+96),area=map.area,room=w.room,grid=d(w.world+0x1048),
               t=12,age=-1,spell=spell,ai=picked~=nil}
        end
        if real and (not owns(a,b) or (not q.committed and (leader==q.ai or q.abort))) then
            reset(a,b) C.clear() return 0
        end
        -- Lost footing before the release cancels the chant and keeps the MP.
        if real and q.spell.ready and not q.committed and phase>0 and phase<=4 and not q.spell.ready(a,b) then
            reset(a,b) C.clear() return 0
        end
        m.write_u32(ctl,1)
        local ward=(real and q.spell or skills.current()).buff~=nil
        local anim=ward and tonumber(ffi.cast('uintptr_t',instant)) or clips
        -- A charge rate between two whole numbers alternates between them.
        if real and q.spell.pace then m.write_u32(record+0x2d8,q.spell.pace(q.age)) end
        -- A spell that grows while X stays held also sets its price here.
        if real and q.spell.hold then q.spell.hold(a,b,record) end
        local saved
        if real and q.ai and phase<4 then
            -- Same native wind-up, payment, interruption and release as X.
            saved=d(cmd+16)
            local hold=u(b+102)<1000
            m.write_u32(cmd+16,not bot.continue(a,b) and 15 or hold and 14 or 0)
        end
        local changed=stage(a,b,probe,cmd,dt,record,anim,80,210,8)
        if saved then m.write_u32(cmd+16,saved) end
        if not real then return changed end
        if u(b+72)==0 then C.clear() return changed end
        q.age=q.age+1
        local now,progress=u(b+88),u(b+102)
        local cue=q.spell.cue
        if q.age==0 and u(b+72)==q.spell.id then mod.voice.start(q) end
        if u(b+72)==8 then
            mod.voice.cancel(q)
            if cue and not q.aborted then cue('cancel') end
            q.aborted,q.exit=true,0
        elseif now<=1 then q.t=12+min(11,q.age)
        elseif now<4 then
            if cue and not q.charging then
                q.charging=true
                cue('charge')
            end
            if progress<1000 then q.t=24+floor(36*progress/1000) q.part=36*progress/1000-(q.t-24)
            else
                if cue and not q.readyAt then cue('ready') end
                q.readyAt=q.readyAt or q.age
                q.t=60+(q.age-q.readyAt)%30
            end
        elseif now<6 then
            q.release=q.release or q.age
            q.exit=floor((q.age-q.release)*12/25)
            q.t=100+q.exit
        else
            if (phase==5 or (ward and phase==4)) and now==6 and not q.committed then
                q.committed=true
                if q.ai then bot.paid(q.spell) end
                skills.launch(q)
                if ward then
                    reset(a,b)
                    q.serial,q.fading=d(b+96),true
                    q.exit,q.t=12,112
                    return changed
                end
            end
            q.exit=12+(now==6 and min(21,d(b+92)) or 22+u(b+112))
            q.t=100+q.exit
        end
        return changed
    end
    local function normal(t)
        if t<18 then return t<15 and 465 or 466 end
        if t<24 then return t<21 and 432 or 433 end
        if t<36 then return t<30 and 434 or 435 end
        if t<60 then return 436+floor((t-36)/10) end
        if t<100 then return 436+floor((t-60)/5)%3 end
        if t<112 then return 439+floor((t-100)/3) end
        if t<128 then return t<115 and 443 or t<120 and 444 or t<124 and 445 or 446 end
        if t<152 then return t<134 and 447 or t<140 and 467 or t<146 and 468 or 465 end
        return 0
    end
    -- 叠峰 is flicked up out of the ground: she presses the book down first and
    -- throws her hand up at the moment the columns come.
    local function scoop(t)
        if t<100 or t>=152 then return normal(t) end
        if t<112 then return t<103 and 443 or 444 end
        if t<136 then return t<130 and 441 or 442 end
        return t<140 and 447 or t<144 and 467 or t<148 and 468 or 465
    end
    function C.pose(a,b)
        if not owns(a,b) or q.fading then return end
        local frame=(q.spell.scoop and scoop or normal)(q.t)
        if q.aborted then
            local t=q.exit
            if t>=3 then frame=t<7 and 464 or t<10 and 447 or t<14 and 467 or t<18 and 468 or t<21 and 465 or 0 end
        end
        -- Actor and ring mask must resolve the same cell, including cancel.
        if q.spell.buff or skills.spell('bedrock').buff.active(a) then
            frame=wardCells[frame] or wardCells[447]
        end
        -- A three second charge holds each pose for long: she breathes, one pixel.
        if q.spell.pace and not q.aborted and q.t>=24 and q.t<60 and floor(q.age/28)%2==1 then frame=breath[frame] or frame end
        return frame
    end

    -- Pull every row towards its place between two pictures: no blending, no blur.
    -- Written from the rim inward, so that no row is overwritten before it is read.
    local function stretch(dst,scale)
        for j=111,0,-1 do
            local k=floor((j+.5)/scale)
            if k~=j then
                ffi.copy(dst+(112+j)*224,dst+(112+k)*224,896)
                ffi.copy(dst+(111-j)*224,dst+(111-k)*224,896)
            end
        end
    end
    -- The 16 ms simulation clock is independent of presentation repeats.
    -- Centre = 240 frames for amber, 360 for jade, matching after 720.
    -- Ring lettering has its own cycle. Only the first 40 frames unfold.
    local function smooth(t)
        t=min(1,max(0,t))
        return t*t*(3-2*t)
    end
    local function paint(frame,beat,fade)
        local t=q.t
        local open=t<60
        local dst=ffi.cast('uint32_t*',disc.px)
        local src=ffi.cast('const uint8_t*',data)+28
        local outer=src+50176*(open and (t-20) or 40+floor(beat/2)%349)
        local inner=not open and src+389*50176+(beat%720)*wheelBytes or nil
        glow.layers(dst,outer,inner,palette,cross)
        if t>=24 and t<60 and q.part then
            local low,high=TALL[t-20],TALL[t-19]
            if high>low then stretch(dst,1+(high-low)/low*q.part) end
        end
        -- Highlight the seal on the downbeat, then fold it shut.
        if t>=108 and t<119 then
            local radius=63+min(1,max(0,(t-111)/8))*34
            local white=palette[224+round(27*(1-math.abs(113-t)/6))]
            for j=0,719 do
                local a=j*math.pi/360
                local k=round(111.5+radius*math.sin(a))*224+round(111.5+radius*math.cos(a))
                if dst[k]<white then dst[k]=white end
            end
        end
        local scale=(1-.94*smooth((t-116)/14))*(.18+.82*fade)
        if scale<1 then
            -- Pull towards the centre from each side, reading outward so
            -- no row is overwritten before it has been sampled.
            for j=0,111 do
                local k=floor((j+.5)/scale)
                for side=-1,1,2 do
                    local mid=side==1 and 112 or 111
                    local row=dst+(mid+side*j)*224
                    if k>=112 then ffi.fill(row,896)
                    elseif k~=j then ffi.copy(row,dst+(mid+side*k)*224,896) end
                end
            end
        end
        -- Preserve the actor silhouette, both directions, while the ring
        -- sweeps behind her. The sprite feet are 30 px below its centre.
        local bx,by=frame%8*80,floor(frame/8)*80
        local mask=q.fading and q.spell.buff.art.mask or sheet
        if mask then glow.mask(dst,mask.px+by*640+bx) end
        if t>=112 and t<128 then
            local f=ffi.cast('uint32_t*',flash.px)
            local stamp=src+389*50176+720*wheelBytes+(t-112)*9216
            for j=0,9215 do f[j]=palette[stamp[j]] end
        end
    end
    -- The glint floats just above the cupped fingers, clear of the face.
    local points={{13,-14},{13,-15},{13,-14},{13,-15},{14,-19},{15,-21},{16,-12}}
    function C.draw(a,w,rl,leader)
        if not q then return end
        local b=d(a+64)
        local map=game.map.get()
        if not owns(a,b) or q.room~=w.room or not map or map.area~=q.area or d(w.world+0x1048)~=q.grid then
            C.clear() return
        end
        if leader==q.ai and not q.committed then C.cancel() return end
        if rl==0 or d(rl+20)~=0 or u(rl+44)~=0 or d(w.world+0x3760)~=0 then return end
        local cam=game.camera.get()
        local t=q.t
        local fade=q.aborted and 1-smooth(q.exit/10) or 1
        if not cam or t<18 or t>=130 or fade<=0 then return end
        local frame=C.pose(a,b)
        local beat=round((q.age-(q.readyAt or q.age))*.96)
        local dir=u(b+44)==3 and -1 or 1
        local x=floor((i(b+4)+i(b+12)*.5)/100)-floor(cam.left/100)
        local y=floor((i(b+8)+i(b+16))/100)-floor(cam.top/100)-36
        local function draw(im,dx,dy,alpha)
            mod.gfx.image(im,x+round(dx)*dir-floor(im.w/2),y+round(dy)-floor(im.h/2),{alpha=round(255*alpha*fade)})
        end
        if t>=20 then
            local id
            if q.fading then id=q.spell.buff.art.frame or 0
            else id=frame+(dir==-1 and (frame>=304 and 16 or 152) or 0) end
            if q.painted~=q.age or q.id~=id then
                paint(id,beat,fade)
                glow.build(disc,q,dir)
                q.painted,q.id=q.age,id
            end
            glow.draw(x,y,fade*(1-smooth((t-116)/14)))
        end
        local still=rest[frame]
        local pt=frame and points[(still or frame)-435]
        if t<36 then draw(star,9+(t-18)*.68,-2-(t-18)*.26,.68)
        elseif pt and t<112 then draw(star,pt[1],pt[2]+(still and 1 or 0),(t>=60 and .91 or .66)+.09*math.cos(beat*.25))
        elseif not q.aborted and t>=112 and t<128 then if q.spell.scoop then draw(flash,15,-21,1) else draw(flash,16,4,1) end end
    end
    return C
end
