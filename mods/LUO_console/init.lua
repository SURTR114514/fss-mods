-- LUO_console: a window for trying things out. Press ~ to open and close it.
-- Special Edition 2.0002j/e. Nothing is hooked into fights until a command needs it.
local ffi=require('ffi')
local mem=mod.mem
local build=mem.read_u32(mem.base()+mem.read_u32(mem.base()+0x3c)+8)
local en=build==0x6b21e796
if build~=0x6b21e77b and not en then mod.log('LUO_console: unsupported SE build') return end
local zh=not en and mem.read_cstr(mem.base()+0x51f680,12)=='SimHei'
-- Resolve all required entry points before installing hooks or allowing FFI calls.
local va={}
for _,name in ipairs{'actor_ai','body_hit_spawn','char_skill_find','char_skills_refresh',
    'char_status_inflict','char_take_hit','el_41b470','gfx_hud_extra',
    'gfx_hud_team','input_dik_produce','member_create','member_skills_learn',
    'room_formation','room_leader_set','room_member_leave','room_stats_refresh',
    'stat_table','sv_41a890','tm_41d780'} do
    va[name]=mod.sym.va(name)
    if not va[name] or va[name]==0 then mod.log('LUO_console disabled, missing symbol',name) return end
end
if mod.config and mod.config.get('enabled')==false then mod.log('LUO_console is switched off') end
local function part(name,...) return assert(loadfile(mod.dir..name..'.lua'))(...) end
local floor,min,max=math.floor,math.min,math.max

for _,s in ipairs{'int16_t __stdcall GetAsyncKeyState(int);','void* __stdcall GetForegroundWindow(void);',
    'uint32_t __stdcall GetWindowThreadProcessId(void*,uint32_t*);','uint32_t __stdcall GetCurrentProcessId(void);',
    'int __stdcall QueryPerformanceCounter(int64_t*);','int __stdcall QueryPerformanceFrequency(int64_t*);',
    'void* __stdcall GetModuleHandleA(const char*);','void* __stdcall GetProcAddress(void*,const char*);','void* __stdcall LoadLibraryA(const char*);'} do pcall(ffi.cdef,s) end
local K=ffi.C
local function far(dll,name,sig)
    local h=K.LoadLibraryA(dll) local p=h~=nil and K.GetProcAddress(h,name) or nil
    return p~=nil and ffi.cast(sig,p) or nil
end
local ime=far('imm32.dll','ImmAssociateContext','void*(__stdcall*)(void*,void*)')
local pointer=far('user32.dll','ShowCursor','int(__stdcall*)(int)')
local tick,rate=ffi.new('int64_t[1]'),ffi.new('int64_t[1]')
K.QueryPerformanceFrequency(rate)
local function now() K.QueryPerformanceCounter(tick) return tonumber(tick[0])*1000/tonumber(rate[0]) end

local names=part('names')
local names3=part('names3')
-- Chinese names belong to the Chinese translation mod. Read them from there when it is installed;
-- without it the Chinese page shows the game's Japanese names.
do
    local function key(s) return (s:gsub(' ',''):gsub('\227\128\128','')) end
    local zh={}
    for _,f in ipairs{'items','actors','system','ui'} do
        local data=mod.fs.read(mod.fs.game_dir..'mods\\LUO_Localization\\Languages\\zh-CN\\'..f..'.csv')
        for ja,cn in (data or ''):gmatch('\n"[^"\n]*","([^"\n]*)","([^"\n]*)"') do
            ja=key(ja) if ja~='' and cn~='' and not zh[ja] then zh[ja]=cn end
        end
    end
    for _,set in ipairs{'mob','boss','maze','area','item'} do
        local other=names3[set] or names3.mob
        for _,r in ipairs(names[set]) do local ja=other[r[1]][2] r[2]=zh[key(ja)] or ja end
    end
