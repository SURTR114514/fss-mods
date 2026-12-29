-- 折射. For a minute the whole party is glass: foes neither see nor choose them.
-- Traps, doors and blows already on their way treat them as before. Whoever
-- strikes shows again, the others stay hidden. Rules live here.
return function(mod,rockfall,louise)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    local w16,w32=m.write_u16,m.write_u32
    local floor,min,max=math.floor,math.min,math.max

    -- Tuning. Ticks are 16 ms.
    local T={
        cost=12,
        charge=100,       -- same slow tier as Sana 20121, 1.6 s
        duration=60000/16,    -- 60 s
        warn=250,             -- the last 4 s flicker
        lost=90,              -- frames without the party before it is dropped
    }
    -- Louise's own strikes: book, orb, smash.
    local BLOW={[10101]=true,[10301]=true,[10302]=true}
    -- Foe fields, JP: target, target for support, engagement state, search timer.
    local TARGET,NEAREST,STATE,TIMER=0x14298,0x142a8,0x142a4,0x14294

    local cue=assert(loadfile(mod.dir..'refraction_audio.lua'))()(mod)
    local art=assert(loadfile(mod.dir..'refraction_art.lua'))()(mod)
    local R={T=T,stats={},art=art}
    local hidden={}           -- by character id, kept through doors
    local early={}            -- shots that were already flying at the cast
    local missing=0

    local function event() return game.map.event and game.map.event() end
    local function world() local w=game.roster.world() if w and w.room~=0 then return w end end
    local function leader(w)
        local p=d(w.room+0x200c)
        return p~=0 and d(p+0xa14) or 0
    end
    -- The loader's checked reads cost several microseconds each. Every foe looks
    -- through all characters whenever it thinks, so the game's own live tables are
    -- read directly there, as LouiseGlass.dll does.
    local P32,P8,cast=ffi.typeof('uint32_t*'),ffi.typeof('uint8_t*'),ffi.cast
    local function r32(at) return cast(P32,at)[0] end
    local function r8(at) return cast(P8,at)[0] end
    -- Live characters: party members by id, foes as a list.
    local function people(w)
        local ours,foes={},{}
        for k=0,31 do
            local a=r32(w.world+0x1160+4*k)
            if a~=0 and r32(a+0x1d0)==1 then
                local b=r32(a+0x40)
                if b~=0 and r8(b)==1 then
                    local side=r32(a+0x1dc)
                    if side==2 then foes[#foes+1]=a elseif side==1 then ours[r32(a+0x1d8)]=a end
                end
            end
        end
        return ours,foes
    end
    local function members(w)
        local t={}
        for n=0,7 do
            local p=d(w.room+0x4030+n*4)
            if p~=0 and d(p+0x9e4)==1 and d(p+0xa10)~=0 then t[#t+1]={id=d(p+0xa10),a=d(p+0xa14),hp=i(p+0xa30+0x54)} end
        end
        return t
    end
    local function covered(id) local q=hidden[id] return q and not q.gone and q or nil end
    function R.get(id) return covered(id) end
    function R.remaining(a)
        local q=a~=0 and covered(d(a+0x1d8))
        return q and q.left or 0
    end
    function R.busy() return next(hidden)~=nil or art.busy() end
    local function drop(q,why)
        if q.gone then return end
        q.gone,q.crack=why,0
        R.stats[why]=(R.stats[why] or 0)+1
        cue(why=='time' and 'fade' or 'break')
        mod.log('Refraction over',q.id,why,q.left)
    end
    function R.reveal(id,why)
        local q=covered(id)
        if q then drop(q,why) end
    end
    function R.clear()
        hidden,early={},{}
        art.clear()
    end

    ------------------------------------------------------------------ foes
    -- The game drops a target it may no longer pick, by its own rules, as soon as
    -- that body carries the "do not pick" flag. The flag stands only while a foe
    -- is thinking, so healing, traps and everything else never notice it.
    local veiled={}
    local function lift() for k=#veiled,1,-1 do cast(P8,veiled[k])[0]=0 veiled[k]=nil end end
    local function veil(a)
        local b=r32(a+0x40)
        if b~=0 and r8(b+0x7e)==0 then cast(P8,b+0x7e)[0]=1 veiled[#veiled+1]=b+0x7e end
    end
    -- A skill being wound up keeps its target even so: take that away as well.
    local function forget(a,isHidden)
        local t=r32(a+TARGET)
        if t~=0 and isHidden(t) then
            w32(a+TARGET,0)
            R.stats.forgot=(R.stats.forgot or 0)+1
        end
    end
    local companion,prepare
    function R.onCompanion(f,pre) companion,prepare=f,pre end
    assert(mod.hook.typed(mod.va.actor_ai,'int __thiscall(uint32_t,int,uint32_t,int)',{
        pre=function(ctx)
            lift()
            local who=ctx.args[1]
            if prepare and ctx.args[2]==0 and d(who+0x1d8)==louise and d(who+0x1dc)==1 then
                prepare(ctx,who,ctx.args[3])
            end
            if not next(hidden) or event() then return end
            local w=world()
            if not w then return end
            local a=ctx.args[1]
            local side=d(a+0x1dc)
            if side==2 then
                local ours=people(w)
                for id,p in pairs(ours) do if covered(id) then veil(p) end end
                forget(a,function(t) return covered(d(t+0x1d8))~=nil and d(t+0x1dc)==1 end)
            elseif side==1 and covered(d(a+0x1d8)) then
                -- While the one in front stays hidden, hidden companions do not start a fight.
                local lead=leader(w)
                if lead==0 or lead==a or not covered(d(lead+0x1d8)) then return end
                local _,foes=people(w)
                for _,p in ipairs(foes) do veil(p) end
                forget(a,function(t) return d(t+0x1dc)==2 end)
            end
        end,
        post=function(ctx)
            if ctx.restoreParty then ctx.restoreParty(ctx) end
            lift()
            local a=ctx.args[1]
            if companion and ctx.args[2]==0 and d(a+0x1d8)==louise and d(a+0x1dc)==1 then
                companion(a,ctx.args[3])
            end
        end
    }))
    -- Every blow and shot looks for someone to land on: that is what gives a
    -- companion away. Louise's own are told by what she does (see tick).
    -- Drawing or sheathing a weapon looks as well: that alone is no strike,
    -- unless it does touch someone.
    assert(mod.hook.typed(mod.va.char_hit_target,'uint32_t __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int,int,uint32_t)',{
        pre=function(ctx)
            if not next(hidden) then return end
            local z=ctx.args
            if z[5]~=1 then return end
            local who=z[1]
            local id=d(who+0x1d8)
            if not hidden[id] or d(who+0x1dc)~=1 then
                if early[who]==id or z[2]==0 then return end
                id=d(z[2]+0x1d8)
            end
            if id==louise or not covered(id) then return end
            local b=d(who+0x40)
            local act=d(who+0x1d8)==id and b~=0 and u(b+72) or 0
            if act==3 or act==4 then ctx.louiseDraw=id return end
            R.reveal(id,'strike')
        end,
        post=function(ctx)
            if ctx.louiseDraw and ctx.ret~=0 then R.reveal(ctx.louiseDraw,'strike') end
        end
    }))

    ------------------------------------------------------------------ time
    local function spread(w,x,y)
        local order=members(w)
        table.sort(order,function(p,q) return p.id<q.id end)
        local n=0
        for _,p in ipairs(order) do
            if p.a~=0 and p.hp>0 and d(p.a+0x1d0)==1 and d(p.a+0x40)~=0 then
                local again=covered(p.id)
                hidden[p.id]={id=p.id,left=T.duration,grow=again and 1000 or 0,wait=again and 0 or 12+n*4,crack=-1,seed=n}
                n=n+1
            end
        end
        early={}
        for k=0,63 do
            local s=d(w.world+0x1060+4*k)
            if s~=0 and d(s+0x1d0)~=0 then early[s]=d(s+0x1d8) end
        end
        -- Whoever is after them loses them now, not at the next search.
        local _,foes=people(w)
        for _,a in ipairs(foes) do
            w32(a+TARGET,0) w32(a+NEAREST,0) w16(a+STATE,0) w16(a+TIMER,16)
        end
        R.stats.cast,R.stats.members,R.stats.foes=(R.stats.cast or 0)+1,n,#foes
        art.shine(x,y,order)
        cue('cast')
        mod.log('Refraction up',n,#foes)
    end
    local pending
    local function tick()
        lift()
        local w=world()
        if not w then return end
        if pending then
            local p=pending
            pending=nil
            spread(w,p[1],p[2])
        end
        local ours=next(hidden) and people(w) or {}
        local lou=ours[louise]
        if lou and covered(louise) and BLOW[u(d(lou+0x40)+72)] then R.reveal(louise,'strike') end
        for id,q in pairs(hidden) do
            q.left=max(0,q.left-1)
            if q.wait>0 then q.wait=q.wait-1 else q.grow=min(1000,q.grow+38) end
            if q.gone then
                local was=q.crack
                q.crack=q.crack+(q.gone=='time' and 38 or 70)
                if ours[id] then art.shed(ours[id],was,q.crack,q.seed) end
                if q.crack>1250 then hidden[id]=nil end
            elseif q.left==0 then drop(q,'time')
            elseif ours[id] and i(d(ours[id]+0x760)+0x54)<=0 then drop(q,'fallen') end
            q.warn=not q.gone and q.left<T.warn and 14+floor((T.warn-q.left)*.14) or 0
        end
        art.step(ours,hidden)
    end
    assert(game.script.on_tick(function()
        if not pending and not R.busy() then return end
        local ok,err=pcall(tick)
        if not ok then mod.log('Refraction error',err) pcall(lift) pcall(R.clear) hidden={} pending=nil end
    end))
    -- The party can be out of reach for a moment while a door opens.
    function R.here() missing=0 end
    function R.away()
        missing=missing+1
        if missing>T.lost and next(hidden) then R.clear() mod.log('Refraction left behind') end
    end
    -- Story scenes show everyone as they are. The minute waits for them.
    -- A new room raises the same flag while its picture wipes in: that is no scene.
    local function scene()
        if not event() then return false end
        local w=world()
        return not w or d(w.world+0x3760)==0
    end
    function R.frame() art.frame(hidden,missing>0 or scene()) end

    ------------------------------------------------------------------ spell
    -- GBK 折射
    local s={zh=string.char(213,219,201,228),en='Refraction',duration=1,id=rockfall.id,hudId=rockfall.id+7,
        cost=T.cost,rate=floor(1000/T.charge),T=T,refraction=R}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.record[0x2d4/4],s.record[0x2d8/4]=T.cost,s.rate
    s.record[0xac/4]=0x10000+135 -- extra cell of the private HUD sheet
    -- Distribute the 1000 charge units over the configured ticks.
    function s.pace(age)
        local per=1000/T.charge
        return floor((age+1)*per)-floor(age*per)
    end
    local chanting
    function s.cue(key)
        cue(key)
        if key=='charge' then art.gather(true) elseif key=='cancel' then art.gather(false) end
    end
    function s.aim() end
    function s.step() end
    function s.draw() end
    function s.launch(e)
        local b=e.b
        pending={floor((i(b+4)+i(b+12)/2)/100),floor((i(b+8)+i(b+16))/100)}
        R.stats.launched=true
    end
    mod.log('Refraction ready')
    return s
end
