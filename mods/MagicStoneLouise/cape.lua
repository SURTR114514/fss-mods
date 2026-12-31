-- The field cape: the one outfit with a cut of its own. cape.bin holds only what is drawn over Louise's sheets, 396
-- poses, each as runs of colour numbers: a short cape with a gold edge, an amber clasp and a longer skirt.
-- Her moves are told by the number of the sheet they are on, so the numbers stay and what they show is exchanged.
local ffi=require('ffi')
return function(mod,C,sheets)                      -- sheets: {bank=,image=} for walking, braking, the Ward
    local m,s=mod.mem,mod.game.sprites
    local f=assert(io.open(mod.dir..'cape.bin','rb'))
    local bytes=f:read('*a') f:close()
    assert(bytes:sub(1,4)=='LCP1','cape.bin')
    local p=ffi.cast('const uint8_t*',bytes)
    local function u16(at) return p[at]+256*p[at+1] end
    local count=u16(4)
    local at,maps=12,{}
    for k=1,3 do
        maps[k]=at
        local cells=u16(4+2*k)
        assert(cells==sheets[k].image.w/80*sheets[k].image.h/80,'cape.bin does not fit the sheets')
        at=at+2*cells
    end
    local first={}
    for k=1,count do
        first[k]=at
        local runs=u16(at)
        at=at+2
        for _=1,runs do at=at+3+p[at+2] end
    end
    assert(at==#bytes,'truncated cape.bin')
    for k,q in ipairs(sheets) do
        local plain=q.image
        local cut=plain:clone()
        for cell=0,u16(4+2*k)-1 do
            local id=u16(maps[k]+2*cell)
            if id~=0 then
                local left=id>=32768
                local a=first[id%32768]
                local base=math.floor(cell/8)*80*640+cell%8*80
                local runs=u16(a)
                a=a+2
                for _=1,runs do
                    local x,n,to=p[a],p[a+2],base+p[a+1]*640
                    if left then to=to+79-x for j=0,n-1 do cut.px[to-j]=p[a+3+j] end
                    else ffi.copy(cut.px+to+x,p+a+3,n) end
                    a=a+3+n
                end
            end
        end
        local bank=assert(s.new_bank{like=q.bank,image=cut,mirror=s.bank(q.bank).mirror})
        local one,two=s.bank(q.bank),s.bank(bank)
        q.slot,q.plain,q.cape=one.slot,one.res,two.res
        q.size=plain.w*plain.h
        q.px={[false]=ffi.new('uint8_t[?]',q.size),[true]=cut.px}
        ffi.copy(q.px[false],plain.px,q.size)
        -- Every cell has a record of its filled part. The game makes them at the first decoding and keeps them, so a
        -- sheet first seen without the cape would clip it later: hand over one record that fits both cuts.
        local cells=u16(4+2*k)
        local rec=ffi.new('int32_t[?]',6*cells)
        local a,b=plain.px,cut.px
        for c=0,cells-1 do
            local from=math.floor(c/8)*80*640+c%8*80
            local x0,x1,y0,y1,solid,key=80,0,80,0,0,0
            for y=0,79 do for x=0,79 do
                local o=from+y*640+x
                if a[o]~=0 or b[o]~=0 then
                    solid=1
                    if x<x0 then x0=x end
                    if x>x1 then x1=x end
                    if y<y0 then y0=y end
                    if y>y1 then y1=y end
                end
                if a[o]==0 or b[o]==0 then key=1 end
            end end
            local r=rec+6*c
            r[0],r[1],r[2],r[3],r[4],r[5]=x0,x1,y0,y1,solid,key
        end
        q.rec=rec                                    -- the slot points at it
        mod.log('Louise cape cells',q.bank,cells,m.read_u32(one.slot+0x34),m.read_u32(one.slot+0x38),m.read_u32(two.slot+0x34),m.read_u32(two.slot+0x38))
        m.write_u32(one.slot+0x34,tonumber(ffi.cast('uint32_t',ffi.cast('uintptr_t',ffi.cast('void *',rec)))))
        m.write_u32(one.slot+0x38,cells)             -- how many a copy of the slot takes along
    end
    C.keep[#C.keep+1]=sheets
    local on=false
    function C.swap(want)                           -- costume.lua reloads the sheets right after this
        want=want and true or false
        if want==on then return end
        on=want
        for _,q in ipairs(sheets) do
            m.write_u16(q.slot+0x40,on and q.cape or q.plain)
            ffi.copy(q.image.px,q.px[on],q.size)      -- the outline that stones and glows are cut out along
        end
    end
    function C.cut(bank,want)                       -- the copy the bag and shop show
        local slot=s.bank(bank).slot
        local shows=m.read_u16(slot+0x40)
        for _,q in ipairs(sheets) do
            if shows==q.plain or shows==q.cape then m.write_u16(slot+0x40,want and q.cape or q.plain) return end
        end
    end
    mod.log('Louise cape ready',count,#bytes)
end