end
local T3=part('lang',mod,names,names3)
local L=T3.L
local C=part('commands',mod,names,part('clock',mod),part('boxes'),va,T3)
-- Item pictures: the 64 x 64 set of LUO_FinePixel when it is there, else the game's own.
local sheet,cells,atlas
local icons={}
local function itemicon(id)
    if icons[id]~=nil then return icons[id] end
    if not cells then
        cells={} for _,r in ipairs(mod.game.items.catalog() or {}) do cells[r.id]=r.icon end
        sheet=mod.game.sprites.sheet(en and 56 or 60)
        local data=mod.fs.read(mod.fs.game_dir..'mods\\LUO_FinePixel\\finepixel.atlas')
        if data and data:sub(1,4)=='LFA1' then
            local n=ffi.cast('const uint32_t*',data)
            if #data==12+n[1]*(4096+16384) then atlas={data=data,n=n[1],first=n[2]} end
        end
    end
    local cell=cells[id]
    if not cell then icons[id]=false return false end
    local k=atlas and cell-atlas.first+2
    if k and cell>=atlas.first and k<atlas.n then
        icons[id]={w=64,h=64,px=ffi.cast('const uint8_t*',atlas.data)+12+atlas.n*4096+k*16384}
        return icons[id]
    end
    if not sheet then icons[id]=false return false end
    local o={w=32,h=32,px=ffi.new('uint8_t[4096]')} local bx,by=cell%8*32,floor(cell/8)*32
    for y=0,31 do for x=0,31 do if by+y<sheet.h then
        local n=sheet.px[(by+y)*sheet.w+bx+x]
        local c=n~=0 and sheet.pal[n]
        if c then local q=(y*32+x)*4 o.px[q],o.px[q+1],o.px[q+2],o.px[q+3]=c[1],c[2],c[3],255 end
    end end end
    icons[id]=o return o
end
local ui=part('ui',mod,C,names,part('draw',part('text')),itemicon,T3)
local win=part('window')
local panel,corner=win.new(true),win.new(false)
local S=C.state

-- Open and closed -------------------------------------------------------------------------
local open,window,oldime=false,nil,nil
local px,py                                   -- where the window is, in pixels of the game's window
local shown=0
-- The game may have hidden the arrow. Undone on closing.
local function arrow(on)
    if not pointer then return end
    if on then local n repeat n=pointer(1) shown=shown+1 until n>=0 or shown>20
    else while shown>0 do pointer(0) shown=shown-1 end end
end
local function show(on)
    if on==open then return end
    open=on
    arrow(on)
    if not on then panel.hide() end
    if on then
        window=K.GetForegroundWindow()
        if ime and window~=nil then oldime=ime(window,nil) end       -- letters, not pinyin candidates
    else
        if ime and window~=nil and oldime~=nil then ime(window,oldime) end
        oldime=nil
    end
end
function ui.close() show(false) end
-- While it is open the game hears no keys. This is the one place keys become game input.
assert(mod.hook.typed(va.input_dik_produce,'int __thiscall(uint32_t,uint32_t)',{pre=function(ctx)
    if open then ctx.blocked=true ctx.ret=0 end
end}))
-- L also changes the leader, by a road of its own.
assert(mod.hook.typed(va.room_leader_set,'int __thiscall(uint32_t,uint32_t)',{pre=function(ctx)
    if open and not S.leading and K.GetAsyncKeyState(0x4c)<0 then ctx.blocked=true ctx.ret=0 end
end}))

local VK={[8]='back',[9]='tab',[13]='enter',[27]='esc',[33]='pgup',[34]='pgdn',[37]='left',[38]='up',[39]='right',[40]='down',
    [32]=' ',[0xbd]='-',[0x6d]='-',[0xbe]='.',[0x6e]='.'}
for k=0,9 do VK[48+k]=tostring(k) VK[96+k]=tostring(k) end
for k=65,90 do VK[k]=string.char(k+32) end
VK[0xba],VK[0xbb],VK[0xbc],VK[0xbf],VK[0xdb],VK[0xdc],VK[0xdd],VK[0xde],VK[0x6b],VK[0x6a],VK[0x6f]=';','=',',','/','[','\\',']',"'",'+','*','/'
-- With Shift, on the main part of the keyboard.
local UP={[0x31]='!',[0x32]='@',[0x33]='#',[0x34]='$',[0x35]='%',[0x36]='^',[0x37]='&',[0x38]='*',[0x39]='(',[0x30]=')',
    [0xbd]='_',[0xbb]='+',[0xba]=':',[0xbc]='<',[0xbe]='>',[0xbf]='?',[0xdb]='{',[0xdc]='|',[0xdd]='}',[0xde]='"'}
for k=65,90 do UP[k]=string.char(k) end
local OPENKEY={0xc0,0x2d,0x13,0x24}            -- ~ Insert Pause Home
local down={}
local pid=ffi.new('uint32_t[1]')
local function front()
    local w=K.GetForegroundWindow() if w==nil then return false end
    K.GetWindowThreadProcessId(w,pid) return pid[0]==K.GetCurrentProcessId()
