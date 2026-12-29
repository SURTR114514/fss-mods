-- The speed of the room: pause, one tick at a time, slow motion.
-- room_loop lets the world tick whenever its budget, fed with the real time since the last look, is over
-- 16 ms, and paints in between. Only that feed is scaled here, so keys, sounds, menus and painting go on
-- at their own pace and nothing has to catch up afterwards. Japanese Special Edition 2.0002j.
local mod=...
local ffi=require('ffi')
local mem=mod.mem
local K={}
local loop=mod.sym.va('room_loop')
local AT=loop and loop~=0 and loop+0xeb
local BACK=AT and AT+5
local OLD='\43\215\141\12\2'                   -- sub edx,edi / lea ecx,[edx+eax]
local cell
local function le(v) v=v%4294967296 return string.char(v%256,math.floor(v/256)%256,math.floor(v/65536)%256,math.floor(v/16777216)) end
local function install()
    if cell then return true end
    if not AT or mem.read_bytes(AT,5)~=OLD then return false end
    pcall(ffi.cdef,'void* __stdcall VirtualAlloc(void*,size_t,uint32_t,uint32_t);')
    local p=ffi.C.VirtualAlloc(nil,4096,0x3000,0x40)
    if p==nil then return false end
    local at=tonumber(ffi.cast('uint32_t',ffi.cast('uintptr_t',p)))
    local num,frac,one,code=le(at),le(at+4),le(at+8),at+16
    -- In: eax now, edi the last look, edx the budget. Out: ecx the new budget, eax kept.
    local s='\80\41\248'                       -- push eax / sub eax,edi
        ..'\15\175\5'..num..'\3\5'..frac       -- imul eax,[num] / add eax,[frac]
        ..'\15\182\200\137\13'..frac           -- movzx ecx,al / mov [frac],ecx
        ..'\193\232\8\141\12\16'               -- shr eax,8 / lea ecx,[eax+edx]
        ..'\161'..one..'\133\192\116\12'       -- mov eax,[one] / test eax,eax / jz +12
        ..'\139\200\199\5'..one..'\0\0\0\0'    -- mov ecx,eax / mov dword [one],0
        ..'\88'                                -- pop eax
    s=s..'\233'..le(BACK-(code+#s+5))
    local c=ffi.cast('uint32_t*',p)
    c[0],c[1],c[2]=256,0,0
    ffi.copy(ffi.cast('char*',p)+16,s,#s)
    if not mem.patch(AT,'\233'..le(code-(AT+5))) then return false end
    cell=c
    return true
end
-- 1 is the game's own speed, 0 stops it. false: this place in the game is not what it should be.
function K.speed(v)
    if v==1 and not cell then return true end
    if not install() then return false end
    cell[0]=math.floor(v*256+.5) cell[2]=0
    return true
end
-- Exactly one tick, 17 being the smallest budget that gives one. False while the last one is still due.
function K.step() if not cell or cell[2]~=0 then return false end cell[2]=17 return true end
function K.peek() return cell and cell[0] or 256,cell and cell[2] or 0 end
return K
