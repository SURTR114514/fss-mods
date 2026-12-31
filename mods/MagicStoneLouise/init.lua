-- MagicStoneLouise 0.8.0-preview.2, Steam SE 2.0002j/e
local s,m=mod.game.sprites,mod.mem
if not (s and s.new_bank and s.reload and (m.read_u32(m.base()+m.read_u32(m.base()+0x3c)+8)==0x6b21e77b or m.read_u32(m.base()+m.read_u32(m.base()+0x3c)+8)==0x6b21e796)) then
    mod.log('unsupported executable or loader')
    return
end
-- Give only this mod's modules a private, checked address table.
local va=assert(loadfile(mod.dir..'symbols.lua'))()(mod)
local mod=setmetatable({va=va},{__index=mod})
local ffi=require('ffi')
pcall(ffi.cdef,'short __stdcall GetAsyncKeyState(int);')
pcall(ffi.cdef,'void* __stdcall GetForegroundWindow(void);')
pcall(ffi.cdef,'unsigned long __stdcall GetWindowThreadProcessId(void*, unsigned long*);')
pcall(ffi.cdef,'unsigned long __stdcall GetCurrentProcessId(void);')
local pid,owner=ffi.C.GetCurrentProcessId(),ffi.new('unsigned long[1]')
local user=ffi.load('user32')
local ids=va.bank
local main,npc,hud=s.bank(ids.hero),s.bank(ids.npc),s.bank(ids.face)
assert(main.res==1392 and main.mirror==152 and npc.res==1117 and hud.res==1537,'unexpected banks')
local function data(n) return assert(mod.res.read('DATA',n,hud.module)) end
local stock=data(1537)
-- Retain the fourth (empty) cell, frame shape and colour key.
local function portraits()
    local out=ffi.new('uint8_t[?]',#stock)
    ffi.copy(out,stock,#stock)
    assert(#stock==1136+384*96*3)
    for i,id in ipairs({2030,2088,2087}) do
        local src=data(id)
        local start=#src-176*144*3
        assert(start==1158,'unexpected portrait')
        for y=0,95 do for x=0,95 do
            local k=1136+((95-y)*384+(i-1)*96+x)*3
            if not (out[k]==255 and out[k+1]==0 and out[k+2]==255) then
                local sx,sy=math.floor(89+(x-48)*1.39),math.floor(69+(y-48)*1.39)
                local p=start+((143-sy)*176+sx)*3+1
                local b,g,r=src:byte(p,p+2)
                if b==255 and g==0 and r==255 then
                    local q=k+(4-i)*96*3
                    b,g,r=out[q],out[q+1],out[q+2]
                end
                out[k],out[k+1],out[k+2]=b,g,r
            end
        end end
    end
    return ffi.string(out,#stock)
end
local icon=portraits()
local sheet,sliding,wardCells,breath,koCells,moves=assert(loadfile(mod.dir..'motion.lua'))()(s,ids,assert(loadfile(mod.dir..'dance_art.lua'))())
local LOUISE=100050220
local costume=assert(loadfile(mod.dir..'costume.lua'))()(mod,LOUISE)
mod.costume=costume
sheet,sliding=costume.recut(sheet),costume.recut(sliding)
local bank=assert(s.new_bank{like=ids.hero,image=sheet,mirror=152})
-- The melee class provides the movement and collision routines. A second
-- sheet shows a planted foot while the engine is braking against reversed input.
local brake=assert(s.new_bank{like=ids.hero,image=sliding,mirror=152})
local nameBank=ids.labels
local textArt=s.bank(nameBank)
assert(textArt and textArt.res==(va.en and 1006 or 1909) and textArt.cell_w==48 and textArt.cell_h==16,'field names missing')
local normal=assert(mod.res.read('DATA',textArt.res,textArt.module))
if va.zh then
    local f=io.open(mod.dir..'../ChineseLocalization/images/sotesd.dll.1909.bin','rb')
    if f then normal=f:read('*a') f:close() end
end
local label=assert(loadfile(mod.dir..'name.lua'))()(normal,va)
local held=false
local frameNo,inputAt,inputActor=0,-10,0

-- Formation asks the 50010 host for the sword look even when she
-- has no sword. Select Louise's regular sheet for this icon alone.
-- Keep the original idle clip, facing and grid position.
assert(mod.hook.typed(mod.va.mm_599a60,'uint32_t __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int,uint32_t)',{
    post=function(ctx)
        local z=ctx.args
        if z[1]~=0 and m.read_u32(z[1]+0x1d8)==LOUISE then
            m.write_u16(z[2],bank)
            m.write_u16(z[3],0)
        end
    end
}))
local learnedPanel
-- With the pet and Louise the fifth name would be below the panel.
-- Move this list up inside its frame. Leave the row spacing, cursor,
-- icon positions and saved formation values to the game.
assert(mod.hook.entry(mod.va.menu_run,function(ctx)
    local grid=m.read_u32(ctx.esp+4)
    if not grid or grid==0 or m.read_u32(grid+12)~=40 then return end
    if m.read_u32(grid+16)==320 and learnedPanel then learnedPanel(grid) return end
    -- 155: Status only. Four active party entries and the history command.
    -- Change the native grid pitch so text, navigation and quill move together.
    if m.read_u32(grid+16)==56 and m.read_u32(grid+0x1ac)==28 then
        local h,r=m.read_u32(grid+0x174),m.read_u32(grid+0x17c)
        if h and r and h~=0 and r~=0 and m.read_u32(h+8)==1 and m.read_u32(h+16)==5 and
           m.read_u32(r+64)==2 and m.read_u32(r+68)==0 then
            local count,found=0,false
            for k=0,3 do
                if m.read_u32(r+16*k)==1 then count=count+1 end
                if m.read_u32(r+16*k+4)==LOUISE then found=true end
            end
            if count==4 and found then
                m.write_u32(grid+16,55)
                m.write_u32(grid+0x1ac,22)
                mod.log('155 status five rows, pitch 22')
                return
            end
        end
    end
    local offset=ctx.ret-mod.va.mm_5994e0
    if offset<0 or offset>=1322 then return end
    if m.read_u32(grid+16)~=56 then return end
    local header,rows=m.read_u32(grid+0x174),m.read_u32(grid+0x17c)
    if header and header~=0 and rows and rows~=0 and m.read_u32(header+16)==5 then
        for k=0,4 do
            if m.read_u32(rows+k*16+4)==LOUISE then m.write_u32(grid+16,34) return end
        end
    end
end))

-- The original free-roam basic attack has two collision phases and steps
-- forward then back. Louise plants her feet and connects when the book lands.
local function louiseBody(actor,body)
    if actor~=0 and body~=0 and m.read_u32(actor+0x1d8)==LOUISE and m.read_u32(actor+0x40)==body then
        local look=m.read_u16(actor+0x48)
        return look==bank or look==brake
    end
end
local function bookAttack(actor,body)
    return louiseBody(actor,body) and m.read_u16(body+0x48)==10101
end
local function bodyFrame(body)
    local clip=m.read_u32(body+0x6c)
    local step=m.read_u16(body+0x72)
    if clip~=0 and step<32 then
        return m.read_u16(clip)+m.read_u16(clip+2+2*step),clip
    end
end
local bookImpact=107
-- Author the visual beats across the entire 36-tick attack. Use game
-- time so a paused game, hit stop and repeated draws cannot advance them.
local smash={
    104,104, 304,304, 305,305,305,           -- tuck and sink
    105,105, 306,306, 307,307, 106,106,      -- lift and brace
    308,309,310,                              -- fast fall
    107,107, 311,311,311,311,                -- contact, settle
    108,108,108, 312,312,312, 313,313,313, 109,109,109,
}
local function resting(body,timer)
    local step=m.read_u16(body+0x72)
    local t=step*14+timer
    if t>=225 and t<254 then return 315 end
    if (t>=139 and t<144) or (t>=254 and t<258) then return 3 end
    local beat=t%140
    if beat>=27 and beat<68 then return 1 end
    if beat>=95 and beat<126 then return 2 end
    return 0
end
local wardSwitch={447,435,437,439,435}
local guardLift={34,150,151}
-- The native crouch reuses 31 on release, loops 48/49 while sliding,
-- then holds 32/33. Follow the body's speed so the slide never restarts
-- on a loop, and a short press can stand up before it has finished.
local function crouch(body,frame)
    local sub=m.read_u16(body+0x3a)
    local t=m.read_u16(body+0x70)
    local speed=m.read_i32(body+0x28)
    if frame==31 then
        if sub==2 then
            if speed>20000 then return t<2 and 338 or t<3 and 318 or 46 end
            return t<2 and 31 or 316
        end
        if speed>24000 then return t<2 and 317 or 318 end
        return t<2 and 316 or 31
    elseif frame==48 or frame==49 then
        if speed>38400 then return 319 end
        if speed>32000 then return 336 end
        if speed>25600 then return 337 end
        return 338
    end
    return speed>10000 and 339 or frame
end
local hook=assert(mod.hook and mod.hook.typed,'typed hooks unavailable')
-- Keep the loader's typed dispatcher for live Louise actions only. If another
-- mod already owns an entry, use the normal chained hooks on all six instead.
local typed=hook
local slots={}
ffi.cdef[[
uint32_t louise_bridge_v2(uint32_t);
int louise_enable_v2(const uint32_t*,uint32_t,uint32_t,uint32_t,uint32_t,uint32_t);
]]
local loaded,battle=pcall(ffi.load,mod.dir..'LouiseBattle.dll')
-- Same order as Index in battle.cpp. Only the first six have Lua dispatchers.
local bindings={'skill_cast','arche_sword','slash_step','char_attack_hits','orbit_step','entity_sprite_desc',
    'skill_stage','chant_clip','clip_seq_step','clip_reset','orb_forward','orb_high','orb_low','smash_clip','sana_skills'}
local battleVA=ffi.new('uint32_t[?]',#bindings)
local indices={}
for i,name in ipairs(bindings) do
    local at=assert(va[name],name)
    battleVA[i-1]=at
    if i<=6 then indices[at]=i-1 end
end
local function registerBattle(addr,sig,spec)
    if loaded and indices[addr] then
        local bridge=battle.louise_bridge_v2(indices[addr])
        if bridge~=0 then
            slots[#slots+1]={addr,sig,spec}
            return typed(bridge,sig,spec)
        end
    end
    return typed(addr,sig,spec)
end
hook=registerBattle
-- No recording is required to play the character.
local noop=function() end
local okVoice,voice=pcall(function() return assert(loadfile(mod.dir..'voice.lua'))()(mod,LOUISE) end)
if not okVoice then
    mod.log('Louise voice disabled',voice)
    voice=setmetatable({mode=function() return 3 end},{__index=function() return noop end})
end
mod.voice=voice
local rock=assert(loadfile(mod.dir..'rock.lua'))()(mod)
local skills=assert(loadfile(mod.dir..'skills.lua'))()(mod,LOUISE)
local growth=assert(loadfile(mod.dir..'growth.lua'))()(mod,LOUISE)
local settings=assert(loadfile(mod.dir..'settings.lua'))()(mod,va.zh)
local equip=assert(loadfile(mod.dir..'equip.lua'))()(mod,LOUISE,costume)
local chant=assert(loadfile(mod.dir..'chant.lua'))()(mod,sheet,skills,wardCells,breath)
local bedrock=skills.spell('bedrock').buff
local glass=skills.spell('glass').glass
costume.start{bank,brake,bedrock.art.bank}
assert(loadfile(mod.dir..'cape.lua'))()(mod,costume,{{bank=bank,image=sheet},{bank=brake,image=sliding},{bank=bedrock.art.bank,image=bedrock.art.sheet}})
local barrier=skills.spell('barrier').barrier
local uchoten=skills.spell('uchoten').uchoten
local sandstorm=skills.spell('sandstorm').sandstorm
local quake=skills.spell('quake').quake
local peaks=skills.spell('peaks').peaks
local peaks2=skills.spell('peaks2').peaks
local sandstorm2=skills.spell('sandstorm2').sandstorm
local refraction=skills.spell('refraction').refraction
local gems=skills.spell('gems').gems
local u16,u32=m.read_u16,m.read_u32
local smashClips=mod.va.smash_clip
local casterStep=ffi.cast('void (__thiscall *)(uint32_t,uint32_t,int,uint32_t,uint32_t,int)',mod.va.sana_skills)
local slash=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,int,uint32_t,int,int,int,int)',mod.va.slash_step)
local hit=ffi.cast('int (__thiscall *)(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',mod.va.char_attack_hits)
local function player(a)
    local w=mod.game.roster.world()
    if not w or w.room==0 then return false end
    local lead=u32(w.room+0x200c)
    return lead~=0 and u32(lead+0xa14)==a and u32(lead+0xa10)==LOUISE
end
local companion=assert(loadfile(mod.dir..'companion.lua'))()(mod,skills,LOUISE,refraction,bedrock,settings)
bedrock.attach(player,companion.guarding)
refraction.onCompanion(function(a,b)
    if louiseBody(a,b) and not player(a) then companion.think(a,b) end
end,function(ctx,a,b)
    if louiseBody(a,b) and not player(a) then companion.before(ctx,a,b) end
end)

-- Let the retail player scanner handle held attack (14), cancel (15),
-- movement history and combo eligibility on every poll, including the air.
assert(hook(mod.va.char_ai,'int __thiscall(uint32_t,uint32_t,int)',{
    pre=function(ctx)
        local actor,body=ctx.args[1],ctx.args[2]
        inputAt,inputActor=frameNo,actor
        if louiseBody(actor,body) and player(actor) then skills.enterInput(ctx,actor) end
    end,
    post=function(ctx)
        if ctx.louiseTable then skills.leaveInput(ctx.args[1],ctx.args[2]) end
    end
}))

-- The stage function owns MP, charge, airborne speed, release and recovery.
-- A probe can advance a scratch body, never the live effects or audio.
assert(hook(mod.va.skill_cast,'int __thiscall(uint32_t,uint32_t,int,uint32_t,uint32_t,int,uint32_t,uint32_t,int)',{
    pre=function(ctx)
        local z=ctx.args
        local a,b=z[1],z[2]
        if u32(a+0x1d8)~=LOUISE then return end
        local real=z[3]==0 and louiseBody(a,b)
        if real then
            rock.step(a,b,u16(b+72))
            skills.step(a,b)
            bedrock.step(a,b)
            glass.step(b)
        end
        if u16(b+72)==skills.current().id then
            ctx.blocked=true
            ctx.ret=chant.advance(z,real,real and player(a),companion)
        elseif real then chant.other(a,b) end
    end
}))

-- Run the caster's basic attacks with their original control flags,
-- timing and physics. Only the displayed book and the hit effects differ.
assert(hook(mod.va.arche_sword,'int __thiscall(uint32_t,uint32_t,int,uint32_t,int,int,uint32_t)',{
    pre=function(ctx)
        local z=ctx.args
        local a,b=z[1],z[2]
        if u32(a+0x1d8)~=LOUISE then return end
        local real=z[3]==0 and louiseBody(a,b)
        local controlled=real and player(a)
        -- The native combo scanner emits 10302/4 for an opposite-direction
        -- attack. Resolve it once, before either the book or Ward starts.
        -- The movement command may lag the accepted attack by one step.
        if controlled and u16(b+72)==10302 and u16(b+88)==0 and u16(b+84)==4 then
            local face=u16(b+44)
            if face==1 or face==3 then m.write_u16(b+44,4-face) end
        end
        if bedrock.sword(z,real,controlled or (real and companion.striking(a,b))) then
            ctx.blocked,ctx.ret=true,0
            return
        end
        local action=u16(b+72)
        if (action==10107 or action==10108) and u16(b+88)==0 then
            m.write_u16(b+84,action==10107 and 2 or 0)
            m.write_u16(b+72,10303)
            action=10303
        end
        if action==10301 then
            m.write_u32(z[4],2)
            rock.advance(a,b,real)
        elseif action==10302 then
            m.write_u32(z[4],2)
            -- Stella's unmodified swing sequence with Louise's stationary
            -- book reach. A single downstroke, including while airborne.
            local changed=slash(a,b,z[3],smashClips,0,0,0,z[5])
            if real and changed~=0 and u16(b+88)==2 and u16(b+90)==0 then voice.attack('book') end
            if changed~=0 and u16(b+88)==3 and u16(b+90)==0 then
                hit(a,1,b,1700,2500,2300,2900,0,z[3],u32(b+76),1000,1)
            end
        elseif action==10303 or action==10 then
            casterStep(a,b,z[3],z[4],z[7],z[5])
        elseif action==10101 then
            if real and u16(b+88)==0 then voice.attack('book') end
            -- An AI-controlled party member can still perform its base attack.
            local party=u32(a+0x760)
            if party~=0 then
                ctx.weaponAddress=party+0xd8
                ctx.previousWeapon=u32(ctx.weaponAddress)
                m.write_u32(ctx.weaponAddress,1)
            end
            return
        elseif action~=skills.current().id and action~=8 and not (real and player(a) and action==0) then
            return
        end
        ctx.blocked,ctx.ret=true,0
    end,
    post=function(ctx)
        if ctx.weaponAddress then m.write_u32(ctx.weaponAddress,ctx.previousWeapon) end
    end
}))
assert(hook(mod.va.slash_step,'int __thiscall(uint32_t,uint32_t,int,uint32_t,int,int,int,int)',{
    pre=function(ctx)
        local a=ctx.args
        if bookAttack(a[1],a[2]) then a[5],a[6]=0,0 end
    end
}))
-- The JP Special Edition passes an extra mode flag before the body pointer.
assert(hook(mod.va.char_attack_hits,'int __thiscall(uint32_t,int,uint32_t,int,int,int,int,int,int,uint32_t,int,int)',{
    pre=function(ctx)
        local a=ctx.args
        if not bookAttack(a[1],a[3]) then return end
        if rock.isShot(a[10]) or skills.isSpell(a[10]) then return end
        if m.read_u16(a[3]+0x58)~=3 or bodyFrame(a[3])~=bookImpact then
            ctx.blocked,ctx.ret=true,0
        else
            a[4],a[5],a[6],a[7]=1700,2500,2300,2900
        end
    end
}))
assert(hook(mod.va.orbit_step,'int __thiscall(uint32_t,uint32_t,uint32_t,int,int,int,int,int)',{
    pre=function(ctx)
        local a=ctx.args
        if a[7]==0x186f1 and bookAttack(a[1],a[2]) then a[7]=0 end
    end
}))
-- The sword-out clips select a secondary render track even when track zero
-- already points at Louise. Resolve the book poses on her own track.
assert(hook(mod.va.entity_sprite_desc,'int __thiscall(uint32_t,uint32_t,uint32_t)',{
    post=function(ctx)
        local actor,body,dst=ctx.args[1],ctx.args[2],ctx.args[3]
        if ctx.ret==0 or not louiseBody(actor,body) then return end
        local frame,clip=bodyFrame(body)
        if not frame then return end
        local action=m.read_u16(body+0x48)
        local swordTrack=m.read_u16(dst+8)==150
        local state=m.read_u16(body+0x38)
        local guarding=state==5
        local guard=(guarding or swordTrack) and frame>=34 and frame<=37
        local left=m.read_u16(body+0x2c)==3
        local ward=bedrock.art
        -- The first downed tick can still carry the interrupted action's
        -- clip. Do not flash an attack or a guard while waiting for clip 36.
        local tired
        -- A hit during guard can leave six ticks of the old guard exit
        -- between getting up and resting. Do not raise the book again.
        local settling=action==0 and ((state==0 and frame<=3) or guard)
        if action==112 or action==117 or settling then
            local st=u32(actor+0x760)
            if st~=0 and u16(st+0x44e)~=0 then
                if action==112 then
                    tired=u16(body+0x58)==0 and koCells[36] or koCells[frame] or koCells[36]
                else
                    -- While waiting for the panting loop use its lead-in.
                    -- Walking, turning and jumping stay on the original track.
                    tired=action==117 and frame>=60 and koCells[frame] or koCells[60]
                end
            end
        end
        local custom=not tired and bedrock.frame(actor,body,left,action==0 and state==0 and frame<=3)
        if custom then
            ward.mask,ward.frame=ward.sheet,custom
            m.write_u32(dst,m.read_u32(actor+(left and 0x50 or 0x54)))
            m.write_u32(dst+4,m.read_u32(actor+0x58))
            m.write_u16(dst+8,ward.bank)
            m.write_u16(dst+10,custom)
            return
        end
        ward.mask=nil
        local active=bedrock.active(actor) or bedrock.fallen(actor)
        local reaction
        if not tired then
            if action==100 or action==101 or action==102 then
                reaction=moves.dance(action,u16(body+88),u32(body+92),active)
            end
            reaction=reaction or moves.select(action,frame,active)
        end
        local reciting=not tired and chant.pose(actor,body)
        if tired then
            frame=tired
        elseif reaction then
            frame=reaction
        elseif reciting then
            frame=reciting
        elseif action==10 and frame>=80 and frame<=84 then
            -- The shared caster clip opens and closes on 80. Keep its
            -- page timing, including a second Z while the book is open.
            frame=344+(frame-80)
        elseif action==10301 then
            frame=rock.pose(actor,body) or 368
        elseif action==10302 then
            frame=rock.smash(body,smash)
        elseif action==10303 and frame>=116 and frame<=119 then
            -- Map only the hop, including its afterimages. The melee
            -- clips can reuse these native frame numbers for other moves.
            frame=340+(frame-116)
        elseif action==0 and state==2 and ((frame>=31 and frame<=33) or frame==48 or frame==49) then
            frame=crouch(body,frame)
        elseif action==0 and state==0 and (frame==46 or frame==47) then
            if m.read_i32(body+0x28)<=23200 then frame=56 end
        elseif guard and guarding and frame==34 then
            local timer=m.read_u16(body+0x70)
            local duration=math.max(1,m.read_u16(clip+0x44))
            local beat=math.min(2,math.floor(3*timer/duration))
            local lowering=m.read_u16(body+0x3a)==1
            frame=guardLift[lowering and 3-beat or 1+beat]
        elseif action==10101 and frame>=104 and frame<=109 then
            local tick=(frame-104)*6+math.min(5,m.read_u16(body+0x70))
            frame=smash[tick+1]
        elseif action==2 and (frame==6 or frame==7) then
            -- Neutral front on both sides of the actual facing change.
            local t=m.read_u16(body+0x70)
            if (frame==6 and t>=2) or (frame==7 and t==0) then frame=314 end
        elseif action==0 and frame<=3 and state==0 then
            frame=resting(body,m.read_u16(body+0x70))
        elseif active and action==0 and frame>=8 and frame<=21 and m.read_u16(actor+0x48)==brake then
            frame=frame>=16 and 318 or frame==8 and 46 or frame==9 and 47 or 56
        elseif not guard and not active then
            -- Secondary sword/AI tracks must not draw another party member.
            -- Walking, running and jumping keep the native cell. Report it too:
            -- the gems and rocks behind her are cut out along this figure.
            local shown=m.read_u16(dst+8)
            if shown==bank or shown==brake then
                ward.mask,ward.frame=shown==bank and sheet or sliding,m.read_u16(dst+10)
                return
            end
            if frame>=152 then frame=0 end
        end
        if active and not reciting and not reaction then
            -- Keep both hands free even on the entry and exit of Z and
            -- during the brief native lead-in to a strike or spell.
            if action==10 then
                frame=wardSwitch[frame-343] or 447
            end
            frame=wardCells[frame] or wardCells[447]
        end
        m.write_u32(dst,m.read_u32(actor+(left and 0x50 or 0x54)))
        m.write_u32(dst+4,m.read_u32(actor+0x58))
        m.write_u16(dst+8,bank)
        local mirror=frame>=304 and 16 or 152
        local cell=frame+(left and mirror or 0)
        ward.mask,ward.frame=sheet,cell
        m.write_u16(dst+10,cell)
    end
}))
local d,u=m.read_u32,m.read_u16
local lead=ffi.cast('void (__thiscall *)(uint32_t,uint32_t)',mod.va.room_leader_set)
local formation=ffi.cast('int (__thiscall *)(uint32_t)',mod.va.room_formation)
-- The JP HUD has a direct reference to its field-name sheet. Indexed
-- banks were relocated by the loader. Keep all three original cells intact
-- and route this one reference to a four-cell sheet while Louise is present.
local namesAt=mod.va.name_bank
local originalNames=s.bank(nameBank).slot
assert(d(namesAt)==originalNames,'unexpected name bank address')
local names=s.bank(assert(s.new_bank{like=nameBank,sheet=label})).slot
local function useNames(on)
    local old=d(namesAt)
    if old==originalNames or old==names then
        local want=on and names or originalNames
        if old~=want then m.write_u32(namesAt,want) end
    end
end
-- On exit the engine frees every slot in this table, wn_5624c0. The new slot is
-- the loader's memory, not the game's heap, so hand the original back first.
-- The engine clears the entry afterwards and useNames then leaves it alone.
assert(d(mod.va.wn_5624c0)==0x5308ec83,'unexpected shutdown routine')
assert(mod.hook.entry(mod.va.wn_5624c0,function() useNames(false) end))
local faces=assert(s.new_bank{like=ids.face,sheet=icon})
local function statusCard()
    local frame,src=data(1408),data(2030)
    local head=#frame-128*128*3
    assert(head==1158 and s.bank(ids.card).res==(va.en and 1007 or 1408))
    local out=ffi.new('uint8_t[?]',#frame)
    ffi.copy(out,frame,#frame)
    for y=3,124 do for x=3,124 do
        local sy,sx=math.floor(y*1.11),x+26
        local k=head+((127-y)*128+x)*3
        local q=1158+((143-sy)*176+sx)*3+1
        local b,g,r=src:byte(q,q+2)
        if b==255 and g==0 and r==255 then b,g,r=205,227,245 end
        out[k],out[k+1],out[k+2]=b,g,r
    end end
    return assert(s.new_bank{like=ids.card,sheet=ffi.string(out,#frame)})
end
local card=statusCard()
-- The paired words at +16 in the private portrait profile belong to the
-- level-up screen. Never replace the shared hero bank or the status card.
local function celebrationCard()
    local like=ids.face+3
    local source=s.bank(like)
    if not source or source.res~=1544 or source.cell_w~=128 or source.cell_h~=128 then return end
    local frame=data(1544)
    local head=#frame-128*128*3
    if head~=1122 then return end
    local f=io.open(mod.dir..'levelup.bin','rb')
    if not f then return end
    local pixels=f:read('*a')
    f:close()
    if not pixels or #pixels~=122*122*3 then return end
    local out=ffi.new('uint8_t[?]',#frame)
    ffi.copy(out,frame,#frame)
    -- Only the outer three pixels are the bevel. Row 124 still contains
    -- the original red cape, so fill the entire 122-pixel aperture.
    -- Preserve the bevel. Reflect the unobstructed top corner into all
    -- four corners so the old character's raised arm cannot show through.
    for y=0,121 do
        local line=out+head+((y+3)*128+3)*3
        ffi.copy(line,pixels:sub(y*366+1,y*366+366),366)
        local corner=math.min(y,121-y)
        for x=0,13-corner do
            local p=head+((123-corner)*128+123-x)*3
            local b,g,r=frame:byte(p+1,p+3)
            local left,right=x*3,(121-x)*3
            line[left],line[left+1],line[left+2]=b,g,r
            line[right],line[right+1],line[right+2]=b,g,r
        end
    end
    return s.new_bank{like=like,sheet=ffi.string(out,#frame)}
end
local celebration=celebrationCard()
mod.log(celebration and 'Level portrait ready' or 'Level portrait using status card',celebration or card)
-- This runtime pointer is resolved anew on load, just like stock portraits.
local profile=ffi.new('uint16_t[12]')
local profileAddr=tonumber(ffi.cast('uintptr_t',profile))
local function look(actor,active)
    -- The host's stock white seal would be layered over Louise's amber
    -- and jade artwork when the native cast gauge becomes nonzero. Use
    -- the same no-seal graphic preset as actors with their own effect.
    if d(actor+0x15a80)~=0 then m.write_u32(actor+0x15a80,0) end
    -- Our mote pass already draws the particles for both circles.
    if d(actor+0x15a84)~=0 then m.write_u32(actor+0x15a84,0) end
    local current=u(actor+0x48)
    local nextBank=bank
    local b=d(actor+0x40)
    if active and b~=0 and u(b+0x38)==1 and u(b+0x3a)==1 then
        local face=u(b+0x2c)
        local cmd=u(actor+0x14874)
        local reverse=(face==1 and (cmd==1 or cmd==5)) or (face==3 and (cmd==2 or cmd==6))
        if (reverse and m.read_i32(b+0x28)>24000) or current==brake then nextBank=brake end
    end
    if current~=nextBank then s.set_look(actor,nextBank) end
end
local name=va.zh and string.char(194,179,210,193,212,243) or (va.en and 'Louise' or string.char(131,139,131,67,129,91,131,91))
local function identify(slot)
    local st=slot+0xa30
    local art=d(st+0x50)
    if art~=0 and art~=profileAddr and d(art)==50010 then
        ffi.copy(profile,ffi.cast('void*',art),24)
        profile[2],profile[6],profile[8],profile[10]=faces,card,celebration or card,3
        m.write_u32(st+0x50,profileAddr)
    end
    if m.read_cstr(st,16)~=name then ffi.copy(ffi.cast('void*',st),name,#name+1) end
end
-- Continue and Save also reconstruct temporary member slots. Their
-- summaries are rendered before the first field frame.
assert(hook(mod.va.tm_560a40,'int __thiscall(uint32_t,uint32_t,uint32_t,uint32_t)',{
    post=function(ctx)
        local p=ctx.args[1]
        if d(p+0xa10)==LOUISE and d(p+4)==50010 then
            identify(p)
        end
    end
}))
local status=-10
if loaded then
    assert(#slots==6,'unexpected battle bridge count')
    status=battle.louise_enable_v2(battleVA,#bindings,LOUISE,skills.current().id,bank,brake)
    assert(status~=-4,'battle rollback failed')
    if status~=0 then
        for _,args in ipairs(slots) do assert(typed(unpack(args))) end
    end
end
if status==0 then mod.log('Battle native ready',#slots)
else mod.log('Battle Lua fallback',status) end
local ready=0
local home=assert(loadfile(mod.dir..'home.lua'))()(mod,LOUISE,va.zh,equip,growth)
learnedPanel=function(grid)
    local w=mod.game.roster.world()
    if not w or w.room==0 or settings.all() then return end
    local slot=home.member(w.room)
    if slot and d(slot+8)==1 then skills.learnedPanel(grid,slot,name) end
end
-- Optional integration for LUO_console, without inspecting options internals.
package.loaded.MagicStoneLouiseAPI={all=settings.all,set=settings.set,ward=settings.ward,costume=costume}
mod.log('0.8.0-preview.2 Louise party',LOUISE,bank)
mod.on_frame(function()
    frameNo=frameNo+1
    settings.frame()
    skills.turnLearnedPage()
    local w=mod.game.roster.world()
    if not w or w.room==0 then voice.clear() companion.clear() ready=0 home.away() skills.forget() rock.clear() chant.clear() skills.clear() bedrock.clear() glass.clear() barrier.clear() uchoten.clear() sandstorm.clear() sandstorm2.clear() quake.clear() peaks.clear() peaks2.clear() gems.clear() refraction.away() useNames(false) return end
    local room=w.room
    costume.frame(room)
    local leader=d(room+0x200c)
    if leader==0 then voice.clear() ready=0 rock.clear() chant.clear() skills.clear() bedrock.clear() glass.clear() barrier.clear() uchoten.clear() sandstorm.clear() sandstorm2.clear() quake.clear() peaks.clear() peaks2.clear() gems.clear() refraction.away() useNames(false) return end
    local a=d(leader+0xa14)
    local rl=d(w.world+0x1044)
    local slot,arche
    for n=0,7 do
        local p=d(room+0x4030+n*4)
        if p==0 then return end
        local id=d(p+0xa10)
        if id==LOUISE then
            if d(p+4)~=50010 or slot then return end
            slot=p
        elseif id==100000101 and d(p+0x9e4)==1 then arche=p end
    end
    local window=user.GetForegroundWindow()
    local down=window~=nil and user.GetWindowThreadProcessId(window,owner)~=0
        and owner[0]==pid and user.GetAsyncKeyState(0x4c)<0
    local switch=down and not held
    held=down
    local safe=rl~=0 and d(w.world+0x3760)==0 and a~=0 and d(leader)~=0 and d(a+0x40)~=0
        and d(a+0x1d0)~=0 and d(a+0x158c4)~=0 and u(rl+0x2c)==0 and d(rl+0x14)==0
    ready=safe and math.min(ready+1,45) or 0
    -- Reject menus, story input and room transitions.
    local roaming=ready>=45 and inputActor==a and frameNo-inputAt<=6
    home.show()
    if ready>=3 then
        home.frame(true,useNames,identify,chant.cancel)
        slot=home.member(room)
        leader=d(room+0x200c)
    end
    if slot and d(slot+0x9e4)==1 then
        local actor=d(slot+0xa14)
        if actor~=0 and d(actor+0x1d8)==LOUISE then
            identify(slot)
            local body=d(actor+0x40)
            companion.sync(actor,body,leader==slot,room,d(w.world+0x1048))
            skills.learn(growth.frame(slot),settings.all(),body~=0 and u(body+72)==skills.current().id)
            look(actor,leader==slot)
            refraction.here()
            glass.draw(w,rl)
            barrier.draw(w,rl)
            sandstorm.draw(w,rl)
            sandstorm2.draw(w,rl)
            rock.draw(actor,w,rl)
            chant.draw(actor,w,rl,leader==slot)
            bedrock.draw(actor,w,rl)
            gems.draw(actor,w,rl,bedrock.art)
            skills.draw(actor,w,rl,leader==slot)
            if switch and roaming then
                local to=slot
                if leader==slot then to=arche end
                if to and d(to)==0 and d(to+0xa14)~=0 and m.read_i32(to+0xa30+0x54)>0 then
                    chant.cancel()
                    lead(room,to)
                    formation(room)
                    mod.log('leader',d(to+0xa10))
                end
            end
        else voice.clear() rock.clear() chant.clear() skills.clear() bedrock.clear() glass.clear() barrier.clear() uchoten.clear() sandstorm.clear() sandstorm2.clear() quake.clear() peaks.clear() peaks2.clear() gems.clear() refraction.away() end
    else voice.clear() rock.clear() chant.clear() skills.clear() bedrock.clear() glass.clear() barrier.clear() uchoten.clear() sandstorm.clear() sandstorm2.clear() quake.clear() peaks.clear() peaks2.clear() gems.clear() refraction.away() end
    barrier.frame()
    uchoten.frame()
    sandstorm.frame()
    quake.frame()
    peaks.frame()
    peaks2.frame()
    refraction.frame()
    glass.frame(rl~=0 and d(rl+20)==0 and u(rl+44)==0 and d(w.world+0x3760)==0)
    useNames(slot~=nil and d(slot+0x9e4)==1)
end)