end
-- 'new' on the press, 'again' while held.
local function press(vk,t)
    if K.GetAsyncKeyState(vk)>=0 then down[vk]=nil return end
    if not down[vk] then down[vk]=t+400 return 'new' end
    if t>=down[vk] then down[vk]=t+40 return 'again' end
end

local left,top,cw,ch,scale=0,0,1280,720,1
local function place()
    local a,b,c,e=win.area()
    if not a then return false end
    if px and (c~=cw or e~=ch) then px,py=nil,nil end
    left,top,cw,ch=a,b,c,e
    scale=max(.6,floor(min(ch/960,cw/1000)*40)/40)
    local w,h=floor(ui.W*scale),floor(ui.H*scale)
    px=max(120*scale-w,min(cw-120*scale,px or (cw-w)/2)) py=max(0,min(ch-46*scale,py or (ch-h)/2))
    px,py=floor(px),floor(py)
    return true
end
local function clicked(x,y)
    if S.tp then
        S.tp=nil
        local m=mod.game.mouse.get() local w=mod.game.coordinates.target()
        if m and m.world_x and w and C.free() then
            local b=mem.read_u32(w.actor+0x40)
            mod.game.coordinates.set(nil,m.world_x-floor(mem.read_i32(b+0xc)/2),m.world_y-mem.read_i32(b+0x10))
            ui.say(true,L('瞬移到 %s，%s',floor(m.world_x/100),floor(m.world_y/100)))
        end
        return
    end
    return ui.click(x-px,y-py)
end
local drag
local function input(t)
    for vk,k in pairs(VK) do
        local p=press(vk,t)
        if p and (p=='new' or k=='back' or k=='up' or k=='down') then
            if UP[vk] and K.GetAsyncKeyState(16)<0 then k=UP[vk] end
            ui.key(k)
            if not open then return end
        end
    end
    local x,y=win.mouse() if not x then return end
    x,y=x-left,y-top
    ui.hover(x-px,y-py)
    local p=press(1,t)
    if p=='new' then
        local inside=x>=px and x<px+ui.W*scale and y>=py and y<py+ui.H*scale
        if S.tp and x>=0 and y>=0 and x<cw and y<ch then clicked(x,y)
        elseif inside and clicked(x,y)=='drag' then drag={x-px,y-py} end
        if not open then return end
    elseif not down[1] then drag=nil end
    if drag then px,py=x-drag[1],y-drag[2] place() end
    if press(2,t)=='new' and S.tp then S.tp=nil ui.say(true,L'瞬移取消') end
end

