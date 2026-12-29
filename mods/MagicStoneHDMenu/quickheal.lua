-- Shows what F2 (quick heal) would do right now: the item, how many are left, and for whom.
-- The game's own chooser gives the answer, so its rules and its settings always hold.
-- It only reads and compares. Nothing here writes to the game.
-- Steam Special Edition JP/EN. Returns the function to run once per frame.
local mod,hd,say,cn=...
local ffi=require('ffi')
local mem,game=mod.mem,mod.game
local d,i,u=mem.read_u32,mem.read_i32,mem.read_u16
local floor,min,max=math.floor,math.min,math.max

local OPTION=8                        -- the row "quick heal tag" of the settings page
-- The live banks have different indices even though both sheets are DATA 1451.
local ICONS=d(mem.base()+d(mem.base()+0x3c)+8)==0x6b21e796 and 56 or 60
local itemSheet=assert(game.sprites.bank(ICONS),'item icon bank')
assert(itemSheet.res==1451 and itemSheet.cell_w==32 and itemSheet.cell_h==32,'item bank layout')
local CELL=mod.sym.va('rd_496240')+0x60 -- both builds; verify the function prologue below
local PICK=assert(mod.sym.va('room_item_pick'))
local HP,CURE=8,10                    -- item effects
local WHITE,RED=0xffffff,0x6e78ff     -- 0xBBGGRR
local PINK,BLUE=0xbe96ff,0xffd282
local INK={[100000102]=BLUE}          -- Sana's name is blue in the party list
local EDGE,RIM,FILL=0xff42424a,0xff848a96,0xd1202634 -- the pewter of the stock panels
local H,TOP=32,12                     -- picture height, and where the frame starts in it

