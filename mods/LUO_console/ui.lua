-- The window: pages of buttons, the line to type on, and the picture of it all.
-- Sizes are written for a window 960 high and grow with it. Painted only when something changed.
local mod,C,names,D,itemicon,T3=...
local L,show,word=T3.L,T3.show,T3.word
local floor,ceil,min,max=math.floor,math.ceil,math.min,math.max
local W,H=960,620
local U={W=W,H=H,u=1,tab=1,line='',msg='',good=true,page={},n=1,itemmode='give',cat=3,kind='mob',time={}}
local S=C.state
local BG,SIDE,CARD,RAISE,LIFT,LINE=0x1b1d22,0x15171b,0x23262c,0x2b2f37,0x373c46,0x33373f
local TEXT,SOFT,DIM,BLUE,WHITE,RED,REDBG,GREEN=0xe8eaed,0x9aa0ab,0x6c727d,0x4c8dff,0xffffff,0xff8078,0x3a2527,0x4cc38a

local list
local function put(o) list[#list+1]=o return o end
local function wide(s,size,bold) return D.width(s,(size or 14)*U.u,bold)/U.u end
local function label(x,y,w,s,o) o=o or {} o.x,o.y,o.w,o.h,o.text,o.label=x,y,w,o.h or 22,s,true return put(o) end
-- run = a command to send, fill = text for the line, act = a function
local function button(x,y,w,s,o) o=o or {} o.x,o.y,o.w,o.h,o.text,o.hit=x,y,w,o.h or 32,s,true return put(o) end
local function tag(x,y,s) local w=ceil(wide(s,13))+4 label(x,y,w,s,{h=32,ink=SOFT,size=13}) return x+w end
local function row(x,y,gap,items)
    for _,o in ipairs(items) do local w=o.w or ceil(wide(o[1]))+26 button(x,y,w,o[1],o) x=x+w+gap end
    return x
end
-- Several choices side by side in one frame.
local function choose(x,y,items)
    local at=#list+1 local x0=x
    put{x=x,y=y,w=0,h=32,panel=RAISE}
    x=x+3
    for _,o in ipairs(items) do local w=o.w or ceil(wide(o[1]))+22 button(x,y+3,w,o[1],o) o.h=26 o.seg=true x=x+w end
    list[at].w=x+3-x0
    return x+3
end
local function switch(x,y,w,s,note,on,o) o.x,o.y,o.w,o.h,o.text,o.note,o.on,o.switch,o.hit=x,y,w,54,s,note,on and true or false,true,true return put(o) end
local function pages(key,per,count,right,y)
    local n=max(1,ceil(count/per))
    local at=max(1,min(n,U.page[key] or 1)) U.page[key]=at
    if n>1 then
        button(right-120,y,32,'',{icon='left',act=function() U.page[key]=at>1 and at-1 or n end,tip=L'上一页（PageUp）'})
        label(right-88,y,56,at..' / '..n,{h=32,align=1,ink=SOFT})
        button(right-32,y,32,'',{icon='right',act=function() U.page[key]=at<n and at+1 or 1 end,tip=L'下一页（PageDown）'})
        U.turn=function(k) U.page[key]=(at-1+k)%n+1 end
    end
    return (at-1)*per
end
local X,Y,CW=174,62,762
local R=X+CW
local TAB={{'常用','common'},{'队员','party'},{'怪物','foes'},{'地图','map'},{'物品','items'},{'剧情','story'},{'画面','view'},{'存档','saves'}}
local PAGE={}
local function head(y,s) label(X,y,500,s,{ink=SOFT,size=13}) end
PAGE[1]=function()
    local w=(CW-12)/2
    button(X,Y,w,L'补满全队',{run='heal',main=true,h=54,tip=L'生命、MP 补满，解毒'})
    switch(X+w+12,Y,w,L'无敌',L'每帧补满生命',S.god,{run='god'})
    switch(X,Y+64,w,L'MP 不减',L'每帧补满 MP',S.mp,{run='mp'})
    local louise=C.louise()
    if louise then
        switch(X+w+12,Y+64,w,L'鲁伊泽全技能解锁',L'不看等级，不进存档',louise.all(),{run='unlock'})
    else
        switch(X+w+12,Y+64,w,L'禁止存档',L'开启后游戏会提示存档失败',S.nosave,{run='nosave'})
    end
    switch(X,Y+128,w,L'瞬间吟唱',L'操控的队员一按就蓄满',S.chant,{run='chant'})
    switch(X+w+12,Y+128,w,L'一击必杀',L'打中就死，经验和掉落照常',S.onehit,{run='onehit',save=true})
    head(Y+202,L'一键场景')
    local from=pages('scene',9,#C.scenes,R,Y+196)
    for k=1,9 do local s=C.scenes[from+k] if s then
        button(X+(k-1)%3*258,Y+232+floor((k-1)/3)*56,246,L(s[1]),{h=48,run='run '..(L(s[1]):gsub(' ','_')),card=T3.line(table.concat(s[2],' ; ')):gsub(' ; ',L'，'),on=S.queue and S.queue.name==s[1]})
    end end
    local x=row(X,Y+404,12,{{S.rec and L('结束录制（%s 条）',#S.rec[2]) or L'录制新场景',run='rec',on=S.rec,tip=L'接着点的命令都会记下来，再点一次结束'}})
    x=max(x+4,X+190)
    label(x,Y+404,R-x,L'改名字或内容：游戏文件夹里的 LUO_console.txt',{h=32,ink=DIM,size=13})
end
PAGE[2]=function()
    local all=C.party(true)
    if #all==0 then label(X,Y,CW,L'进入游戏后才有队员',{ink=SOFT}) end
    local one for _,m in ipairs(all) do if m.id==U.who and not m.away then one=m end end
    if one then
        local x=row(X,Y,8,{{L'全部队员',act=function() U.who=nil end}})
        label(x+10,Y,500,one.name..'  Lv '..one.level,{h=32,bold=true,size=15})
        head(Y+52,L'直接到某一级（能力值按成长表，已学会的技能不收回）')
        for k=1,23 do button(X+(k-1)%12*63.6,Y+82+floor((k-1)/12)*40,57,tostring(k),{run='lv '..k..' '..one.name,save=true,on=k==one.level}) end
        head(Y+182,L'异常状态（5 秒，时间内解不掉）')
        local t={} for _,r in ipairs(C.ails) do t[#t+1]={show('ail',r[1]),run='status '..one.name..' '..word('ail',r[1]),w=90} end
        t[#t+1]={L'解除',run='status '..one.name..' off',w=90}
        row(X,Y+212,8,t)
        return
    end
    local y,gone=Y,0
    for k,m in ipairs(all) do if k<=5 then
        local pet=m.id==100000104
        if m.away then
            gone=gone+1
            put{x=X,y=y,w=CW,h=46,panel=CARD}
            label(X+16,y+12,110,m.name,{size=15,ink=DIM})
            label(X+126,y+12,60,'Lv '..m.level,{ink=DIM})
            label(X+196,y+12,200,L'不在队伍里',{ink=DIM,size=13})
            local x=R-66
            button(x,y+9,54,L'加入',{run='join '..m.name,save=true,h=28})
            if not pet then button(x-60,y+9,54,L'单人',{run='solo '..m.name,save=true,h=28,tip=L('只留%s，其他人都踢出',m.name)}) end
            y=y+53
        else
            put{x=X,y=y,w=CW,h=80,panel=CARD}
            label(X+16,y+8,110,m.name,{bold=true,size=15,ink=m.lead and BLUE or TEXT})
            label(X+126,y+8,60,'Lv '..m.level,{ink=SOFT})
            put{x=X+196,y=y+8,w=190,h=22,bar=max(0,min(1,m.hp/max(1,m.hpcap))),ink=m.hp*4<m.hpcap and RED or GREEN,text=L'生命'..'  '..m.hp..' / '..m.hpcap}
            put{x=X+402,y=y+8,w=190,h=22,bar=max(0,min(1,m.mp/max(1,m.mpcap))),ink=BLUE,text='MP  '..m.mp..' / '..m.mpcap}
            label(R-160,y+8,84,m.ko and L'倒下' or m.poison and L'中毒' or m.lead and L'操控中' or '',{align=2,size=13,ink=(m.ko or m.poison) and RED or SOFT})
            local t={{L'补满',run='heal '..m.name,h=28},{L'生命 1',run='hp 1 '..m.name,h=28},{L'生命 50%',run='hp 50% '..m.name,h=28},{'MP 0',run='mpset 0 '..m.name,h=28},
                {m.poison and L'解毒' or L'中毒',run='poison '..(m.poison and 'off ' or 'on ')..m.name,on=m.poison,h=28},
                {L'升 1 级',run='lvup 1 '..m.name,save=true,h=28},{L'升 5 级',run='lvup 5 '..m.name,save=true,h=28},{L'等级和状态',act=function() U.who=m.id end,h=28}}
            if not pet then
                table.insert(t,1,{L'操控',run='lead '..m.name,h=28})
                button(R-66,y+6,54,L'单人',{run='solo '..m.name,save=true,h=28,tip=L('只留%s，其他人都踢出',m.name)})
            end
            row(X+12,y+42,6,t)
            button(R-66,y+42,54,L'踢出',{run='kick '..m.name,save=true,h=28,tip=L'离开队伍，等级、技能、装备都留着'})
            y=y+87
        end
    end end
    if gone>1 then row(X,y,8,{{L'全员归队',run='join all',save=true,tip=L'把不在队伍里的都加回来'}}) end
end
PAGE[3]=function()
    local t={}
    for _,v in ipairs{{L'普通','mob'},{L'Boss','boss'}} do t[#t+1]={v[1],on=U.kind==v[2],act=function() U.kind=v[2] end} end
    local x=choose(X,Y,t)
    x=tag(x+14,Y,L'数量') t={}
    for _,n in ipairs{1,2,4,8} do t[#t+1]={tostring(n),on=U.n==n,act=function() U.n=n end,w=34} end
    x=choose(x+2,Y,t)
    row(x+14,Y,8,{{L'刷成靶子',on=U.still,act=function() U.still=not U.still end,tip=L'不动、打不死，左上角显示每一下的伤害'},{S.noai and L'怪物已停住' or L'停住怪物',run='ai',on=S.noai}})
    row(X,Y+42,8,{{L'生命剩 1',run='mhp 1'},{L'生命剩 10%',run='mhp 10%'},{L'生命补满',run='mhp 100%'},{L'清掉怪物',run='clear'},{show('ail',8),run='status '..L'怪物'..' '..word('ail',8)},{show('ail',2),run='status '..L'怪物'..' '..word('ail',2)},{show('ail',5),run='status '..L'怪物'..' '..word('ail',5)}})
    local rows={}
    if U.kind=='mob' then rows=names.mob else for _,k in ipairs{'boss','maze'} do for _,r in ipairs(names[k]) do rows[#rows+1]=r end end end
    for k,r in ipairs(rows) do
        local w=word('mob',r[1])
        local run=U.still and 'dummy '..w..' '..U.n or U.kind=='boss' and 'boss '..w or 'spawn '..w..' '..U.n
        local n=T3.now<3 and U.kind=='boss' and 4 or 5
        button(X+(k-1)%n*(768/n),Y+90+floor((k-1)/n)*34.5,768/n-6,show('mob',r[1]),{run=run,h=30,left=true})
    end
end
PAGE[4]=function()
    local now=C.area()
    local w=0 local t={{L'返回',run='back',tip=L'回到传送前的位置'},{L'瞬移',run='tp',on=S.tp,tip=L'点画面上的一处，直接过去'},{L'记住位置',run='mark'},{L'剧情 Boss 战',on=U.arena,act=function() U.arena=not U.arena end,tip=L'去原版的 Boss 房，会改剧情标记'}}
    for _,o in ipairs(t) do w=w+ceil(wide(o[1]))+26+8 end
    row(R-w+8,Y,8,t)
    label(X,Y,CW-w-8,now and C.where(now)..'  '..now or L'进入游戏后才能传送',{h=32,bold=true,size=15})
    local r=now and mod.game.map.room(now) t={}
    for k,e in ipairs(r and r.exits or {}) do if k<=8 then t[#t+1]={tostring(e.to),run='exits '..k,tip=L('出口 %s：%s',k,C.where(e.to)),w=78} end end
    label(X,Y+42,44,L'出口',{h=32,ink=SOFT,size=13}) row(X+48,Y+42,8,t)
    if #t==0 then label(X+48,Y+42,200,L'没有',{h=32,ink=DIM,size=13}) end
    t={}
    for k=max(1,#C.marks-5),#C.marks do local m=C.marks[k] if m then t[#t+1]={m.name,run='go '..m.name,tip=C.where(m.room)..' '..m.room,w=110} end end
    label(X,Y+82,44,L'地点 ',{h=32,ink=SOFT,size=13}) row(X+48,Y+82,8,t)
    if #t==0 then label(X+48,Y+82,300,L'还没有记住的位置',{h=32,ink=DIM,size=13}) end
    if U.arena then
        label(X,Y+130,CW,L'点两次才去。会改剧情标记，打完想恢复，就在标题画面还原备份。',{h=32,ink=SOFT,size=13})
        for k,a in ipairs(C.rows.arena) do button(X+(k-1)%4*192,Y+172+floor((k-1)/4)*50,184,show('mob',a[1]),{run='arena '..word('mob',a[1]),save=true,h=42,tip=C.where(a.room)..' '..a.room..(a.note and L'，'..L(a.note) or '')}) end
        return
    end
    if not U.region then
        local n,hh=5,42 if T3.now<3 then n,hh=4,34.5 end
        for k,a in ipairs(names.area) do button(X+(k-1)%n*(768/n),Y+130+floor((k-1)/n)*hh,768/n-6,show('area',a[1]),{left=true,h=hh-(n==5 and 6 or 4.5),act=function() U.region=a[1] U.page.room=1 end}) end
    else
        if not U.rooms then U.rooms={} for _,v in ipairs(mod.game.map.rooms() or {}) do if v.loadable then
            local g=floor(v.key/1000) U.rooms[g]=U.rooms[g] or {} table.insert(U.rooms[g],v.key) end end
            if not next(U.rooms) then U.rooms=nil end
        end
        local keys=U.rooms and U.rooms[U.region] or {}
        local x=row(X,Y+130,8,{{L'全部地区',act=function() U.region=nil end}})
        label(x+10,Y+130,R-140-x,L('%s，%s 个房间',show('area',U.region),#keys),{h=32,ink=SOFT})
        local from=pages('room',48,#keys,R,Y+130)
        for k=1,48 do local v=keys[from+k] if v then button(X+(k-1)%8*96,Y+172+floor((k-1)/8)*42,90,tostring(v),{h=36,run='warp '..v,on=v==now}) end end
    end
end
PAGE[5]=function()
    local t={}
    for k,v in ipairs(names.cat) do t[k]={show('cat',k),on=U.cat==k,act=function() U.cat=k U.page.item=1 end,w=94.5} end
    choose(X,Y,t)
    t={}
    for _,v in ipairs{{L'给','give'},{L'拿走','take'},{L'掉地上','drop'}} do t[#t+1]={v[1],on=U.itemmode==v[2],act=function() U.itemmode=v[2] end,save=true} end
    local x=choose(X,Y+42,t)
    x=tag(x+14,Y+42,L'数量') t={}
    for _,n in ipairs{1,10,99} do t[#t+1]={tostring(n),on=(U.many or 1)==n,act=function() U.many=n end,w=38} end
    x=choose(x+2,Y+42,t)
    row(x+14,Y+42,8,{{L'整类都给',run='giveall '..word('cat',U.cat)..' '..(U.many or 1),save=true}})
    local rows={} for _,r in ipairs(names.item) do if r[4]==U.cat then rows[#rows+1]=r end end
    local from=pages('item',40,#rows,R,Y+42)
    for k=1,40 do local r=rows[from+k] if r then
        put{x=X+(k-1)%10*76.7,y=Y+86+floor((k-1)/10)*76.7,w=71.7,h=71.7,item=r[1],hit=true,text='',tip=show('item',r[1])..'  '..r[1],
            run=U.itemmode..' '..word('item',r[1])..(U.itemmode=='drop' and '' or ' '..(U.many or 1))}
    end end
    local cp=C.party()[1] and mod.game.items.gold()
    label(X,Y+400,200,L'金钱'..'  '..(cp and cp..' CP' or ''),{h=32,ink=SOFT})
    row(X+200,Y+400,8,{{'10000',run='gold 10000',save=true},{'99999',run='gold 99999',save=true},{L'自己填',fill='gold ',save=true}})
end
PAGE[6]=function()
    switch(X,Y,375,L'自动跳过对话',L'关掉控制台后生效',S.skip,{run='skip'})
    row(X+390,Y+11,8,{{L'恢复本房间',run='reset',save=true,tip=L'宝箱、机关回到没动过的样子，要点两次'},{L'查标记',fill='flags '},{L'改标记',fill='flag ',save=true}})
    local all={}
    for _,f in ipairs(C.party()[1] and mod.game.flags.story.list() or {}) do
        if not S.filter or tostring(f[1]):sub(1,#S.filter)==S.filter then all[#all+1]=f end
    end
    table.sort(all,function(a,b) return a[1]<b[1] end)
    label(X,Y+70,300,L('剧情标记 %s 个',#all)..(S.filter and L('（%s 开头）',S.filter) or ''),{h=32,ink=SOFT,size=13})
    if S.filter then button(X+300,Y+70,60,L'全部',{run='flags'}) end
    local from=pages('flag',27,#all,R,Y+70)
    for k=1,27 do local f=all[from+k] if f then
        button(X+(k-1)%3*256,Y+110+floor((k-1)/3)*36,250,f[1]..'  =  '..f[2]..(f[3]~=0 and L'，'..f[3] or ''),{fill='flag '..f[1]..' ',left=true,h=32,tip=L'点一下，在下面填新的值'})
    end end
end
PAGE[7]=function()
    switch(X,Y,375,L'显示帧率',L'左上角一直显示',S.fps,{run='fps'}) switch(X+387,Y,375,L'显示房间和坐标',L'还有怪物数量',S.info,{run='info'})
    local t=U.time
    for k,v in ipairs{{L'帧率',('%d'):format(t.fps or 0),''},{L'平均每帧',('%.1f'):format(t.mean or 0),L'毫秒'},{L'最近一秒最长',('%.1f'):format(t.worst or 0),L'毫秒'},{L'控制台自己',('%.2f'):format(t.own or 0),L'毫秒'}} do
        local x=X+(k-1)*193.5
        put{x=x,y=Y+72,w=181.5,h=92,panel=CARD}
        label(x+16,Y+82,150,v[1],{ink=SOFT,size=13})
        label(x+16,Y+110,150,v[2],{h=42,size=28,bold=true}) label(x+22+wide(v[2],28,true),Y+122,60,v[3],{ink=SOFT,size=13})
    end
    local g=mod.gfx.info()
    label(X,Y+184,CW,L('游戏画面 %d × %d，窗口 %d × %d，%s',g.view_w or 0,g.view_h or 480,g.client_w or 0,g.client_h or 0,g.aspect or ''),{ink=SOFT})
    switch(X,Y+216,375,L'判定框',L'绿我方，红敌方，黄攻击',S.box,{run='box'}) switch(X+387,Y+216,375,L'隐藏界面',L'收起血条和技能栏',S.nohud,{run='hud'})
    head(Y+288,L'时间')
    row(X,Y+318,8,{{S.paused and L'继续' or L'暂停',run='pause',on=S.paused,w=80},{L'走 1 格',run='step 1'},{L('走 %s 格',5),run='step 5'},{L('走 %s 格',30),run='step 30'}})
    local t={} for _,v in ipairs{{L'原速',1},{L('%s 倍',.5),.5},{L('%s 倍',.25),.25},{L('%s 倍',.1),.1}} do t[#t+1]={v[1],run='slow '..v[2],on=not S.paused and (S.speed or 1)==v[2],w=74} end
    choose(X+387,Y+318,t)
    label(X,Y+358,CW,L'一格 16 毫秒。暂停时画面照常显示，适合看动作和判定框。',{ink=DIM,size=13})
end
PAGE[8]=function()
    button(X,Y,180,L'马上备份',{run='backup',main=true,h=40})
    label(X+200,Y,CW-200,S.backup and L('这次启动已备份：%s',S.backup) or L'第一次用会改动游戏的命令前，会自动备份一次',{h=40,ink=SOFT})
    label(X,Y+54,CW,C.dirty and L'这次启动用过会改存档的命令（红字）' or L'这次启动还没用过会改存档的命令',{ink=C.dirty and RED or SOFT})
    head(Y+96,L'最近的备份（user-backup）')
    if not U.saves then U.saves=C.backups() end
    if #U.saves==0 then label(X,Y+126,CW,L'还没有',{ink=DIM}) end
    for k=1,5 do local s=U.saves[k] if s then
        put{x=X,y=Y+124+(k-1)*40,w=CW,h=34,panel=CARD}
        local a,b,c,d,e,f=s:match('^(%d%d%d%d)(%d%d)(%d%d)%-(%d%d)(%d%d)(%d%d)')
        label(X+16,Y+124+(k-1)*40,300,a and L('%s 年 %d 月 %d 日  %s:%s:%s',a,b,c,d,e,f) or s,{h=34}) label(X+316,Y+124+(k-1)*40,CW-412,s,{h=34,ink=DIM,align=2})
        button(R-76,Y+127+(k-1)*40,70,L'还原',{h=28,size=13,save=true,run='restore '..s,tip=L'只能在标题画面用，会先把现在的另存一份'})
    end end
    label(X,Y+330,CW,C.area() and L'要还原，先回到标题画面，再打开这一页点“还原”。' or L'点两次“还原”，再选“继续游戏”读档。',{ink=SOFT,size=13})
    switch(X,Y+362,375,L'禁止存档',L'存档时游戏会说失败，存档不变',S.nosave,{run='nosave'})
end

-- The line --------------------------------------------------------------------------------
local sug,at={},0
local hist,back={},0
local function typed(s) U.line=s sug=s~='' and C.suggest(s) or {} at=0 U.sure=nil U.stale=true end
U.type=typed
function U.say(ok,s) U.good,U.msg=ok,s or '' U.saves=nil U.stale=true end
C.say=U.say
function U.send(line)
    local ok,msg,ask=C.run(line,U.sure==line)
    U.sure=ask and line or nil
    U.say(ok,msg)
    return ok
end
function U.key(k)
    if #k==1 then if #U.line<200 then typed(U.line..k) end
    elseif k=='back' then typed((U.line:gsub('[%z\1-\127\194-\244][\128-\191]*$','')))
    elseif k=='enter' then
        if U.line~='' then
            local s=U.line:match('^%s*(.-)%s*$')
            hist[#hist+1]=s back=0
            if U.send(s) then typed('') end
        end
    elseif k=='tab' then local o=sug[at>0 and at or 1] if o then typed(o[1]) end
    elseif k=='right' and #sug>0 then at=at%max(1,U.fit or 1)+1
    elseif k=='left' and #sug>0 then at=(at-2)%max(1,U.fit or 1)+1
    elseif k=='up' or k=='down' then
        back=max(0,min(#hist,back+(k=='up' and 1 or -1)))
        typed(back>0 and hist[#hist+1-back] or '')
    elseif k=='pgup' then if U.turn then U.turn(-1) end
    elseif k=='pgdn' then if U.turn then U.turn(1) end
    elseif k=='esc' then if U.line~='' then typed('') else U.close() end end
    U.stale=true
end
function U.close() end

-- Laying out and drawing --------------------------------------------------------------------
local function build()
    list={} U.turn=nil
    for k,s in ipairs(TAB) do put{x=10,y=56+(k-1)*44,w=130,h=38,tab=s[2],on=U.tab==k,text=L(s[1]),hit=true,act=function() U.tab=k U.msg='' end} end
    -- The language, top left.
    put{x=10,y=9,w=130,h=30,panel=RAISE}
    for k,s in ipairs(T3.label) do put{x=13+(k-1)*41.4,y=12,w=41.2,h=24,text=s,size=13,hit=true,seg=true,lang=k,on=T3.now==k,tip=({'English','日本語','简体中文'})[k],act=function() U.lang(k) end} end
    PAGE[U.tab]()
    button(W-42,9,28,'',{h=28,icon='close',act=function() U.close() end,tip=L'关闭'})
    local x=X
    U.fit=0
    for k=1,#sug do
        local o=sug[k] local w=ceil(wide(o[2],13))+20
        if x+w>R-60 then break end
        put{x=x,y=508,w=w,h=26,text=o[2],hit=true,size=13,on=k==at,save=o[4],tip=o[3],act=function() typed(o[1]) end}
        x=x+w+6 U.fit=k
    end
    if #sug>0 then label(R-60,508,60,L('共 %s',#sug),{h=26,ink=DIM,align=2,size=13}) end
end
function U.lang(k)
    T3.set(k) D.face(T3.face[T3.now]) U.msg='' U.head=nil U.sure=nil typed('') U.stale=true
end
local function hit(x,y)
    for k=#list,1,-1 do local o=list[k] if o.hit and x>=o.x and x<o.x+o.w and y>=o.y and y<o.y+o.h then return k end end
end
-- x, y in window pixels. Returns 'drag' for the title bar.
function U.click(x,y)
    if not list then build() end
    x,y=x/U.u,y/U.u
    local o=list[hit(x,y) or 0]
    U.stale=true
    if o then
        if o.act then o.act() elseif o.fill then typed(o.fill) elseif o.run then U.send(o.run) end
        return 'button'
    end
    if y<46 then return 'drag' end
end
-- Where a button with this text or command is, for the checks.
function U.find(s) build() for _,o in ipairs(list) do if o.hit and (o.text==s or o.run==s) then return (o.x+o.w/2)*U.u,(o.y+o.h/2)*U.u end end end
function U.list() return list end
function U.hover(x,y) U.mx,U.my=x and x/U.u,y and y/U.u end

D.face(T3.face[T3.now])
local v
local function paint(over)
    local u=U.u
    local function box(x,y,w,h,r,c) D.box(v,x*u,y*u,floor((x+w)*u+.5)-floor(x*u+.5),floor((y+h)*u+.5)-floor(y*u+.5),r*u,c) end
    local function text(x,y,w,h,s,size,c,align,bold) if s~='' then D.text(v,x*u,y*u,w*u,h*u,s,size*u,c,align,bold) end end
    box(0,0,W,H,0,BG) box(0,0,150,H,0,SIDE) box(150,0,1,H,0,LINE)
    local t=L'LUO 控制台' local tw=wide(t,15,true)
    text(X,0,tw+6,48,t,15,TEXT,0,true)
    text(X+tw+24,0,R-140-X-tw-24,48,U.head or '',13,SOFT)
    if C.dirty then box(R-128,12,64,24,12,REDBG) text(R-128,12,64,24,L'调试过',12,RED,1) end
    for k,o in ipairs(list) do
        local lit=k==over
        local x,y,w,h=o.x,o.y,o.w,o.h
        if o.label then text(x,y,w,h,o.text,o.size or 14,o.ink or TEXT,o.align,o.bold)
        elseif o.panel then box(x,y,w,h,8,o.panel)
        elseif o.bar then
            text(x,y-1,w,16,o.text,12,TEXT) box(x,y+17,w,5,2.5,LIFT) if o.bar>0 then box(x,y+17,max(5,w*o.bar),5,2.5,o.ink) end
        elseif o.tab then
            if o.on or lit then box(x,y,w,h,8,o.on and RAISE or CARD) end
            if o.on then box(x,y+10,3,h-20,1.5,BLUE) end
            D.icon(v,o.tab,(x+14)*u,(y+9)*u,20*u,o.on and BLUE or SOFT)
            text(x+44,y,w-48,h,o.text,14,(o.on or lit) and TEXT or SOFT)
        elseif o.item then
            box(x,y,w,h,8,lit and LIFT or CARD)
            local im=itemicon(o.item)
            if im then
                local z=max(1,floor(w*u/im.w))
                if not D.image(v,im,x*u+(w*u-im.w*z)/2,y*u+(h*u-im.h*z)/2,z) then U.more=true end
            end
        elseif o.switch then
            box(x,y,w,h,8,lit and RAISE or CARD)
            text(x+16,y+7,w-80,22,o.text,14,TEXT) text(x+16,y+27,w-80,20,o.note,12,SOFT)
            box(x+w-56,y+16,40,22,11,o.on and BLUE or LIFT) box(x+w-(o.on and 35 or 53),y+19,16,16,8,o.on and WHITE or SOFT)
        elseif o.icon then
            if lit or o.icon~='close' then box(x,y,w,h,6,lit and LIFT or RAISE) end D.icon(v,o.icon,(x+w/2-9)*u,(y+h/2-9)*u,18*u,lit and TEXT or SOFT)
        elseif o.card then
            box(x,y,w,h,8,o.on and BLUE or lit and LIFT or RAISE)
            text(x+14,y+5,w-28,22,o.text,14,o.on and WHITE or TEXT) text(x+14,y+25,w-28,18,o.card,12,o.on and WHITE or SOFT)
        else
            local fill,ink=lit and LIFT or RAISE,o.save and RED or TEXT
            if o.on then fill,ink=o.save and 0xb6423c or BLUE,WHITE
            elseif o.main then fill,ink=lit and 0x679eff or BLUE,WHITE
            elseif o.seg then fill=lit and LIFT or nil if not o.save then ink=lit and TEXT or SOFT end
            elseif o.left then fill=lit and LIFT or CARD end
            if fill then box(x,y,w,h,6,fill) end
            -- Longer names are written a little smaller.
            local size,room=o.size or 14,o.left and w-18 or w-8
            while size>10.5 and wide(o.text,size)>room do size=size-.5 end
            if o.left then text(x+12,y,w-16,h,o.text,size,ink) else text(x+4,y,w-8,h,o.text,size,ink,1) end
        end
    end
    box(X,540,CW,40,8,LIFT) box(X+1,541,CW-2,38,7,0x121417)
    D.icon(v,'right',(X+11)*u,551*u,18*u,BLUE)
    if U.line=='' then text(X+36,540,CW-52,40,L'输命令，或点上面的按钮；名字可以打拼音首字母',14,DIM) else text(X+36,540,CW-52,40,U.line,14,TEXT) end
    if U.beat then box(X+35+(U.line~='' and wide(U.line) or 0),551,1.5,18,0,BLUE) end
    local o=over and list[over]
    if o and (o.tip or o.run) then text(X,586,CW,24,o.tip and o.run and o.tip..'　 '..o.run or o.tip or o.run,13,SOFT)
    elseif U.msg~='' then text(X,586,CW,24,U.msg,13,U.good and GREEN or RED) end
    D.finish(v,12*u)
end
local last,count=nil,0
U.paints=0
-- u = how much bigger than the layout. Returns the picture, and whether it is new.
function U.draw(force,u)
    count=count+1
    if u and u~=U.u then U.u=u force=true end
    local pw,ph=floor(W*U.u+.5),floor(H*U.u+.5)
    if not v or v.w~=pw or v.h~=ph then if v and v.s.free then v.s.free() end v=D.new(pw,ph) last=nil end
    if force or U.stale or not list or count%10==0 then build() U.stale=false U.beat=floor(count/40)%2==0 end
    local over=U.mx and hit(U.mx,U.my)
    local key={U.head or '',U.line,U.msg,tostring(U.good),tostring(U.beat),tostring(over),tostring(C.dirty),S.backup or '',tostring(T3.now)}
    for _,o in ipairs(list) do key[#key+1]=floor(o.x)..','..floor(o.y)..','..(o.item or o.tab or o.text or '')..(o.on and '*' or '')..(o.save and '!' or '')..(o.bar and floor(o.bar*200) or '')..tostring(o.ink) end
    key=table.concat(key,'|')
    if key==last then return v,false end
    last=key U.paints=U.paints+1 U.more=false D.budget=8 paint(over)
    if U.more then last=nil end                                      -- new item pictures come in over a few frames
    return v,true
end
-- Small notes for the corner of the game picture.
local nv
function U.notes(lines,u)
    if nv and nv.s.free then nv.s.free() end nv=nil
    local w=0 for _,s in ipairs(lines) do w=max(w,D.width(s,13*u)) end
    nv=D.new(floor(w+28*u),floor((#lines*22+14)*u))
    D.box(nv,0,0,nv.w,nv.h,0,BG)
    for k,s in ipairs(lines) do D.text(nv,14*u,(7+(k-1)*22)*u,nv.w-14*u,22*u,s,13*u,TEXT) end
    D.finish(nv,8*u) nv.alpha=224
    return nv
end
return U
