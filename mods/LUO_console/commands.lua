-- What every command does. No drawing here. Runs on the game's own thread (mod.on_frame).
-- Japanese Special Edition 2.0002j.
local mod,names,clock,boxes,va,T3=...
local L,show=T3.L,T3.show
local ffi=require('ffi')
local mem,game,fs=mod.mem,mod.game,mod.fs
local d,i,u,w32=mem.read_u32,mem.read_i32,mem.read_u16,mem.write_u32
local floor,min,max=math.floor,math.min,math.max

local C={list={},by={},toggles={},scenes={},marks={},dirty=false}
local S={frozen={},dummies={},ails={},left={}}        -- what is going on right now, gone when the game closes
C.state=S
boxes=boxes(mod,S,va)
local WHO={{100000101,'尔茄','eq'},{100000102,'萨娜','sn'},{100000103,'史黛拉','sdl'},{100000104,'茜枫','qf'},{100050220,'鲁伊泽','lyz'}}
local NAME={} for _,r in ipairs(WHO) do NAME[r[1]]=r[2] end
local function whois(id) return NAME[id] and show('who',id) or tostring(id) end
C.who=WHO T3.also('who',WHO)
local AREA={} for _,r in ipairs(names.area) do AREA[r[1]]=r[2] end
local MOB={} for _,k in ipairs{'mob','boss','maze'} do for _,r in ipairs(names[k]) do MOB[r[1]]=r[2] end end
local ITEM={} for _,r in ipairs(names.item) do ITEM[r[1]]=r[2] end
C.MOB,C.ITEM,C.AREA=MOB,ITEM,AREA
local function mobname(code) return MOB[code] and show('mob',code) or tostring(code) end
C.mobname=mobname
local same=T3.same                            -- a word the user gave, against a name in any language

local function fail(why) error({say=why},0) end

-- The party and the room ------------------------------------------------------------------
local function world() local w=game.roster.world() if w and w.room and w.room~=0 then return w end end
local function room() local w=world() return w and w.room or fail(L'现在不在游戏场景里') end
local function area() local m=game.map.get() return m and m.area end
C.area=area
function C.where(key) local n=floor((key or 0)/1000) return AREA[n] and show('area',n) or L'未命名地区' end
local function hpcap(s) return i(s+0x58)+i(s+0x84)+i(s+0x9c) end
local function mpcap(s) return i(s+0x60)+i(s+0x88)+i(s+0xa0) end
-- all: also those who have been in the party and are away (2 at +0x9e4; 0 is an empty place).
function C.party(all)
    local w=world() if not w then return {} end
    local out,lead={},d(w.room+0x200c)
    for k=0,7 do
        local slot=d(w.room+0x4030+4*k)
        local there=slot~=0 and d(slot+0x9e4) or 0
        if there==1 or all and there==2 and NAME[d(slot+0xa10)] then
            local a,s=d(slot+0xa14),slot+0xa30
            local id=d(slot+0xa10)
            out[#out+1]={slot=slot,actor=a,s=s,id=id,name=whois(id),lead=slot==lead,away=there==2,
                hp=i(s+0x54),hpcap=hpcap(s),mp=i(s+0x5c),mpcap=mpcap(s),
                poison=u(s+0x458)>100,ko=u(s+0x44e)~=0,level=i(s+0xdc)+i(s+0xe4)}
        end
    end
    return out
end
-- The player is walking about: no event, no menu, no warp under way.
local function free()
    local w=world() if not w then return false end
    local loop=d(w.world+0x1044)
    return loop~=0 and u(loop+0x2c)==0 and d(loop+0x14)==0 and d(loop+0x20)~=1 and d(w.world+0x3760)==0
end
C.free=free
local function field() room() if not free() then fail(L'对话、菜单或传送中，先等它结束') end end
local function pick(w)
    local all=C.party()
    if #all==0 then fail(L'现在不在游戏场景里') end
    if not w or w=='all' or w=='全队' then return all end
    if w=='me' or w=='操控' then for _,m in ipairs(all) do if m.lead then return {m} end end end
    for _,r in ipairs(WHO) do if same('who',r,w) then
        for _,m in ipairs(all) do if m.id==r[1] then return {m} end end
        fail(L('%s不在队伍里',whois(r[1])))
    end end
    fail(L('没有这个队员：%s',w))
end

local function hostile(a)
    local w=world() if not w then return false end
    local lead=d(w.room+0x200c)
    lead=lead~=0 and d(lead+0xa14) or 0
    if lead==0 or a==0 then return false end
    local x,y=i(a+0x1dc),i(lead+0x1dc)
    return x~=0 and y~=0 and (x~=y or x==3)