local function same(va,code)
    local got=mem.read_bytes(va,#code/2)
    return got and got:gsub('.',function(c) return ('%02x'):format(c:byte()) end)==code
end
assert(same(CELL,'518b442418894c2400') and same(PICK,'83ec1ca1') and d(PICK+4)==assert(mod.sym.va('g_world')),'unknown game build')
local choose=ffi.cast('int (__thiscall *)(uint32_t,uint32_t*,int,int,int)',PICK)
local target=ffi.new('uint32_t[1]')
local NONE=cn('没有可用的药')
local TIMES=cn('×')
pcall(ffi.cdef,'uint32_t GetTickCount(void);') -- another mod may have declared it
local clock=ffi.C.GetTickCount

-- The F-key strip slides aside for the enemy panel. Its own draw call tells where it is.
local bar={at=-1000}
assert(mod.hook.entry(CELL,function(c)
    local a=ffi.cast('const int32_t*',c.esp)
    if a[2]%65536==1 then bar.rise,bar.aside,bar.at=a[4],a[5],clock() end
end),'F-key strip not found')

local function text(p,cap)
    local s=p~=0 and mem.read_bytes(p,cap)
    return s and s:match('^%Z*') or ''
end
local function width(s)
    local n,k=0,1
    while k<=#s do
        if s:byte(k)>=0x81 then n,k=n+12,k+2 else n,k=n+6,k+1 end
    end
    return n
end
-- Same order as the F2 handler.
local function pick(room)
    local function try(kind,arg,limit)
        local n=choose(room,target,kind,arg,limit)
        return n>=0 and n or nil
    end
    return try(HP,0,350) or u(room+0x405c)==0 and try(CURE,6,0) or try(HP,0,750)
        or u(room+0x405e)==0 and try(HP,0,0) or nil
end
-- Would F2 have treated anybody, had there been an item for it?
local function hurt(room)
    local poison,scratch=u(room+0x405c)==0,u(room+0x405e)==0
    for k=0,7 do
        local slot=d(room+0x4030+4*k)
        if slot~=0 and d(slot+0x9e4)==1 and d(slot+0xa10)~=100000104 then
            local a=d(slot+0xa14)
            local s=a~=0 and d(a+0x760) or 0
            if s~=0 and d(a+0x15928)==0 and u(s+0x44e)==0 then
                local hp,base=i(s+0x54),i(s+0x58)
                local cap=base+i(s+0x84)+i(s+0x9c)
                if poison and u(s+0x458)>100 then return true end
                if base>0 and cap>0 and (scratch and floor(hp*1000/cap)<1000 or floor(hp*1000/base)<=750) then return true end
            end
        end
    end
end
local function look(room)
    if u(room+0x4070)==2 then return end -- an item chosen in the menu is on its way
    local n=pick(room)
    if not n then return hurt(room) and {none=true,name=NONE,who=''} or nil end
    local rec=room+0x2010+16*n
    local id,def=d(rec),d(rec+0xc)
    local left=0
    for k=0,u(room+0x4010)-1 do
        local r=room+0x2010+16*k
        if d(r)==id and u(r+0xa)%256==0 then left=left+u(r+8) end
    end
    local slot=target[0]
    local stats=d(d(slot+0xa14)+0x760)
    return {icon=u(def+0x54),name=text(def+4,0x50)..' '..TIMES..left,who=text(stats,0x50),ink=INK[d(slot+0xa10)] or PINK}
end

local sheet
local icons={}
-- One cell of the stock sheet as RGBA rows, with the size of its opaque part.
local function icon(cell)
    if icons[cell]~=nil then return icons[cell] end
    sheet=sheet or assert(game.sprites.sheet(ICONS),'item icons')
    local left,top,right,bottom=32,32,-1,-1
    local bx,by=cell%8*32,floor(cell/8)*32
    local function at(x,y) return sheet.px[(by+y)*sheet.w+bx+x] end
    for y=0,31 do for x=0,31 do if by+y<sheet.h and at(x,y)~=0 then
        left,right=min(left,x),max(right,x)
        top,bottom=min(top,y),max(bottom,y)
    end end end
    if right<0 then icons[cell]=false return false end
    local o={w=right-left+1,h=bottom-top+1,left=left,top=top,px={}}
    for y=0,o.h-1 do for x=0,o.w-1 do
        local n=at(left+x,top+y)
        local c=n~=0 and sheet.pal[n]
        o.px[y*o.w+x]=c and 0xff000000+c[3]*65536+c[2]*256+c[1] or false
    end end
    icons[cell]=o
    return o
end
local tag
-- LUO_FinePixel, when installed, redraws an icon from its 64x64 art. It wants the corner of the
-- whole 32x32 cell in the visible view, once a frame, and skips pixels that do not show the icon.
local fine
do
    local dll=ffi.C.GetModuleHandleA('LUO_FinePixel.dll')
    local p=dll~=nil and ffi.C.GetProcAddress(dll,'LUOFinePixelIconV1') or nil
    if p~=nil then fine=ffi.cast('int (__cdecl *)(int,int,int)',p) end
end
local function paint(s)
    local key=(s.icon or '')..'|'..s.name..'|'..s.who
    if tag and tag.key==key then return tag end
    local pic=s.icon and icon(s.icon)
    local x=pic and 5+pic.w+4 or 6
    local line=s.who~='' and s.name..' '..s.who or s.name
    local w=x+width(line)+6
    local img=mod.image.new(w,H)
    local px=ffi.cast('uint32_t*',img.px)
    for y=TOP,H-1 do for c=0,w-1 do
        local e=min(c,w-1-c,y-TOP,H-1-y)
        px[y*w+c]=e==0 and EDGE or e==1 and RIM or FILL
    end end
    if pic then
        local y0=H-3-pic.h
        for y=max(0,-y0),pic.h-1 do for c=0,pic.w-1 do
            local v=pic.px[y*pic.w+c]
            if v then px[(y0+y)*w+5+c]=v end
        end end
    end
    tag={key=key,cell=pic and s.icon,ix=pic and 5-pic.left,iy=pic and H-3-pic.h-pic.top,img=img,w=w,x=x,line=line,split=s.who~='' and #s.name+1 or #line,first=s.none and RED or WHITE,second=s.ink or WHITE}
    return tag
end

local frames,failed,said=0,0,false
local state,area,view,hudShift
local function hide() if said then say(0,0,nil,0,0,0) said=false end end
local function step()
    frames=frames+1
    if hd(0,0,0)~=1 or hd(0,OPTION,0)~=1 then return hide() end
    local w=game.roster.world()
    local here=w and w.room and w.room~=0 and game.map.get()
    -- The strip is up only while the player is in control and nothing covers it.
    if not here or (clock()-bar.at)%4294967296>120 or bar.rise<1000 then state=nil return hide() end
    local loop=d(w.world+0x1044)
    if loop==0 or d(loop+0x20)==1 or u(loop+0x2c)~=0 or d(w.world+0x3760)~=0 or game.map.event() then
        state=nil return hide()
    end
    if state==nil or here.area~=area or frames%4==0 then
        area=here.area
        state=look(w.room) or false
    end
    if not view or frames%16==0 then
        local g=mod.gfx.info()
        view=g.view_w or 640
        local side=floor((view-640)/2)
        hudShift=side+floor(side*(g.hud or 0)/100)
    end
    if not state then return hide() end
    local t=paint(state)
    -- 440 + 32 a key, 200 to the left when the enemy panel is out.
    local x=max(4,min(472-floor(200*bar.aside/1000)+hudShift-1,view-t.w-4))
    local y=421
    local got=say(x+t.x,y+4,t.line,t.split,t.first,t.second)
    said=true
    if got==1 then
        mod.gfx.image(t.img,x,y-TOP)
        if fine and t.cell then fine(x+t.ix,y-TOP+t.iy,t.cell) end
    elseif got==2 then hide() end
end
mod.log('Quick heal tag ready')
return function()
    if failed>=3 then return end
    local ok,why=pcall(step)
    if not ok then failed=failed+1 pcall(hide) mod.log('Quick heal tag error: '..tostring(why)) end
end
