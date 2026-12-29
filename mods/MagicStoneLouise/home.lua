-- Louise at home. She waits by her desk in 210205. Talk to her to bring her along, talk to
-- her mother to leave her there. The game's own person and lines are used: this file only adds
-- a question after them, and puts her at the desk when the story of the day did not.
-- The member place (+0x9e4: 1 along, 2 away, 0 never) says where she is. Two story flags of
-- our own go into the save: RULES and HURT below.
-- Source text is UTF-8, emit GBK for Chinese and CP932 for Japanese.
return function(mod,LOUISE,cnFont,equip,growth)
    local ffi=require('ffi')
    local m,script=mod.mem,mod.game.script
    local d,u=m.read_u32,m.read_u16
    local H={}
    local HOME,MOTHER,GIRL=210205,210205101,900000011
    local DESK=102                              -- the marker the game itself stands her on
    local PET=100000104                         -- goes along, but can never be led
    local RULES=992200001                       -- 1: her level follows the rules of preview.48
    local HURT=992200002                        -- HP and MP when she was left at home
    local MATES={[100000101]=true,[100000102]=true,[100000103]=true}
    local TOP=23
    local story=mod.game.flags.story

    for _,sig in ipairs{
        'int __stdcall MultiByteToWideChar(unsigned,int,const char*,int,unsigned short*,int);',
        'int __stdcall WideCharToMultiByte(unsigned,int,const unsigned short*,int,char*,int,const char*,int*);'
    } do pcall(ffi.cdef,sig) end
    local function text(zh,en,jp)
        if mod.va.en then return en end
        if not cnFont then zh=assert(jp) end
        local w,b=ffi.new('unsigned short[256]'),ffi.new('char[512]')
        local n=ffi.C.MultiByteToWideChar(65001,8,zh,#zh,w,256)
        local len=ffi.C.WideCharToMultiByte(cnFont and 936 or 932,0,w,n,b,512,nil,nil)
        assert(n>0 and len>0,'home text')
        return ffi.string(b,len)
    end
    local T={
        ask=text('……要出门的话，我可以一起去。','If you are heading out, I could come along.','……お出かけなら、私も一緒に行くわ。'),
        come=text('让鲁伊泽加入','Bring Louise along','ルイーゼを仲間にする'),
        no=text('算了','Never mind','やめておく'),
        ready=text('好，等我把书收好。','All right, let me put my book away.','ええ、本を片付けるから待ってね。'),
        full=text('……现在人太多了，下次吧。','There are too many of us now. Next time.','……今は人数が多いわね。また今度。'),
        mother=text('要让鲁伊泽留在家里吗？','Shall Louise stay at home?','ルイーゼを家に残しますか？'),
        stay=text('让鲁伊泽留在家里','Leave Louise at home','ルイーゼを家に残す'),
        bye=text('那我先回去看书了。','Then I will go back to my book.','それじゃ、私は家で本を読むわね。'),
        alone=text('只有鲁伊泽一个人可不行，先找个能一起走的同伴吧。','Louise cannot be the only one. Find a companion first.','ルイーゼひとりでは出かけられません。仲間を探しましょう。')
    }

    local call=function(sig,at) return ffi.cast(sig,at) end
    local find=call('uint32_t (__thiscall *)(uint32_t,uint32_t)',mod.va.actor_by_handle)
    local place=call('uint32_t (__thiscall *)(uint32_t,uint32_t,int,int,int,int,int,int,int)',mod.va.scene_spawn_at_door)
    local unload=call('void (__stdcall *)(uint32_t)',mod.va.char_unload)
    local init=call('void (__thiscall *)(uint32_t,uint32_t,int,int,int,int,int)',mod.va.pslot_init)
    local create=call('uint32_t (__thiscall *)(uint32_t,int,uint32_t,uint32_t,int,int)',mod.va.member_create)
    local part=call('void (__thiscall *)(uint32_t,uint32_t,int)',mod.va.room_member_leave)
    local lead=call('void (__thiscall *)(uint32_t,uint32_t)',mod.va.room_leader_set)
    local formation=call('int (__thiscall *)(uint32_t)',mod.va.room_formation)

    local function address(p) return tonumber(ffi.cast('uintptr_t',p)) end
    local function world()
        local w=mod.game.roster.world()
        if w and w.room~=0 then return w.room,w.world end
    end
    local function member(room)
        for n=0,7 do
            local p=d(room+0x4030+4*n)
            if p~=0 and d(p+0xa10)==LOUISE then return p end
        end
    end
    local function along(room) local p=member(room) return p~=nil and d(p+0x9e4)==1 end
    local function vacant(room)
        for n=6,7 do
            local p=d(room+0x4030+4*n)
            if p~=0 and d(p+0xa10)==0 and d(p+0x9e4)==0 and d(p+4)==0 then return p end
        end
    end
    -- Somebody else who can take the lead.
    local function other(room)
        for n=0,7 do
            local p=d(room+0x4030+4*n)
            if p~=0 and d(p+0x9e4)==1 and d(p+0xa10)~=LOUISE and d(p+0xa10)~=PET
                and d(p+0xa14)~=0 and m.read_i32(p+0xa30+0x54)>0 and u(p+0xa30+0x44e)==0 then return p end
        end
    end
    local function girl(ev)
        local a=find(ev,GIRL)
        if a~=0 and d(a+0x1d0)~=0 then return a end
    end

    -- One Louise at a time: at the desk, or along.
    local shown,entered
    local function settle(ev,room)
        local with,here=along(room),girl(ev)
        shown=with
        if with then
            if here then unload(here) mod.log('home: she is along, desk empty') end
        elseif not here and d(ev)~=0 then
            local a=place(ev,GIRL,0,DESK,0,0,1,0,0)
            if a~=0 then mod.log('home: at her desk',d(a+0x1d8)) end
        end
    end

    local want
    local function ask(s,kind)
        local ev=address(s.ev)
        local room=world()
        if not room or d(room+0x4024)~=HOME then return end
        local function talker(a) return {actor=ffi.cast('void *',a)} end
        if kind=='join' then
            local a=girl(ev)
            if not a or along(room) then return end
            if not member(room) and not vacant(room) then s:say(T.full,talker(a)) return end
            s:say(T.ask,talker(a))
            if s:choose({T.come,T.no},{default=1})~=1 then return end
            s:say(T.ready,talker(a))
            want='join'
        else
            local a=find(ev,MOTHER)
            local p=member(room)
            if a==0 or not p or d(p+0x9e4)~=1 then return end
            if not other(room) then s:say(T.alone,talker(a)) return end
            s:say(T.mother,talker(a))
            if s:choose({T.stay,T.no},{default=2})~=1 then return end
            if d(p+0xa14)~=0 then s:say(T.bye,talker(d(p+0xa14))) end
            want='leave'
        end
    end

    -- Let the game finish the event first. Its lines and its story marks stay as they are.
    assert(mod.hook.typed(mod.sym.va('script_engine'),'int __thiscall(void *)',{        -- the loader's own signature, they share this entry
        pre=function(ctx)
            local ev=address(ctx.args[1])
            ctx.homeMode=d(ev+0x14)
            if ctx.homeMode==2 and d(ev+4)~=0 then ctx.homeWho=d(d(ev+4)+0x1d8) end
        end,
        post=function(ctx)
            local mode,who=ctx.homeMode,ctx.homeWho
            if mode~=0 and mode~=7 and not who then return end
            local room=world()
            if not room or d(room+0x4024)~=HOME then return end
            local r=tonumber(ctx.ret) or 0
            if r>0 and r<=6 then return end      -- leaving the room, or the game is closing
            if mode==7 then entered=false        -- the room is being built, see H.show
            elseif mode==0 then settle(address(ctx.args[1]),room)
            elseif who==GIRL then script.run(function(s) ask(s,'join') end,{what='Louise joins'})
            elseif who==MOTHER and along(room) then script.run(function(s) ask(s,'leave') end,{what='Louise stays'}) end
        end
    }))

    local function join(room,w,names,identify)
        local rl,leader=d(w+0x1044),d(room+0x200c)
        local a=d(leader+0xa14)
        local ev=d(w+0x1054)
        local p=member(room)
        local fresh=not p
        p=p or vacant(room)
        if not p then mod.log('home: no place left') return end
        local here,x,feet,side=girl(ev)
        if here then
            local b=d(here+0x40)
            if b~=0 then x,feet,side=m.read_i32(b+4),m.read_i32(b+8)+m.read_i32(b+0x10),u(b+0x2c) end
            unload(here)
        end
        local open=false
        for n=0,31 do local q=d(w+0x1160+4*n) if q~=0 and d(q+0x1d0)==0 then open=true break end end
        if not open then mod.log('home: too many people here') return end
        names(true)                               -- her field name must be ready before she is drawn
        if fresh then
            init(p,room,50010,1,LOUISE,1,8)      -- a beginner, whoever she joins
            story.set(RULES,1,0)
        else
            -- She is as she was. What she wore goes back on if it is still in the bag, and
            -- with it the HP and MP that only fit with the clothes on.
            local st=p+0xa30
            local hp,mp=story.get(HURT)
            if not hp then hp,mp=m.read_i32(st+0x54),m.read_i32(st+0x5c) end
            m.write_u32(p+0x9e4,1)               -- first: only for those along are the clothes counted
            local lost=equip.dress(room,p,equip.list(p),hp,mp)
            if m.read_i32(st+0x54)>hp then m.write_u32(st+0x54,hp) end      -- an inn may have healed her at home
            if m.read_i32(st+0x5c)>mp then m.write_u32(st+0x5c,mp) end
            m.write_u16(p+0x9e8,0)
            if lost>0 then mod.log('home: clothes gone from the bag',lost) end
            if m.read_i32(st+0x54)<=0 or u(st+0x44e)~=0 then      -- on her feet at least
                m.write_u32(st+0x54,math.max(1,m.read_i32(st+0x54)))
                m.write_u16(st+0x44e,0)
            end
        end
        identify(p)
        local t=create(rl,0,a,p,side or u(d(a+0x40)+0x2c),d(a+0x1dc))
        -- The game puts a new member inside the leader. She comes from her desk instead.
        local b=t~=0 and d(t+0x40) or 0
        if x and b~=0 then m.write_u32(b+4,x) m.write_u32(b+8,feet-m.read_i32(b+0x10)) end
        formation(room)
        mod.log('joined',p,t,t~=0 and d(t+0x1d8) or 0)
        return p
    end
    local function leave(room,cancel)
        local p=member(room)
        if not p or d(p+0x9e4)~=1 then return end
        if d(room+0x200c)==p then
            local to=other(room)
            if not to then mod.log('home: nobody else can lead') return end
            cancel()
            lead(room,to)
            if d(room+0x200c)==p then return end
        end
        local a=d(p+0xa14)
        story.set(HURT,m.read_i32(p+0xa84),m.read_i32(p+0xa8c))
        part(room,p,0)
        if a~=0 then unload(a) end
        formation(room)
        mod.log('stays home',d(p+0x9e4))
    end

    local function levels(p) return m.read_i32(p+0xa30+0xe4),m.read_i32(p+0xa30+0xdc),m.read_i32(p+0xa30+0xe0) end
    local function mates(room)
        local t={}
        for n=0,7 do
            local p=d(room+0x4030+4*n)
            if p~=0 and MATES[d(p+0xa10)] and (d(p+0x9e4)==1 or d(p+0x9e4)==2) then t[#t+1]=p end
        end
        return t
    end
    -- How far fighting can take her (+0xe0): as far as the best of the other three.
    local function reach(room,p)
        local top=0
        for _,q in ipairs(mates(room)) do
            local adv,_,cap=levels(q)
            top=math.max(top,math.min(TOP,adv+cap))
        end
        local adv,_,cap=levels(p)
        if top-adv>cap then m.write_u32(p+0xa30+0xe0,top-adv) end
    end
    -- Once for each loaded game: a Louise from before preview.48 has no RULES flag. She
    -- joined too low, so she catches up with the highest of the other three, never down.
    local looked=false
    local function older(room,p)
        if looked then return end
        looked=true
        if (story.get(RULES) or 0)~=0 then return end
        local goal,adv=0
        for _,q in ipairs(mates(room)) do
            local a,c=levels(q)
            if a+c>goal then goal,adv=a+c,a end
        end
        if goal==0 then mod.log('home: older save, nobody to go by') return end
        goal=math.min(TOP,goal)
        local a,c=levels(p)
        if a+c<goal then growth.lift(p,math.min(adv,goal),goal) end
        story.set(RULES,1,0)
        mod.log('home: older save, level',a+c,'->',math.max(a+c,goal))
    end
    function H.away() looked,entered=false,false end      -- the title screen: another game may follow
    -- On the first frame of the room, still black. Its opening event comes when it is all in sight.
    function H.show()
        local room,w=world()
        if not room then return end
        if d(room+0x4024)~=HOME then entered=false return end
        if entered then return end
        local ev=d(w+0x1054)
        settle(ev,room)
        entered=along(room) or girl(ev)~=nil
    end

    -- Every frame, before the party is read. free = nothing else has the game.
    -- Members never come and go inside a conversation.
    function H.frame(free,names,identify,cancel)
        if not free then return end
        local room,w=world()
        if not room then return end
        local p=member(room)
        if p and (d(p+0x9e4)==1 or d(p+0x9e4)==2) then older(room,p) reach(room,p)
        elseif not p then looked=true end        -- nobody yet: whoever joins is new
        if p and d(p+0x9e4)==1 and story.get(HURT) then story.set(HURT,0,0) end
        local job=want want=nil
        if job=='join' and not along(room) then join(room,w,names,identify)
        elseif job=='leave' then leave(room,cancel) end
        if d(room+0x4024)~=HOME then shown=nil
        elseif shown~=nil and shown~=along(room) then settle(d(w+0x1054),room) end
    end
    H.settle,H.member,H.along=settle,member,along
    return H
end
