-- Optional local voice tracks. One speaker, independent of the projectile,
-- ambience and impact pools. Only live game actions can request a line.
return function(mod,handle)
    local ffi=require('ffi')
    local m,snd=mod.mem,mod.game.sound
    local u,d,i=m.read_u16,m.read_u32,m.read_i32
    local V,clips,turn={},{},{}
    local path=mod.dir..'../../LouiseVoice/'
    local mode=mod.config and mod.config.get('voice_mode') or 1
    if mode~=2 and mode~=3 then mode=1 end
    local trace=io.open('louise-voice-trace.txt','rb')
    if trace then trace:close() end
    local function log(...) if trace then mod.log('Voice',...) end end
    local function read(key)
        local f=io.open(path..key..'.wav','rb')
        if not f then return end
        local wav=f:read(300001)
        f:close()
        -- Only one portable format. Reject damaged/mismatched headers before registration.
        if not wav or #wav<46 or #wav>300000 or wav:sub(1,4)~='RIFF'
            or wav:sub(9,16)~='WAVEfmt ' then return end
        local function n(p)
            local a,b,c,e=wav:byte(p,p+3)
            return a+256*(b+256*(c+256*e))
        end
        if n(5)+8~=#wav or n(17)~=16 or n(21)~=65537 or n(25)~=48000
            or n(29)~=96000 or n(33)~=1048578 or wav:sub(37,40)~='data'
            or n(41)+44~=#wav or #wav%2~=0 then return end
        return wav
    end
    local count=0
    local function load(key)
        if clips[key] then return end
        local wav=read(key)
        if not wav then return end
        local h=snd.add(wav,{voices=1})
        if h then clips[key]=h count=count+1 end
    end
    for _,key in ipairs({'rockfall','bedrock','glass','quake','peaks','sandstorm','bedrock2',
                         'barrier','rockfall2','gems','barrier2','peaks2','refraction','sandstorm2','uchoten'}) do
        load(key..'-start')
        load((key:gsub('2$',''))..'-call')
    end
    load('finale-call')
    for j=1,25 do load(('%02d'):format(j)) end
    -- Loader 0.2.4 has no sound.stop. During sound.play it temporarily places
    -- *its own* custom pool in slot 0. Observe only an exact resource/handle
    -- match inside our play call. Do not replace a slot, a stock voice or any PCM.
    local capture,pool,current
    local bufferType=ffi.typeof('void ***')
    local getStatus=ffi.typeof('long (__stdcall *)(void *, uint32_t *)')
    local stopBuffer=ffi.typeof('long (__stdcall *)(void *)')
    local status=ffi.new('uint32_t[1]')
    local function buffer(c)
        local p=c.pool
        if not p or u(p)~=1 or u(p+12)+65536~=c.id then return end
        local v=d(p+4)
        local w=v~=0 and d(v) or 0
        local b=w~=0 and d(w) or 0
        if b~=0 then return ffi.cast(bufferType,b) end
    end
    local function sounding(c)
        local b=buffer(c)
        if b and ffi.cast(getStatus,b[0][9])(b,status)==0 and bit.band(status[0],1)==1 then return b end
    end
    local function stop(why)
        if not current then return end
        local b=sounding(current)
        if b then
            ffi.cast(stopBuffer,b[0][18])(b)
            if trace then log('stop',current.key,why,sounding(current) and 1 or 0) end
        end
        current=nil
    end
    function V.mode() return mode end
    function V.set(v)
        if v~=1 and v~=2 and v~=3 then return end
        mode=v
        if current and (mode==3 or mode==2 and current.short) then stop('option') end
        if mod.config then mod.config.set('voice_mode',mode) end
        mod.log('Louise voice mode',mode)
    end
    local state={}
    local function say(key,kind,owner,trim)
        local id=clips[key]
        local short=key:match('^%d')~=nil
        if not id or mode==3 or mode==2 and short then return end
        if current and sounding(current) then
            if kind=='breath' or (kind=='attack' and (current.kind=='call' or current.kind=='finale'))
                or (current.kind=='ko' and kind~='ko') then return end
            stop(kind)
        end
        pool,capture=nil,id
        local ok,why=pcall(snd.play,id,trim or 0)
        capture=nil
        if not ok or not pool then
            if not V.warned then mod.log('Louise voice playback unavailable',key,tostring(why)) V.warned=true end
            return
        end
        current={id=id,key=key,pool=pool,kind=kind,owner=owner,short=short}
        if trace then log('play',key,kind,sounding(current) and 1 or 0,owner and owner.ai and 'ai' or 'field') end
    end
    -- Separate cycles keep consecutive attacks distinct without using the game RNG.
    local function nextTake(first,last)
        local k=turn[first] or first
        for _=first,last do
            local key=('%02d'):format(k)
            k=k==last and first or k+1
            if clips[key] then turn[first]=k return key end
        end
        return ''
    end
    function V.start(q)
        local k=q.spell.voiceKey
        say(k..'-start','start',q,k=='rockfall' and 0 or -180)
    end
    function V.cancel(q)
        if q and current and current.kind=='start' and current.owner==q then stop('cancel') end
    end
    function V.launch(q)
        local k=q.spell.voiceKey:gsub('2$','')
        if current and current.kind=='start' and current.owner==q then stop('release') end
        say(k..'-call','call',q,k=='rockfall' and 0 or -140)
    end
    function V.finale() say('finale-call','finale',nil,-110) end
    local heavy={lift='06',slam='07',sweep='08'}
    function V.attack(kind)
        if mode~=1 then return end
        say(heavy[kind] or nextTake(1,5),'attack',nil,heavy[kind] and -80 or -190)
    end
    function V.clear()
        if current then stop('leave') end
        if state.actor then state={} end
    end
    -- A real hit is resolved before choosing one reaction. Never play a block
    -- for a held direction, poison ticks, or a changed HP value alone.
    function V.contact(a,guarded,loss)
        if a==state.actor then state.hit={guard=guarded,loss=loss} end
    end
    local function tick(a,b,st,grid)
        local hp,ko,act=i(st+0x54),u(st+0x44e)~=0,u(b+72)
        if a~=state.actor or b~=state.body or grid~=state.grid then
            V.clear()
            state={actor=a,body=b,grid=grid,ko=ko,rest=0,delay=0}
        end
        local h=state.hit
        state.hit=nil
        state.delay=math.max(0,state.delay-1)
        if ko or hp<=0 then
            if not state.ko then
                stop('ko')
                say(nextTake(21,22),'ko')
                state.ko,state.rest=true,0
            elseif act==117 then
                state.rest=state.rest+1
                if state.rest==14 or state.rest==196 or state.rest==410 then
                    say(nextTake(23,25),'breath',nil,-190)
                end
            end
        elseif state.ko then
            if current and (current.kind=='ko' or current.kind=='breath') then stop('heal') end
            state.ko,state.rest=false,0
        elseif h and state.delay==0 and mode==1 then
            local key,kind
            if act>=108 and act<=112 then key,kind=nextTake(19,20),'fly'
            elseif h.guard and act~=98 and act~=99 then key,kind=nextTake(16,18),'block'
            elseif act==103 or act==104 or h.loss>=math.max(1,math.ceil(i(st+0x58)*.15)) then
                key,kind=nextTake(13,15),'hurt'
            elseif h.loss>0 or act==98 or act==99 then key,kind=nextTake(9,12),'hit' end
            if key then state.delay=16 say(key,kind,nil,-90) end
        end
    end
    local function watch()
        local w=mod.game.roster.world()
        if w and w.room~=0 and d(w.room+0x200c)~=0 then
            for j=0,7 do
                local p=d(w.room+0x4030+4*j)
                if p~=0 and d(p+0xa10)==handle and d(p+0x9e4)==1 then
                    local a=d(p+0xa14)
                    if a~=0 and d(a+0x1d8)==handle then
                        local b,st=d(a+64),d(a+0x760)
                        if b~=0 and st~=0 then return tick(a,b,st,d(w.world+0x1048)) end
                    end
                end
            end
        end
        V.clear()
    end
    if count>0 then
        local sys=assert(mod.sym.va('g_sys'))
        local slot=sys+(mod.va.en and 0x378 or 0x374)
        assert(mod.hook.typed(mod.sym.va('sfx_play'),'int __thiscall(uint32_t,uint16_t,int,int)',{
            pre=function(ctx)
                if not capture or ctx.args[1]~=sys or ctx.args[2]~=0 then return end
                local p=d(slot)
                if p~=0 and u(p)==1 and u(p+12)+65536==capture then pool=p end
            end
        }))
        assert(mod.game.script.on_tick(watch))
    end
    mod.log('Louise voice ready',count,'of 51 mode',mode)
    return V
end
