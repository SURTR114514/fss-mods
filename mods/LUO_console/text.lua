-- Pictures and letters from Windows itself: a DIB to paint on, the Windows font of the language to write with.
local ffi=require('ffi')
local function lib(dll) local h=ffi.C.GetModuleHandleA(dll) if h==nil then h=ffi.C.LoadLibraryA(dll) end return h end
local function api(dll,name,sig) local p=ffi.C.GetProcAddress(lib(dll),name) assert(p~=nil,name) return ffi.cast(sig,p) end
local CreateDC=api('gdi32.dll','CreateCompatibleDC','void*(__stdcall*)(void*)')
local DeleteDC=api('gdi32.dll','DeleteDC','int(__stdcall*)(void*)')
local CreateDIB=api('gdi32.dll','CreateDIBSection','void*(__stdcall*)(void*,const void*,unsigned,void**,void*,unsigned)')
local Select=api('gdi32.dll','SelectObject','void*(__stdcall*)(void*,void*)')
local Delete=api('gdi32.dll','DeleteObject','int(__stdcall*)(void*)')
local CreateFont=api('gdi32.dll','CreateFontW','void*(__stdcall*)(int,int,int,int,int,unsigned,unsigned,unsigned,unsigned,unsigned,unsigned,unsigned,unsigned,const uint16_t*)')
local SetColor=api('gdi32.dll','SetTextColor','unsigned(__stdcall*)(void*,unsigned)')
local SetBkMode=api('gdi32.dll','SetBkMode','int(__stdcall*)(void*,int)')
local Extent=api('gdi32.dll','GetTextExtentPoint32W','int(__stdcall*)(void*,const uint16_t*,int,int32_t*)')
local Blit=api('gdi32.dll','BitBlt','int(__stdcall*)(void*,int,int,int,int,void*,int,int,unsigned)')
local Flush=api('gdi32.dll','GdiFlush','int(__stdcall*)()')
local DrawText=api('user32.dll','DrawTextW','int(__stdcall*)(void*,const uint16_t*,int,int32_t*,unsigned)')
local Wide=api('kernel32.dll','MultiByteToWideChar','int(__stdcall*)(unsigned,unsigned,const char*,int,uint16_t*,int)')
local buf=ffi.new('uint16_t[512]')
local function wide(s) return Wide(65001,0,s,#s,buf,511) end
local function name(s) local b=ffi.new('uint16_t[33]') for k=1,#s do b[k-1]=s:byte(k) end return b end
local face='Microsoft YaHei UI'
local fonts={}
local function font(size,bold)
    local key=face..size..(bold and 'b' or '')
    if not fonts[key] then fonts[key]=CreateFont(-size,0,0,0,bold and 700 or 400,0,0,0,1,0,0,5,0,name(face)) end
    return fonts[key]
end
local T={}
local probe=CreateDC(nil)
local size2,rect=ffi.new('int32_t[2]'),ffi.new('int32_t[4]')
local known,count={},0
function T.face(s) face=s end
function T.width(s,size,bold)
    local key=face..size..(bold and 'b' or ' ')..s
    local w=known[key]
    if not w then
        if count>4000 then known,count={},0 end
        Select(probe,font(size,bold)) Extent(probe,buf,wide(s),size2)
        w=size2[0] known[key]=w count=count+1
    end
    return w
end
function T.surface(w,h)
    local dc=CreateDC(nil)
    local head=ffi.new('int32_t[11]',{40,w,-h,1+32*65536,0,0,0,0,0,0,0})
    local bits=ffi.new('void*[1]')
    local dib=CreateDIB(dc,head,0,bits,nil,0)
    assert(dc~=nil and dib~=nil and bits[0]~=nil,'no picture surface')
    local old=Select(dc,dib) SetBkMode(dc,1)
    return {dc=dc,px=bits[0],free=function() Select(dc,old) Delete(dib) DeleteDC(dc) end}
end
function T.write(v,list)
    local dc,last,ink=v.s.dc
    for _,t in ipairs(list) do
        local f=font(t[6],t[9])
        if f~=last then Select(dc,f) last=f end
        if t[7]~=ink then ink=t[7] SetColor(dc,ink%256*65536+math.floor(ink/256)%256*256+math.floor(ink/65536)) end
        rect[0],rect[1],rect[2],rect[3]=t[1],t[2],t[1]+t[3],t[2]+t[4]
        DrawText(dc,buf,wide(t[5]),rect,0x8000+0x800+0x20+4+t[8])     -- one line, centred in height, ... when too long
    end
    Flush()
end
-- Makes every pixel solid again (GDI writes letters with nothing in the fourth byte): one OR with 0xff000000.
local mask
function T.solid(v)
    if not mask or mask.w<v.w or mask.h<v.h then
        if mask then mask.s.free() end
        mask={w=math.max(v.w,mask and mask.w or 0),h=math.max(v.h,mask and mask.h or 0)} mask.s=T.surface(mask.w,mask.h)
        local p,n,all=ffi.cast('uint32_t*',mask.s.px),64,mask.w*mask.h
        for k=0,63 do p[k]=0xff000000 end
        while n<all do local m=math.min(n,all-n) ffi.copy(p+n,p,m*4) n=n+m end
    end
    Blit(v.s.dc,0,0,v.w,v.h,mask.s.dc,0,0,0xee0086) Flush()                    -- SRCPAINT
end
return T
