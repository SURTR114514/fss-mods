-- Pictures laid over the game's window at the screen's own resolution, so nothing is blown up.
-- They belong to the game's window: they move, hide and close with it, and never take the focus.
local ffi=require('ffi')
local function api(name,sig) local h=ffi.C.LoadLibraryA('user32.dll') local p=ffi.C.GetProcAddress(h,name) assert(p~=nil,name) return ffi.cast(sig,p) end
local Create=api('CreateWindowExA','void*(__stdcall*)(uint32_t,const char*,const char*,uint32_t,int,int,int,int,void*,void*,void*,void*)')
local Show=api('ShowWindow','int(__stdcall*)(void*,int)')
local Update=api('UpdateLayeredWindow','int(__stdcall*)(void*,void*,const int32_t*,const int32_t*,void*,const int32_t*,uint32_t,const uint8_t*,uint32_t)')
local Move=api('SetWindowPos','int(__stdcall*)(void*,void*,int,int,int,int,uint32_t)')
local ToScreen=api('ClientToScreen','int(__stdcall*)(void*,int32_t*)')
local Client=api('GetClientRect','int(__stdcall*)(void*,int32_t*)')
local Find=api('FindWindowExA','void*(__stdcall*)(void*,void*,const char*,const char*)')
local Cursor=api('GetCursorPos','int(__stdcall*)(int32_t*)')
local Visible=api('IsWindowVisible','int(__stdcall*)(void*)')
local Alive=api('IsWindow','int(__stdcall*)(void*)')
local M={}
local pid,pt,rc=ffi.new('uint32_t[1]'),ffi.new('int32_t[2]'),ffi.new('int32_t[4]')
local game
local function mine(w) ffi.C.GetWindowThreadProcessId(w,pid) return pid[0]==ffi.C.GetCurrentProcessId() end
function M.game()
    if game and Alive(game)~=0 then return game end
    game=nil
    local w=nil
    repeat w=Find(nil,w,'CLASS_LIZSOFT_SOTES',nil) if w~=nil and mine(w) and Visible(w)~=0 then game=w return w end until w==nil
    w=ffi.C.GetForegroundWindow() if w~=nil and mine(w) then game=w return w end
end
-- left, top (on the screen), width, height of the picture inside the game's window
function M.area()
    local w=M.game() if not w then return end
    pt[0],pt[1]=0,0 ToScreen(w,pt) Client(w,rc)
    if rc[2]<200 or rc[3]<150 then return end
    return pt[0],pt[1],rc[2],rc[3]
end
function M.mouse() if Cursor(pt)~=0 then return pt[0],pt[1] end end
-- solid: the mouse stops here; otherwise it goes through to the game.
function M.new(solid)
    local o={shown=false}
    local wnd,zero,at,size=nil,ffi.new('int32_t[2]'),ffi.new('int32_t[2]'),ffi.new('int32_t[2]')
    local blend=ffi.new('uint8_t[4]',{0,0,255,1})
    -- v = picture to show or nil when it has not changed
    function o.put(v,x,y)
        if wnd and Alive(wnd)==0 then wnd=nil end
        if not wnd then
            wnd=Create(0x80000+0x8000000+0x80+(solid and 0 or 0x20),'Static','LUO_console',0x80000000+0x100,x,y,1,1,M.game(),nil,nil,nil)
            assert(wnd~=nil,'no window')
            v=v or o.last
        end
        if v then
            o.last=v blend[2]=v.alpha or 255 at[0],at[1],size[0],size[1]=x,y,v.w,v.h
            o.ok=Update(wnd,nil,at,size,v.s.dc,zero,0,blend,2)~=0
        elseif x~=o.x or y~=o.y then Move(wnd,nil,x,y,0,0,0x1+0x4+0x10) end
        o.x,o.y=x,y
        if not o.shown then Show(wnd,8) o.shown=true end
    end
    function o.hide() if o.shown then if wnd and Alive(wnd)~=0 then Show(wnd,0) end o.shown=false end end
    return o
end
return M