end
local function foes()
    local out={}
    for _,v in ipairs(game.actors.list() or {}) do if not v.party and hostile(v.ptr) then
        v.s=d(v.ptr+0x760) v.name=mobname(v.code) out[#out+1]=v
    end end
    return out
end
C.foes=foes

-- Words to numbers ------------------------------------------------------------------------
local function number(word,default,lo,hi)
    if word==nil then return default or fail(L'少一个数字') end
    local n=tonumber(word) if not n or n~=n then fail(L('不是数字：%s',word)) end
    n=floor(n) if n<(lo or n) or n>(hi or n) then fail(L('数字要在 %s 到 %s 之间',lo,hi)) end
    return n
end
-- "50%" of a cap, or a plain number.
local function amount(word,cap)
    local p=word and word:match('^(%d+)%%$')
    return max(0,min(cap,p and floor(cap*tonumber(p)/100) or number(word)))
end
-- kind: which list of names; what: the same in words, for the messages.
local function look(kind,rows,w,what)
    what=L(what)
    if not w then fail(L('少一个%s',what)) end
    local n=tonumber(w)
    for _,r in ipairs(rows) do if r[1]==n then return r end end
    for _,r in ipairs(rows) do if same(kind,r,w,true) then return r end end
    local hit
    for _,r in ipairs(rows) do if r[3]==w:lower() then
        if hit then fail(L('%s 有好几个，用 Tab 挑一个',w)) end hit=r
    end end
    return hit or fail(L('没有这个%s：%s',what,w))
end
-- The story fights: the room, and what the game's own scripts ask of the story before they start one.
-- 100100101 is the chapter. Read out of the room scripts, each checked against the room table.
-- The scripts are only asked while the main story is on: 1010 at SCENARIO, which every room reads as it loads.
-- The extra scenario of this edition is 1032 there.
local SCENARIO,MAIN=0x4104,1010
local ARENA={
    {100171,245190,{{100100101,400},{101245103,0}}},
    {100175,250180,{{100100101,1000},{102250101,10}}},
    {59993,290170,{{100100101,1130},{102290101,100}}},
    {100176,320165,{{100100101,1140},{102100105,40}}},
    {100177,260215,{{100100101,1200},{102100106,30}}},
    {100178,350190,{{100100101,1310},{102100107,60}}},
    {100183,370200,{{100100101,1320},{102360101,100},{102370101,1}}},
    {100184,380120,{{100100101,1320},{102380101,10}}},
    {100191,400190,{{100100101,1430},{102100108,100}},'往前走就会开始'},
    {100185,410230,{{100100101,1500},{102100109,50}}},
    {100173,450210,{{100100101,1610},{102450101,0}}},
    {100180,450320,{{100100101,1610},{102100111,30},{102450103,1}}},
}
local AILS={{8,'冰冻','bd'},{2,'麻痹','mb'},{3,'混乱','hl'},{5,'睡眠','sm'},{7,'降防','jf'}}
C.ails=AILS T3.also('ail',AILS)
C.rows={mob={},ail=AILS,arena={},boss={},item=names.item,area=names.area,who=WHO}
for _,k in ipairs{'boss','maze'} do for _,r in ipairs(names[k]) do table.insert(C.rows.boss,r) end end
for _,r in ipairs(names.mob) do table.insert(C.rows.mob,r) end
for _,r in ipairs(C.rows.boss) do table.insert(C.rows.mob,r) end
for _,a in ipairs(ARENA) do for _,r in ipairs(C.rows.boss) do if r[1]==a[1] then
    C.rows.arena[#C.rows.arena+1]={r[1],r[2],r[3],room=a[2],set=a[3],note=a[4]} break
end end end

-- Save files ------------------------------------------------------------------------------
function C.backup()
    local from,name=fs.game_dir..'user',os.date('%Y%m%d-%H%M%S')
    local root,n=fs.game_dir..'user-backup\\',1
    local files=fs.list(from) or fail(L'找不到存档文件夹')
    local day=name
    while fs.exists(root..name) do n=n+1 name=day..'-'..n end
    local to=root..name
    n=0
    for _,f in ipairs(files) do if not f.dir and not f.name:lower():find('%.tmp$') then
        local data=fs.read(from..'\\'..f.name)
        if not data or not fs.write(to..'\\'..f.name,data) or fs.read(to..'\\'..f.name)~=data then
            fail(L('备份失败：%s，命令没有执行',f.name))
        end
        n=n+1
    end end
    if n==0 then fail(L'存档文件夹是空的，没有可备份的') end
    S.backup=name
    return name,n
end
function C.backups()
    local out={}
    for _,f in ipairs(fs.list(fs.game_dir..'user-backup') or {}) do if f.dir then table.insert(out,1,f.name) end end
    return out
end

-- Warping ---------------------------------------------------------------------------------
local function here() local w=game.coordinates.target() return w and {room=area(),x=w.x,y=w.y} end
-- Nothing can finish while the world stands still.
local function resume() if S.paused then S.paused=nil S.steps=0 clock.speed(S.speed or 1) end end
local function warp(key,x,y)
    field()
    resume()
    local from=here()
    local ok,why=game.map.warp(key,0,true)
    if not ok then fail(tostring(why):find('map data') and L'这个房间没有地图数据，进不去' or tostring(why):find('no room') and L('没有这个房间：%s',key) or L'现在不能传送') end
    S.prev=from
    S.move={room=key,x=x,y=y,left=1200,settle=20}
end
local function moving() return S.move~=nil end

-- Monsters --------------------------------------------------------------------------------
local held=false
local think={}
-- The order it gave itself last (walk, jump, attack) is carried out every tick until the next thought.
local ORDER=0x14874
local function halt(a)
    for k=0,24,4 do w32(a+ORDER+k,0) end
    mem.write_u16(a+ORDER+28,0)
end
local function hold()
    if held then return end
    assert(mod.hook.typed(va.actor_ai,'int __thiscall(uint32_t,int,uint32_t,int)',{pre=function(ctx)
        local a=ctx.args[1]
        if S.frozen[a] or S.noai and think[a] then
            if ctx.args[2]==0 then halt(a) end      -- a scene moves its own actors
            ctx.blocked=true ctx.ret=0
        end
    end}))
    held=true
end
local function spawn(code,count,still)
    field()
    local slots={}
    for k=1,count do
        local slot,why=game.actors.spawn(code,{dx=7000+(k-1)*3600})
        if not slot then
            if k==1 then fail(tostring(why):find('slot') and L'房间里角色满了（最多 32 个）' or L('刷不出来：%s',tostring(why))) end
            break
        end
        slots[#slots+1]=slot
    end
    if still then
        hold()
        for _,v in ipairs(game.actors.list()) do for _,n in ipairs(slots) do if v.slot==n then
            local s=d(v.ptr+0x760)
            if s~=0 then w32(s+0x58,99999) w32(s+0x54,99999) end
            S.frozen[v.ptr]=v.code
            S.dummies[#S.dummies+1]={ptr=v.ptr,code=v.code,last=hpcap(s),hit=0,total=0,hits=0,age=0}
        end end end
    end
    return #slots
end

-- Scenes and marks, in a text file the user may edit --------------------------------------
local FILE=fs.game_dir..'LUO_console.txt'
local STOCK={
    {'翼龙战',{'warp 235110','heal','boss Wyvern'}},
    {'四只靶子',{'warp 235110','heal','dummy Green_Slime 4'}},
    {'中毒测名牌',{'heal','hp 40%','poison on'}},
}
local function store()
    local t={L'# LUO_console：场景和地点。可以用记事本改，存成 UTF-8。',L'# [场景 名字] 下面每行一条命令；地点 名字 房间 x y',''}
    for _,m in ipairs(C.marks) do t[#t+1]=(L'地点'..' %s %d %d %d'):format(m.name,m.room,m.x,m.y) end
    for _,s in ipairs(C.scenes) do t[#t+1]='' t[#t+1]='['..L'场景'..' '..s[1]..']' for _,l in ipairs(s[2]) do t[#t+1]=l end end
    if not fs.write(FILE,table.concat(t,'\r\n')..'\r\n') then fail(L'写不进 LUO_console.txt') end
end
local function restore()
    local text=fs.exists(FILE) and fs.read(FILE)
    if not text then for _,s in ipairs(STOCK) do C.scenes[#C.scenes+1]=s end return end
    text=text:gsub('^\239\187\191','')
    local open
    for line in text:gmatch('[^\r\n]+') do
        line=line:match('^%s*(.-)%s*$')
        local scene,name,r,x,y
        for _,w in ipairs{'场景','scene','シーン'} do scene=scene or line:match('^%['..w..'%s+(.-)%]$') end
        for _,w in ipairs{'地点','mark','場所'} do if not name then name,r,x,y=line:match('^'..w..'%s+(%S+)%s+(%d+)%s+(%-?%d+)%s+(%-?%d+)$') end end
        if line=='' or line:sub(1,1)=='#' then
        elseif scene then open={scene:gsub('%s',''),{}} C.scenes[#C.scenes+1]=open
        elseif name then C.marks[#C.marks+1]={name=name,room=tonumber(r),x=tonumber(x),y=tonumber(y)}
        elseif open then open[2][#open[2]+1]=line end
    end
end
restore()

-- The commands ----------------------------------------------------------------------------
-- args: what each word is, for the suggestions. save: it ends up in the save file.
-- touch: it changes the running game, so a backup is made first all the same.
local function add(name,args,help,o,fn)
    local c={name=name,args=args,help=help,fn=fn} for k,v in pairs(o) do c[k]=v end
    C.list[#C.list+1]=c C.by[name]=c
end
local T,V,Q={touch=true},{save=true},{}
local function flip(key,word,on,off)
    local v if word=='on' then v=true elseif word=='off' then v=false else v=not S[key] end
    S[key]=v or nil
    return v and on or off
end

add('heal',{'who'},'生命、MP 补满，解毒',T,function(a)
    local n=0
    for _,m in ipairs(pick(a[1])) do if not m.ko then
        w32(m.s+0x54,m.hpcap) w32(m.s+0x5c,m.mpcap) mem.write_u16(m.s+0x458,0) n=n+1
    end end
    return L('补满了 %s 人',n)
end)
add('god',{'onoff'},'无敌：每帧补满生命',T,function(a) room() return flip('god',a[1],L'无敌开',L'无敌关') end)
add('mp',{'onoff'},'MP 不减',T,function(a) room() return flip('mp',a[1],L'MP 不减开',L'MP 不减关') end)
-- The character mod may initialize later than the console.
function C.louise() return package.loaded.MagicStoneLouiseAPI end
add('unlock',{'onoff'},'鲁伊泽全技能解锁',{},function(a)
    local api=C.louise()
    if not api then fail(L'未加载新版鲁伊泽') end
    local on=not api.all()
    if a[1]=='on' then on=true elseif a[1]=='off' then on=false end
    api.set(on)
    return on and L'鲁伊泽全技能解锁开' or L'鲁伊泽全技能解锁关'
end)
add('run',{'scene'},'一键场景',{},function(a)
    if S.queue then fail(L'上一个场景还没跑完') end
    for _,s in ipairs(C.scenes) do if a[1] and T3.plain(s[1],a[1]) then S.queue={name=s[1],k=1,lines=s[2]} return L('场景：%s',L(s[1])) end end
    fail(a[1] and L('没有这个场景：%s',a[1]) or L'少一个场景名')
end)
add('rec',{'text'},'录制场景：rec 名字 开始，再输 rec 结束',{},function(a)
    if S.rec then
        local r=S.rec S.rec=nil
        if #r[2]==0 then return L'没录到命令，没有保存' end
        for k,s in ipairs(C.scenes) do if s[1]==r[1] then table.remove(C.scenes,k) break end end
        C.scenes[#C.scenes+1]=r store()
        return L('存好场景 %s，共 %s 条',r[1],#r[2])
    end
    S.rec={a[1] or 'scene'..#C.scenes+1,{}}
    return L('开始录制 %s，再点一次结束',S.rec[1])
end)

add('lvup',{'num','who'},'升级：lvup 级数 队员',V,function(a)
    field()
    local n=number(a[1],1,1,22)
    local who=pick(a[2] or 'me')
    local up=ffi.cast('void (__thiscall *)(uint32_t,int,int,int)',va.tm_41d780)
    local t={}
    for _,m in ipairs(who) do
        local before=m.level
        local goal=min(23,before+n)
        if goal>before then up(m.slot,0,goal,i(m.s+0xe0)) end
        t[#t+1]=m.name..' '..before..'→'..i(m.s+0xdc)+i(m.s+0xe4)
    end
    return table.concat(t,L'，')
end)
-- One exact level, up or down: the row of the game's own growth table, no dice.
local function growth(code,level)
    local at=va.stat_table
    for k=0,399 do
        local c=d(at+0xdc*k) if c==0 then return end
        if c==code and d(at+0xdc*k+4)==level then return at+0xdc*k end
    end
end
add('lv',{'num','who'},'直接到某一级，也能降：lv 等级 队员',V,function(a)
    field()
    local goal=number(a[1],nil,1,23)
    local learn=ffi.cast('int (__thiscall *)(uint32_t,int,int)',va.member_skills_learn)
    local refresh=ffi.cast('int (__thiscall *)(uint32_t,int)',va.char_skills_refresh)
    local t={}
    for _,m in ipairs(pick(a[2] or 'me')) do
        local s,code=m.s,d(m.slot+4)
        local row=growth(code,goal)
        if not row then t[#t+1]=L('%s没有 %s 级的成长数据',m.name,goal)
        else
            -- The level is the sum of two; the one won in fights keeps as much as fits.
            local fight=max(0,min(i(s+0xdc),goal-1))
            w32(s+0xdc,fight) w32(s+0xe4,goal-fight) w32(s+0xec,0)
            for k=1,6 do w32(s+0x54+(k==1 and 4 or k==2 and 12 or 4+4*k),d(row+4+4*k)) end
            w32(s+0xf0,d(row+32))
            if not m.ko then w32(s+0x54,hpcap(s)) w32(s+0x5c,mpcap(s)) end
            if goal>m.level then learn(m.slot,code,goal) if m.actor~=0 then refresh(m.actor,0) end end
            t[#t+1]=m.name..' '..m.level..'→'..goal
        end
    end
    return table.concat(t,L'，')
end)
add('status',{'who','ail','num'},'异常状态：status 队员 名称 秒数，队员写“怪物”就是全部怪物',T,function(a)
    room()
    local all,name,beasts={},a[1] or fail(L'少一个队员名')
    if name=='怪物' or name=='敵' or name:lower()=='foes' then beasts=true for _,v in ipairs(foes()) do all[#all+1]={actor=v.ptr,s=v.s} end
        if #all==0 then fail(L'房间里没有怪物') end
    else all=pick(name) end
    if a[2]=='off' or a[2]=='解除' then
        for _,m in ipairs(all) do if m.s~=0 then S.ails[m.s]=nil
            for _,r in ipairs(AILS) do mem.write_u16(m.s+0x44c+2*r[1],0) end
        end end
        return L'解除了异常状态'
    end
    local r=look('ail',AILS,a[2],'状态名')
    local n=number(a[3],5,1,60)
    local inflict=ffi.cast('int (__thiscall *)(uint32_t,int,int)',va.char_status_inflict)
    local done=0
    for _,m in ipairs(all) do if m.actor~=0 and m.s~=0 and not m.ko then
        inflict(m.actor,r[1],r[1]==7 and 20 or 0)
        -- The game cures the party as soon as no foe is near. Held here for the whole time.
        S.ails[m.s]={st=r[1],actor=m.actor,ms=n*1000} done=done+1
    end end
    if done==0 then fail(L'没有能中状态的') end
    return L(beasts and '%s 只怪物%s %s 秒' or '%s 人%s %s 秒',done,show('ail',r[1]),n)
end)
add('chant',{'onoff'},'操控的队员一吟唱就蓄满',T,function(a) room() return flip('chant',a[1],L'瞬间吟唱开',L'瞬间吟唱关') end)
add('hp',{'num','who'},'设生命：hp 1 或 hp 50% 队员',T,function(a)
    local t={}
    for _,m in ipairs(pick(a[2])) do local v=max(1,amount(a[1],m.hpcap)) w32(m.s+0x54,v) t[#t+1]=m.name..' '..v end
    return L'生命'..' '..table.concat(t,L'，')
end)
add('mpset',{'num','who'},'设 MP：mpset 0 或 mpset 50% 队员',T,function(a)
    local t={}
    for _,m in ipairs(pick(a[2])) do local v=amount(a[1],m.mpcap) w32(m.s+0x5c,v) t[#t+1]=m.name..' '..v end
    return 'MP '..table.concat(t,L'，')
end)
add('poison',{'onoff','who'},'中毒或解毒',T,function(a)
    local all=pick(a[2])
    local on if a[1]=='on' then on=true elseif a[1]=='off' then on=false else on=not all[1].poison end
    for _,m in ipairs(all) do mem.write_u16(m.s+0x458,on and 1000 or 0) end
    return on and L'中毒' or L'解毒'
end)
local PET=100000104                           -- goes along, but the game never lets her be led
local function lead(m)
    S.leading=true
    ffi.cast('void (__thiscall *)(uint32_t,uint32_t)',va.room_leader_set)(room(),m.slot)
    S.leading=nil
end
local function formation() ffi.cast('int (__thiscall *)(uint32_t)',va.room_formation)(room()) end
add('lead',{'who'},'切换操控的队员',T,function(a)
    field()
    local m=pick(a[1] or fail(L'少一个队员名'))
    if #m~=1 then fail(L'只能选一个队员') end
    m=m[1]
    if m.lead then return L('已经在操控%s',m.name) end
    if m.id==PET then fail(L('%s不能操控',m.name)) end
    if m.actor==0 or m.hp<=0 or m.ko then fail(L('%s倒下了，不能操控',m.name)) end
    lead(m) formation()
    return L('操控%s',m.name)
end)
-- Leaving and coming back. The game keeps a member who is away in the same place, marked 2, with level,
-- skills and a list of what was worn. room_member_leave is its own way out; it takes the clothes off into that list.
local function leave(m)
    if m.lead then
        for _,o in ipairs(C.party()) do if o.slot~=m.slot and o.id~=PET and o.actor~=0 and o.hp>0 and not o.ko then lead(o) break end end
        if d(room()+0x200c)==m.slot then fail(L'没有别的能站着操控的队员，先补满或加入一个') end
    end
    S.left[m.id]={m.hp,m.mp}
    ffi.cast('void (__thiscall *)(uint32_t,uint32_t,int)',va.room_member_leave)(room(),m.slot,0)
    for _,v in ipairs(game.actors.list() or {}) do if v.ptr==m.actor then
        local ok,why=game.actors.remove(v.slot) if not ok then mod.log('kick: '..tostring(why)) end
    end end
end
-- The game's own way in also lifts everybody to the level of the story, and dresses only the
-- four it knows. So the clothes go back here, and the rest is what a room does for each member as it loads.
local function join(m)
    local r,at=room(),nil
    for _,o in ipairs(C.party()) do if o.lead then at=o.actor end end
    if not at or at==0 then fail(L'现在没有操控的队员') end
    local w,open=world().world,false
    for k=0,31 do local p=d(w+0x1160+4*k) if p~=0 and d(p+0x1d0)==0 then open=true end end
    if not open then fail(L'场上人物满了，先清掉怪物') end
    local lost=0
    for k=0,min(16,u(m.slot+0x9e8))-1 do
        local id,on=d(m.slot+0x9ec+4*k),false
        for n=0,u(r+0x4010)-1 do
            local it=r+0x2010+16*n
            if d(it)==id and d(it+4)==0 and mem.read_u8(it+10)==0 then w32(it+4,m.id) on=true break end
        end
        if not on then lost=lost+1 end
    end
    mem.write_u16(m.slot+0x9e8,0)
    for k=0,17 do mem.write_u16(m.s+0x44c+2*k,0) end
    -- Loading lifts whoever is away to the level of the story. The pet has no growth past 1: only her number moved.
    if m.id==PET and not growth(d(m.slot+4),m.level) then w32(m.s+0xdc,0) w32(m.s+0xe4,1) w32(m.s+0xec,0) w32(m.s+0xf0,0) end
    if m.hp<=0 then w32(m.s+0x54,1) end
    w32(m.slot+0x9e4,1)
    ffi.cast('uint32_t (__thiscall *)(uint32_t,int,uint32_t,uint32_t,int,int)',va.member_create)(d(w+0x1044),0,at,m.slot,u(d(at+0x40)+0x2c),d(at+0x1dc))
    ffi.cast('void (__thiscall *)(uint32_t,int)',va.room_stats_refresh)(r,1)
    local was=S.left[m.id] S.left[m.id]=nil
    if m.hp<=0 then w32(m.s+0x54,hpcap(m.s))
    elseif was then w32(m.s+0x54,min(was[1],hpcap(m.s))) w32(m.s+0x5c,min(was[2],mpcap(m.s))) end
    return lost
end
local function away(w)
    local out={} for _,m in ipairs(C.party(true)) do if m.away then out[#out+1]=m end end
    if not w or w=='all' or w=='全队' then return out end
    for _,r in ipairs(WHO) do if same('who',r,w) then
        for _,m in ipairs(C.party(true)) do if m.id==r[1] then return m.away and {m} or fail(L('%s已经在队伍里',m.name)) end end
        fail(L('这个进度里%s还没入过队，加不进来',whois(r[1])))
    end end
    fail(L('没有这个队员：%s',w))
end
add('kick',{'who'},'踢出队伍：等级、技能、装备都留着，join 加回来',V,function(a)
    field()
    local m=pick(a[1] or fail(L'少一个队员名'))
    if #m~=1 then fail(L'一次踢一个，只留一人用 solo') end
    m=m[1]
    local n=0 for _,o in ipairs(C.party()) do if o.id~=PET and o.id~=m.id then n=n+1 end end
    if n==0 then fail(L'至少要留一个能操控的队员') end
    leave(m) formation()
    return L('%s离队了，装备先放回背包',m.name)
end)
add('join',{'who'},'加入队伍：join 队员，join all 全部加回来',V,function(a)
    field()
    local t,names,lost=away(a[1]),{},0
    if #t==0 then return L'人都在队伍里' end
    for _,m in ipairs(t) do lost=lost+join(m) names[#names+1]=m.name end
    formation()
    return L('%s入队了',table.concat(names,L'、'))..(lost>0 and L('，有 %s 件原来的装备找不到，没穿回去',lost) or '')
end)
add('solo',{'who'},'单角色队伍：只留这一个，不在队里就先加入',V,function(a)
    field()
    local w=a[1] or fail(L'少一个队员名')
    local m
    for _,r in ipairs(WHO) do if same('who',r,w) then
        if r[1]==PET then fail(L('%s不能操控，不能单独留下',whois(r[1]))) end
        for _,o in ipairs(C.party(true)) do if o.id==r[1] then m=o end end
    end end
    m=m or pick(w)[1]
    if m.away then join(m) end
    for _,o in ipairs(C.party()) do if o.id==m.id then m=o end end
    if m.hp<=0 or m.ko then fail(L('%s倒下了，先换个站着的',m.name)) end
    if not m.lead then lead(m) end
    for _,o in ipairs(C.party()) do if o.id~=m.id then leave(o) end end
    formation()
    return L('队里只剩%s',m.name)
end)

add('spawn',{'mob','num'},'在面前刷怪：spawn 名字 数量',T,function(a)
    local r=look('mob',C.rows.mob,a[1],'怪物名')
    return L('刷出%s %s 只',mobname(r[1]),spawn(r[1],number(a[2],1,1,16)))
end)
add('boss',{'boss'},'刷 Boss（骷髅军曹一次两只）',T,function(a)
    local r=look('mob',C.rows.boss,a[1],' Boss')
    return L('刷出%s %s 只',mobname(r[1]),spawn(r[1],(r[1]==100173 or r[1]==100174) and 2 or 1))
end)
add('ai',{'onoff'},'怪物行动开关',T,function(a)
    room() hold()
    if a[1]=='on' then S.noai=nil elseif a[1]=='off' then S.noai=true else S.noai=not S.noai or nil end
    return S.noai and L'怪物全部停住' or L'怪物恢复行动'
end)
add('mhp',{'num'},'设全部怪物的生命：mhp 1 或 mhp 10%',T,function(a)
    room() local n=0
    for _,v in ipairs(foes()) do if v.s~=0 and not S.frozen[v.ptr] then w32(v.s+0x54,max(1,amount(a[1],hpcap(v.s)))) n=n+1 end end
    if n==0 then fail(L'房间里没有怪物') end
    return L('改了 %s 只怪物的生命',n)
end)
add('dummy',{'mob','num'},'刷不动、打不死的靶子，显示伤害',T,function(a)
    local r=a[1] and look('mob',C.rows.mob,a[1],'怪物名') or {51010,show('mob',51010)}
    return L('放好%s靶子 %s 只',mobname(r[1]),spawn(r[1],number(a[2],1,1,8),true))
end)
local lethal
add('onehit',{'onoff'},'一击必杀：打中就死，经验和掉落照常',V,function(a)
    room()
    if not lethal then
        -- The blow lands as the game works it out, on a foe with one point left. A blow that does nothing gives the rest back.
        assert(mod.hook.typed(va.char_take_hit,'int __thiscall(uint32_t)',{pre=function(ctx)
            local c=ctx.args[1]
            if not S.onehit or S.frozen[c] or not hostile(c) then return end
            local s=d(c+0x760) if s==0 then return end
            local hp=i(s+0x54)
            if hp>1 then ctx.hp,ctx.s=hp,s w32(s+0x54,1) end
        end,post=function(ctx)
            if ctx.hp and i(ctx.s+0x54)>0 then w32(ctx.s+0x54,ctx.hp) end
        end}))
        lethal=true
    end
    return flip('onehit',a[1],L'一击必杀开',L'一击必杀关')
end)
add('clear',{},'清掉房间里的怪物',T,function()
    room() local n=0
    for _,v in ipairs(foes()) do if game.actors.remove(v.slot) then n=n+1 end end
    S.frozen,S.dummies={},{}
    return L('清掉 %s 只',n)
end)

add('warp',{'room'},'传送到房间：warp 235110，或地区名',T,function(a)
    if not a[1] then fail(L'少一个房间号') end
    local key=tonumber(a[1])
    if not key or key<1000 then
        local r=look('area',names.area,a[1],'地区名')
        for _,v in ipairs(game.map.rooms() or {}) do if v.loadable and floor(v.key/1000)==r[1] then key=v.key break end end
        if not key or key<1000 then fail(L('%s没有能进的房间',show('area',r[1]))) end
    end
    warp(key) return L('传送到%s %s',C.where(key),key)
end)
add('arena',{'arena'},'去真正的 Boss 战：改剧情标记，再传送到那个房间',{save=true,ask=true},function(a)
    local r=look('mob',C.rows.arena,a[1],' Boss')
    field()
    for _,f in ipairs(r.set) do
        local _,second=game.flags.story.get(f[1])
        local ok,why=game.flags.story.set(f[1],f[2],second or 0)
        if not ok then fail(L('剧情标记改不了：%s',tostring(why))) end
    end
    warp(r.room)
    local at=room()+SCENARIO
    if i(at)~=MAIN then S.scenario=i(at) w32(at,MAIN) end
    -- The story after a win waits for ever on a girl who is not there.
    local here,lack={},{}
    for _,m in ipairs(C.party()) do here[m.id]=true end
    for _,n in ipairs{100000101,100000102,100000103} do if not here[n] then lack[#lack+1]=whois(n) end end
    return L('去打%s（%s）',mobname(r[1]),r.room)..(r.note and L'，'..L(r.note) or '')
        ..(#lack>0 and L('。队里缺%s，打赢后剧情可能停住，停住就重开游戏',table.concat(lack,L'、')) or '')
end)
add('exits',{'num'},'列出出口，exits 2 走第 2 个',T,function(a)
    room() local r=game.map.room(area()) local e=r and r.exits or {}
    if #e==0 then return L'这个房间没有出口' end
    if a[1] then local x=e[number(a[1],1,1,#e)] warp(x.to) return L('传送到%s %s',C.where(x.to),x.to) end
    local t={} for k,x in ipairs(e) do t[#t+1]=k..'='..x.to end
    return L'出口'..' '..table.concat(t,' ')
end)
add('mark',{'text'},'记住现在的位置：mark 名字',{},function(a)
    room() local p=here() or fail(L'找不到位置')
    p.name=a[1] or 'm'..#C.marks+1
    for k,m in ipairs(C.marks) do if m.name==p.name then table.remove(C.marks,k) break end end
    C.marks[#C.marks+1]=p store()
    return L('记住 %s（%s）',p.name,p.room)
end)
add('go',{'mark'},'回到记住的位置：go 名字',T,function(a)
    if #C.marks==0 then fail(L'还没有记过位置') end
    local m=not a[1] and C.marks[#C.marks]
    for _,v in ipairs(C.marks) do if v.name==a[1] then m=v end end
    if not m then fail(L('没有这个地点：%s',a[1])) end
    if m.room==area() then field() game.coordinates.set(nil,m.x,m.y) else warp(m.room,m.x,m.y) end
    return L('去 %s',m.name)
end)
add('back',{},'回到传送前的位置',T,function()
    local p=S.prev or fail(L'还没有传送过')
    warp(p.room,p.x,p.y) return L('回到%s %s',C.where(p.room),p.room)
end)
add('tp',{},'点一下画面，瞬移到那里',T,function() field() S.tp=true return L'点画面上的一处，右键取消' end)

local function give(id,n)
    local ok=game.items.give(id,n) return ok~=nil
end
add('give',{'item','num'},'给物品：give 名字 数量',V,function(a)
    room() local r=look('item',names.item,a[1],'物品名')
    local n=number(a[2],1,1,99)
    if not give(r[1],n) then fail(L('%s放不进背包',show('item',r[1]))) end
    return L('得到%s %s 个',show('item',r[1]),n)
end)
add('giveall',{'cat','num'},'整类都给：giveall 药品食物 数量',V,function(a)
    room() local cat
    for k,v in ipairs(names.cat) do if a[1] and same('cat',{k,v},a[1]) or k==tonumber(a[1] or '') then cat=k end end
    if not cat then fail(L'少一个分类名') end
    local n,yes,no=number(a[2],1,1,99),0,0
    for _,r in ipairs(names.item) do if r[4]==cat then if give(r[1],n) then yes=yes+1 else no=no+1 end end end
    return L('%s 给了 %s 种',show('cat',cat),yes)..(no>0 and L('，%s 种放不下',no) or '')
end)
add('take',{'item','num'},'拿走物品',V,function(a)
    room() local r=look('item',names.item,a[1],'物品名')
    local n=game.items.take(r[1],number(a[2],1,1,99))
    if not n or n==0 then fail(L('背包里没有%s',show('item',r[1]))) end
    return L('拿走%s %s 个',show('item',r[1]),n)
end)
add('drop',{'item'},'把物品掉在面前的地上',V,function(a)
    field() local r=look('item',names.item,a[1],'物品名')
    local p=game.coordinates.target() or fail(L'找不到位置')
    local b=d(p.actor+0x40)
    local ok,why=game.items.drop(r[1],{x=p.x+(i(b+0x2c)==3 and -4800 or 4800),y=p.y})
    if not ok then fail(L('掉不出来：%s',tostring(why))) end
    return L('地上掉了%s',show('item',r[1]))
end)
add('gold',{'num'},'设金钱（CP，100 CP = 1 GP）',V,function(a)
    room() if not a[1] then local v,cap=game.items.gold() return L('现在 %s CP，上限 %s',v,cap) end
    return L('金钱 %s CP',game.items.set_gold(number(a[1],nil,0,99999999)))
end)

add('skip',{'onoff'},'自动跳过对话（关掉控制台后生效）',T,function(a)
    room() local m=flip('skip',a[1],L'自动跳过对话开',L'自动跳过对话关')
    game.dialogue.skip(S.skip==true) return m
end)
add('flags',{'num'},'查剧情标记：flags 编号开头',Q,function(a)
    room() S.filter=a[1] S.flagpage=nil
    if a[1] and tonumber(a[1]) then
        local v,v2=game.flags.story.get(tonumber(a[1]))
        if v then return a[1]..' = '..v..L'，'..v2 end
    end
    return L('共 %s 个剧情标记',#(game.flags.story.list() or {}))
end)
add('flag',{'num','num','num'},'改剧情标记：flag 编号 值 [第二个值]',{save=true,ask=true},function(a)
    room() local id=number(a[1],nil,1,2147483647)
    local _,was2=game.flags.story.get(id)
    local v=number(a[2],nil,-2147483648,2147483647)
    local v2=number(a[3],was2 or 0,-2147483648,2147483647)
    local ok,why=game.flags.story.set(id,v,v2)
    if not ok then fail(L('改不了：%s',tostring(why))) end
    return L('标记 %s = %s，%s',id,v,v2)
end)
add('reset',{'room'},'把房间的宝箱、机关恢复成没动过',{save=true,ask=true},function(a)
    room() local key=number(a[1],area(),1000,999999)
    local n=0
    for _,f in ipairs(game.flags.area.list() or {}) do
        if (f[1]==key or floor(f[1]/1000)==key) and f[2]~=0 then game.flags.area.set(f[1],0) n=n+1 end
    end
    return L('房间 %s 清了 %s 个标记，重新进房间后生效',key,n)
end)

add('fps',{'onoff'},'显示帧率和最长一帧',Q,function(a) return flip('fps',a[1],L'帧率显示开',L'帧率显示关') end)
add('info',{'onoff'},'显示房间号、坐标、怪物数',Q,function(a) return flip('info',a[1],L'信息显示开',L'信息显示关') end)
add('box',{'onoff'},'画出身体框和攻击框',Q,function(a) boxes.on() return flip('box',a[1],L'判定框开：绿我方，红敌方，蓝其他，黄攻击',L'判定框关') end)
local function speed(v) if not clock.speed(v) then fail(L'这个游戏版本不能改速度') end end
add('pause',{'onoff'},'停住画面，step 走一格',Q,function(a)
    room()
    local on if a[1]=='on' then on=true elseif a[1]=='off' then on=false else on=not S.paused end
    speed(on and 0 or S.speed or 1) S.paused=on or nil S.steps=0
    return on and L'暂停' or L'继续'
end)
add('step',{'num'},'走几格（一格 16 毫秒）：step 或 step 10',Q,function(a)
    room() local n=number(a[1],1,1,600)
    if not S.paused then speed(0) S.paused=true end
    S.steps=(S.steps or 0)+n
    return L('走 %s 格',n)
end)
add('slow',{'speed'},'慢放：slow 0.5，slow 1 恢复',Q,function(a)
    room()
    local v=a[1] and tonumber(a[1]) or not a[1] and (S.speed and 1 or .5)
    if not v or v<.05 or v>1 then fail(L'倍数要在 0.05 到 1 之间') end
    speed(v) S.speed=v<1 and v or nil S.paused=nil S.steps=0
    return v<1 and L('慢放 %s 倍',v) or L'恢复原速'
end)
-- The loader's wide picture has its own jump at the start of both, and a second hook is refused there.
-- A few bytes go in front of that jump: go back at once while the word is set, else on to the loader.
local bare
local function guard(at)
    local first=mem.read_bytes(at,1)
    if first~='\233' then
        assert(mod.hook.typed(at,'int __thiscall(uint32_t,uint32_t,uint32_t)',{pre=function(ctx) if S.nohud then ctx.blocked=true ctx.ret=0 end end}))
        return
    end
    pcall(ffi.cdef,'void* __stdcall VirtualAlloc(void*,size_t,uint32_t,uint32_t);')
    local p=ffi.C.VirtualAlloc(nil,4096,0x3000,0x40) assert(p~=nil,'no memory')
    local base=tonumber(ffi.cast('uint32_t',ffi.cast('uintptr_t',p)))
    local function le(v) v=v%4294967296 return string.char(v%256,floor(v/256)%256,floor(v/65536)%256,floor(v/16777216)) end
    local code,old=base+16,at+5+i(at+1)
    local s='\131\61'..le(base)..'\0\116\5'    -- cmp dword [base],0 / je +5
        ..'\51\192\194\8\0'                   -- xor eax,eax / ret 8
    s=s..'\233'..le(old-(code+#s+5))
    ffi.cast('uint32_t*',p)[0]=0
    ffi.copy(ffi.cast('char*',p)+16,s,#s)
    assert(mem.patch(at,'\233'..le(code-(at+5))),'not patched')
    return ffi.cast('uint32_t*',p)
end
add('hud',{'onoff'},'收起血条和技能栏，方便截图',Q,function(a)
    room()
    if not bare then
        local t={}
        for _,name in ipairs{'gfx_hud_team','gfx_hud_extra'} do t[#t+1]=guard(va[name]) end
        bare=t
    end
    local said=flip('nohud',a[1],L'界面收起',L'界面显示')
    for _,p in ipairs(bare) do p[0]=S.nohud and 1 or 0 end
    return said
end)
local shut
add('nosave',{'onoff'},'打开后存不了档',Q,function(a)
    if not shut then
        -- 10020 and 10030 are the game's own snapshots of a room, kept in memory. They must go on.
        assert(mod.hook.typed(va.sv_41a890,'int __thiscall(uint32_t,int,int,int,uint32_t)',{pre=function(ctx)
            local kind=ctx.args[2]
            if S.nosave and kind~=10020 and kind~=10030 then ctx.blocked=true ctx.ret=0 C.say(true,L'挡下了一次存档') end
        end}))
        -- The copy of the old file that is made just before.
        assert(mod.hook.typed(va.el_41b470,'int __thiscall(uint32_t,int,int)',{pre=function(ctx)
            if S.nosave then ctx.blocked=true ctx.ret=1 end
        end}))
        shut=true
    end
    return flip('nosave',a[1],L'禁止存档开，存档时游戏会说失败',L'禁止存档关')
end)
add('restore',{'saves'},'还原备份，只能在标题画面用：restore 备份名',{ask=true},function(a)
    if world() then fail(L'先回到标题画面') end
    local all=C.backups()
    local name=a[1] or fail(L'少一个备份名')
    local found for _,v in ipairs(all) do found=found or v==name end
    if not found then fail(L('没有这份备份：%s',name)) end
    local from,to=fs.game_dir..'user-backup\\'..name..'\\',fs.game_dir..'user\\'
    local want,n,data={},0,{}
    -- Everything is read before anything is written. The settings stay as they are now.
    for _,f in ipairs(fs.list(from:sub(1,-2)) or {}) do if not f.dir and f.name:lower()~='config.dat' then
        data[f.name]=fs.read(from..f.name) or fail(L('备份读不出来：%s',f.name)) want[f.name:lower()]=true n=n+1
    end end
    if n==0 then fail(L'这份备份是空的') end
    local safe=C.backup()
    for k,v in pairs(data) do if not fs.write(to..k,v) or fs.read(to..k)~=v then fail(L('写不进 %s，原来的在 user-backup\\%s',k,safe)) end end
    -- A slot that did not exist then must not exist now either.
    for _,f in ipairs(fs.list(to:sub(1,-2)) or {}) do
        local low=f.name:lower()
        if not f.dir and not want[low] and low~='config.dat' and not low:find('%.tmp$') then fs.remove(to..f.name) end
    end
    return L('还原了 %s 个文件，原来的存成 %s',n,safe)
end)
local env=setmetatable({C=C,S=S,mod=mod,ffi=ffi},{__index=_G})
add('lua',{'onoff'},'执行一句 Lua，查问题用：先 lua on',Q,function(a,rest)
    if a[1]=='on' and not a[2] then S.lua=true return L'Lua 开，关掉游戏就恢复成关' end
    if a[1]=='off' and not a[2] then S.lua=nil return L'Lua 关' end
    if not S.lua then fail(L'先输 lua on') end
    if rest=='' then fail(L'少一句 Lua') end
    local fn,why=loadstring('return '..rest,'lua')
    if not fn then fn,why=loadstring(rest,'lua') end
    if not fn then fail(tostring(why)) end
    local got=(function(...) return {n=select('#',...),...} end)(pcall(setfenv(fn,env)))
    if not got[1] then fail(tostring(got[2])) end
    local t={} for k=2,got.n do t[#t+1]=tostring(got[k]) end
    local out=#t>0 and table.concat(t,'  ') or L'好了'
    mod.log('lua',rest,out)
    return out
end)
add('backup',{},'马上备份存档',Q,function() local n,k=C.backup() return L('备份了 %s 个文件到 user-backup\\%s',k,n) end)

-- Running a line --------------------------------------------------------------------------
-- ok, message, ask: ask means the same line must be sent once more.
local NOREC={lua=true,restore=true,pause=true,step=true,run=true,rec=true,backup=true,flags=true,mark=true,tp=true}
function C.run(line,sure)
    line=line:match('^%s*(.-)%s*$')
    local words={} for w in line:gmatch('%S+') do words[#words+1]=w end
    local name=table.remove(words,1)
    if not name then return true,'' end
    local c=C.by[name:lower()]
    if not c then return false,L('没有这条命令：%s',name) end
    if c.ask and not sure then return false,name:lower()=='restore' and L('会换掉现在的存档（先另存一份），再按一次确认：%s',line) or L('会改存档里的进度，再按一次确认：%s',line),true end
    local ok,got=pcall(function()
        if (c.save or c.touch) and not S.backup then room() C.backup() end
        return c.fn(words,line:match('^%S+%s*(.*)$') or '')
    end)
    if not ok then
        if type(got)=='table' then return false,got.say end
        mod.log('command failed',line,got)
        return false,L'出错了，详情在 oss_modloader.log'
    end
    if c.save then C.dirty=true end
    if S.rec and not NOREC[c.name] then S.rec[2][#S.rec[2]+1]=line end
    return true,got
end

-- Suggestions for what has been typed so far: {text to put in, what to show, note} ---------
local ONOFF={{'on','on','on'},{'off','off','off'}}
function C.suggest(line)
    local head,word=line:match('^(.-)(%S*)$')
    local out={}
    if head=='' then
        for _,c in ipairs(C.list) do if c.name:sub(1,#word)==word:lower() then out[#out+1]={c.name..' ',c.name,L(c.help),c.save} end end
        return out
    end
    local words={} for w in head:gmatch('%S+') do words[#words+1]=w end
    local c=C.by[(words[1] or ''):lower()] if not c then return out end
    local kind=c.args[#words]
    local rows=C.rows[kind]
    local set=({who='who',mob='mob',boss='mob',arena='mob',ail='ail',item='item',area='area',room='area',cat='cat'})[kind]
    if kind=='onoff' then rows=ONOFF end
    if kind=='room' then rows=names.area end
    if kind=='cat' then rows={} for k,v in ipairs(names.cat) do rows[k]={k,v,tostring(k)} end end
    if kind=='scene' then rows={} for k,s in ipairs(C.scenes) do rows[k]={k,L(s[1]),''} end end
    if kind=='saves' then rows={} for k,v in ipairs(C.backups()) do rows[k]={k,v,v} end end
    if kind=='speed' then rows={{1,'0.5','0.5'},{2,'0.25','0.25'},{3,'1','1'}} end
    if kind=='mark' then rows={} for k,m in ipairs(C.marks) do rows[k]={k,m.name,m.name} end end
    if not rows then return out end
    local low=T3.norm(word)
    local first,later={},{}
    for _,r in ipairs(rows) do
        -- The letters it answers to: its name as shown, and pinyin initials in Chinese or the English name in Japanese.
        local name=set and show(set,r[1]) or r[2]
        local a,b=T3.norm(name),set and T3.now==1 and '' or set and T3.now==2 and T3.norm(T3.english(set,r[1])) or r[3] or ''
        local put=set and T3.word(set,r[1]) or (name:gsub(' ','_'))
        local o={put,name}
        if low=='' or b:sub(1,#low)==low or a:sub(1,#low)==low or tostring(r[1]):sub(1,#low)==low then first[#first+1]=o
        elseif b:find(low,1,true) or a:find(low,1,true) then later[#later+1]=o end
    end
    for _,t in ipairs{first,later} do for _,o in ipairs(t) do out[#out+1]={head..o[1]..' ',o[2],L(c.help)} end end
    return out
end

-- Every frame -----------------------------------------------------------------------------
local slow=0
pcall(ffi.cdef,'uint32_t GetTickCount(void);')
local before=ffi.C.GetTickCount()
local function find(a,id) return ffi.cast('uint32_t (__thiscall *)(uint32_t,int)',va.char_skill_find)(a,id) end
function C.frame()
    local tick=ffi.C.GetTickCount()
    local ms=min(100,(tick-before)%4294967296) before=tick
    if not world() then
        resume() S.ails,boxes.blows={},{}
        S.frozen,S.dummies,S.move,S.queue,S.tp={},{},nil,nil,nil S.left={} return end
    slow=slow+1
    local now=area()
    -- The room has read it, or the warp came to nothing: what was there goes back, and nothing later is changed by it.
    if S.scenario and (not S.move or now==S.move.room) then w32(room()+SCENARIO,S.scenario) S.scenario=nil end
    if now~=S.area then S.area=now S.ails,boxes.blows={},{} S.frozen,S.dummies,S.tp={},{},nil think={} end
    if S.god or S.mp then for _,m in ipairs(C.party()) do if not m.ko then
        if S.god and m.hp<m.hpcap then w32(m.s+0x54,m.hpcap) end
        if S.mp and m.mp<m.mpcap then w32(m.s+0x5c,m.mpcap) end
    end end end
    S.stepped=nil
    if S.paused and (S.steps or 0)>0 and clock.step() then S.steps=S.steps-1 S.stepped=true end
    for s,q in pairs(S.ails) do
        if not S.paused then q.ms=q.ms-ms*(S.speed or 1) end
        if q.ms<=0 or d(q.actor+0x1d0)~=1 or d(q.actor+0x760)~=s or u(s+0x44e)~=0 then S.ails[s]=nil
        else mem.write_u16(s+0x44c+2*q.st,max(2,floor(q.ms/16))) end
    end
    if S.chant then for _,m in ipairs(C.party()) do if m.lead and m.actor~=0 then
        -- Action, stage and charge of a spell being chanted (skill_stage).
        local b=d(m.actor+0x40)
        local stage,full=b~=0 and u(b+0x58) or 0,b~=0 and u(b+0x66) or 0
        if (stage==2 or stage==3) and full>0 and full<1000 then
            local row=find(m.actor,u(b+0x48))
            if row~=0 and u(row+0x2d8)>0 then mem.write_u16(b+0x66,1000) end
        end
    end end end
    if S.box then boxes.draw(hostile) end
    if S.noai and slow%4==0 then
        local t={} for _,v in ipairs(foes()) do t[v.ptr]=true end think=t
    end
    for k=#S.dummies,1,-1 do
        local m=S.dummies[k]
        local s=d(m.ptr+0x1d0)==1 and i(m.ptr+0x1d4)==m.code and d(m.ptr+0x760) or 0
        if s==0 then S.frozen[m.ptr]=nil table.remove(S.dummies,k)
        else
            local hp=i(s+0x54)
            m.age=m.age+1
            if hp<m.last then
                if m.age>300 then m.total,m.hits=0,0 end
                m.hit=m.last-hp m.total=m.total+m.hit m.hits=m.hits+1 m.age=0
            end
            m.last=hp
            if hp<50000 then w32(s+0x54,99999) m.last=99999 end
            -- It stays where it stood: blows would push it off a ledge, and a fall kills.
            local b=d(m.ptr+0x40)
            m.born=(m.born or 0)+1
            if b==0 then
            elseif m.born==10 then m.x,m.y=i(b+4),i(b+8)
            elseif m.x then
                if i(b+4)~=m.x then w32(b+4,m.x) w32(b+0x28,0) end
                if m.float or i(b+8)>m.y+3200 then m.float=true w32(b+8,m.y) w32(b+0x18,0) end
            end
        end
    end
    local mv=S.move
    if mv then
        mv.left=mv.left-1
        if now==mv.room and game.map.warp_status()=='idle' and free() then
            mv.settle=mv.settle-1
            if mv.settle<=0 then S.move=nil if mv.x then game.coordinates.set(nil,mv.x,mv.y) end end
        elseif mv.left<=0 then S.move=nil end
    end
    local q=S.queue
    if q and not moving() then
        if S.wait and S.wait>0 then S.wait=S.wait-1 return end
        local line=q.lines[q.k]
        if not line then S.queue=nil C.say(true,L('场景 %s 完成',L(q.name))) return end
        q.k=q.k+1 S.wait=6
        local ok,msg,ask=C.run(line)
        if ask then msg=L('场景里不能放要确认的命令：%s',line) end
        C.say(ok,msg)
        if not ok then S.queue=nil end
    end
end
function C.say() end
return C
