-- LUO_FinePixel 0.2.4-preview.1: every bag item gets an icon of its own.
-- finepixel.bin holds only art made for this mod: two bag plates and one cell per item, plus colours
-- for the palette slots the game leaves unused. The game's own 256 cells and palette are read from
-- the player's copy at start, the new cells go below them, and each item row is pointed at its cell.
-- Items without art of their own here keep the game's icon.
-- Nothing here reaches a save: the game stores item numbers, never icon cells.
-- mods/LUO_FinePixel.dll adds the 64x64 version on top when the window is large enough.
local ffi=require('ffi')
local m,game,res=mod.mem,mod.game,mod.res
-- DATA 1451 is also a dialogue portrait in sotesd.dll. A nil/zero overlay
-- handle matches every module, even though the two EXE banks report module 0.
local SHEET,exe=1451,m.base()
local build=m.read_u32(exe+m.read_u32(exe+0x3c)+8)
if build~=0x6b21e77b and build~=0x6b21e796 then mod.log('Unsupported SE build') return end
local BANKS=build==0x6b21e796 and {56,446} or {60,450} -- menu and pickup sprites
local TABLE,ROW,ICON=assert(mod.sym.va('item_table')),940,0x54

local file=assert(io.open(mod.dir..'finepixel.bin','rb'))
local data=file:read('*a')
file:close()
assert(data:sub(1,4)=='LFP2','LUO_FinePixel: mismatched finepixel.bin')
local function n32(at) local a,b,c,d=data:byte(at+1,at+4) return a+b*256+c*65536+d*16777216 end
local count,first,height,slots=n32(4),n32(8),n32(12),n32(16)
local own=20+4*count                  -- one byte per item: 1 = has a cell here
local slot=own+count                  -- palette slots, then their colours
local plate=slot+4*slots              -- two 32x32 plates, then the new rows
local pixels=plate+2048
assert(first==256 and #data==pixels+256*(height-1024),'LUO_FinePixel: truncated finepixel.bin')

-- Check everything before changing anything.
local rows={}
for i=0,count-1 do
    local p=TABLE+ROW*i
    if m.read_u32(p)~=n32(20+4*i) then
        mod.log('item table differs from SE 2.0002 at row '..i..', icons left alone')
        return
    end
    rows[i]=p
end
local stock=assert(res.read('DATA',SHEET,exe),'icon sheet')
local old=assert(game.sprites.decode(stock))
assert(old.w==256 and old.h==1024,'icon sheet size')
for _,b in ipairs(BANKS) do
    local info=assert(game.sprites.bank(b),'icon bank')
    assert(info.res==SHEET and info.module==0,"icon bank "..b.." already replaced")
end

local img=game.sprites.image(256,height)
for i=0,255 do img.pal[i]=old.pal[i] end
for k=0,slots-1 do
    local at=slot+slots+3*k
    img.pal[data:byte(slot+k+1)]={data:byte(at+1,at+3)}
end
local raw=ffi.cast('const uint8_t*',data)
ffi.copy(img.px,old.px,256*1024)
for k=0,1 do for y=0,31 do ffi.copy(img.px+256*y+32*k,raw+plate+1024*k+32*y,32) end end
ffi.copy(img.px+256*1024,raw+pixels,256*(height-1024))
local blob=game.sprites.encode(img,stock)
-- All or nothing: every step notes how to undo itself, and any failure puts the stock icons back.
local undo={}
-- The item table sits in a read-only section, so plain writes are refused there: patch it, then
-- read the row back, because a refused write is otherwise silent.
local function u16(v) return string.char(v%256,math.floor(v/256)) end
local function point(p,cell)
    local was=assert(m.read_u16(p+ICON),'item row unreadable')
    undo[#undo+1]=function() return m.patch(p+ICON,u16(was)) and m.read_u16(p+ICON)==was end
    assert(m.patch(p+ICON,u16(cell)) and m.read_u16(p+ICON)==cell,'item row refused')
end
-- Drop the bank's decoded frames and trim records; the next draw makes new ones from the current sheet.
local function refresh()
    for _,b in ipairs(BANKS) do
        local slot=game.sprites.bank(b).slot
        assert(game.sprites.reload(b),'icon bank reload')
        assert(m.write_u32(slot+0x34,0),'icon bank trim')
    end
    return true
end
local done=0
local ok,why=pcall(function()
    for i=0,count-1 do
        local item=game.items.def(n32(20+4*i))
        if data:byte(own+i+1)==1 then
            point(rows[i],first+i)
            if item and item.ptr~=rows[i] then point(item.ptr,first+i) end
        end
        done=done+1
    end
    assert(res.set('DATA',SHEET,blob,exe),'icon sheet refused')
    undo[#undo+1]=function() res.clear('DATA',SHEET,exe) return refresh() end
    refresh()
end)
if not ok then
    local left=0
    for i=#undo,1,-1 do
        local good,back=pcall(undo[i])
        if not (good and back) then left=left+1 end
    end
    mod.log('icons not replaced after '..done..' items: '..tostring(why))
    mod.log(left==0 and 'stock icons restored' or 'could not restore '..left..' changes, restart without this mod')
    return
end
-- The loader's sheet() reads past resource overlays, so other mods that copy an icon (the quick
-- heal tag) would look for the new cells in the old sheet. Hand them the new one.
local sheet=game.sprites.sheet
game.sprites.sheet=function(b)
    if b==BANKS[1] or b==BANKS[2] then return img:clone(),blob end
    return sheet(b)
end
mod.log(done..' item icons, cells '..first..'..'..first+count-1)