-- Small notes in the corner: frame rate, place, dummies ------------------------------------
local note,noted
local function notes()
    local t=ui.time
    local lines={}
    if S.fps then lines[#lines+1]=L('帧率 %d    平均 %.1f    最长 %.1f 毫秒',t.fps or 0,t.mean or 0,t.worst or 0) end
    if S.info then
        local w=mod.game.coordinates.target()
        if w then
            local a=C.area()
            lines[#lines+1]=C.where(a)..' '..tostring(a)..'    x '..floor(w.x/100)..'  y '..floor(w.y/100)..'    '..L'怪物'..' '..#C.foes()
        end
    end
    for _,m in ipairs(S.dummies) do lines[#lines+1]=L('靶子 %s    这一下 %d    合计 %d（%d 下）',C.mobname(m.code),m.hit,m.total,m.hits) end
    if not S.nohud then
        if S.paused then lines[#lines+1]=L'已暂停' elseif S.speed then lines[#lines+1]=L('慢放 %s 倍',S.speed) end
        if S.nosave then lines[#lines+1]=L'现在存不了档' end
    end
    if S.tp then lines[#lines+1]=L'点一下要去的地方，右键取消' end
    if #lines==0 then note=nil noted=nil return end
    local key=scale..T3.now..table.concat(lines,'\n')
    if key==noted then return end
    noted=key note={v=ui.notes(lines,scale),new=true}
end

-- Options page ----------------------------------------------------------------------------
local function label(c,j,e)
    if en then return e end
    local s=zh and c or j
    for _,sig in ipairs{'int __stdcall MultiByteToWideChar(unsigned,int,const char*,int,unsigned short*,int);',
        'int __stdcall WideCharToMultiByte(unsigned,int,const unsigned short*,int,char*,int,const char*,int*);'} do pcall(ffi.cdef,sig) end
    local w,b=ffi.new('unsigned short[128]'),ffi.new('char[256]')
    local n=K.MultiByteToWideChar(65001,8,s,#s,w,128)
    return ffi.string(b,K.WideCharToMultiByte(zh and 936 or 932,0,w,n,b,256,nil,nil))
end
local function options()
    local native=mod.ui and mod.ui.native
    local title=mod.sym.va('opt_title_str')
    if not native or not title or title==0 then return end
    local ID='LUO_console'
    local page=assert(native.page{id=ID,entry=label('调试控制台','デバッグ設定','Debug console'),title=label('调试控制台','デバッグ設定','Debug console'),entry_help=label('LUO 控制台的开关和快捷键。','コンソールの設定を変更します。','Configure the LUO console.'),rows={
        {label=label('控制台','コンソール','Console'),labels={label('开启','オン','On'),label('关闭','オフ','Off')},default=1,help=label('关闭后，快捷键不起作用。','オフにするとキーは無効です。','Disable the shortcut when off.'),
            get=function() return mod.config.get('enabled')==false and 2 or 1 end,set=function(v) mod.config.set('enabled',v==1) end},
        {label=label('快捷键','開閉キー','Shortcut'),labels={'~','Insert','Pause','Home'},default=1,help=label('打开和关闭控制台的键。','コンソールを開閉するキーです。','Open or close the console.'),
            get=function() return mod.config.get('key') or 1 end,set=function(v) mod.config.set('key',v) end}}})
    mod.log('Console options ready',en and 'EN' or zh and 'CN' or 'JP')
    -- Account for the extra native row on this edition, only while our page is active.
    assert(mod.hook.typed(mod.sym.va('ui_list_new'),'int __thiscall(void*, int, int, int, int, int, int)',{pre=function(c)
        local a=c.args
        if a[2]==40 and a[3]==56 and a[4]==9 and a[5]==2 and a[6]==9 and native.status().open==ID then a[4],a[6]=#page.rows+3,#page.rows+3 end
    end}))
    assert(mod.hook.typed(mod.sym.va('ui_list_add'),'int __thiscall(void*, int, int)',{pre=function(c)
        local a=c.args
        if a[2]==0 and a[3]==26 and native.status().open==ID and page.list==tonumber(ffi.cast('uintptr_t',a[1])) then c.blocked,c.ret=true,-1 end
    end}))
end

-- Every frame -----------------------------------------------------------------------------
ui.time={}
local frames,failed,bad=0,0,nil
local since,sum,most,own,seen=nil,0,0,0,0
local prev
local function step()
    local t=now()
    if prev then local g=t-prev sum=sum+g most=max(most,g) seen=seen+1 end
    prev=t since=since or t
    if t-since>=1000 then
        ui.time={fps=floor(seen*1000/(t-since)+0.5),mean=sum/seen,worst=most,own=own/seen}
        since,sum,most,own,seen=t,0,0,0,0
    end
    frames=frames+1
    if frames==100 then local ok,why=pcall(options) if not ok then mod.log('LUO_console options off',why) end end
    C.frame()
    local on=mod.config==nil or mod.config.get('enabled')~=false
    if not on then show(false) end
    if on and front() then
        if press(OPENKEY[mod.config and mod.config.get('key') or 1] or 0xc0,t)=='new' then show(not open) end
        if open and place() then input(t) end
    end
    if frames%6==0 or S.tp then notes() end
    local here=(open or note) and place()
    if note and here then corner.put(note.new and note.v or nil,left+floor(12*scale),top+floor(ch*.215)) note.new=false else corner.hide() end
    if open and here and not S.tp then
        if frames%30==0 or not ui.head then
            local a=C.area() ui.head=(a and C.where(a)..'  '..a or L'标题画面')..'      '..L('%s 帧',ui.time.fps or 0)
        end
        local v,new=ui.draw(false,scale)
        panel.put((new or not panel.last) and v or nil,left+px,top+py)
    else panel.hide() end
    own=own+now()-t
end
mod.on_frame(function()
    if failed>=5 then return end
    local ok,why=pcall(step)
    if not ok then
        failed=failed+1 mod.log('LUO_console error: '..tostring(why))
        if failed>=5 then pcall(show,false) open=false pcall(corner.hide) mod.log('LUO_console stopped') end
    end
end)
package.loaded.luoConsole={ui=ui,C=C,lang=T3,show=show,isopen=function() return open end,at=function() return px,py,scale,cw,ch end,panel=panel,corner=corner,
    dump=function(which,path) local v=(which=='notes' and corner or panel).last if v then mod.fs.write(path,ffi.string(ffi.cast('const char*',ffi.new('uint32_t[2]',v.w,v.h)),8)..ffi.string(ffi.cast('const char*',v.px),v.w*v.h*4)) end return v~=nil end}
mod.log('LUO_console ready')
