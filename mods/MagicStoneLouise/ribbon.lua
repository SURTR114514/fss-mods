-- The skill ribbon for a book of more than ten. The native one stops at ten
-- cells, though its lists hold 64. Its code is lent the real numbers for the length of
-- one draw, together with the catalog rows.
-- A wide view moves every cell that starts at 310 or beyond to the right edge of the
-- screen and leaves the rest at the left edge, so the native ribbon only ever has room
-- for ten there: it keeps the last ten, and the cells before them are painted here, at
-- the same size, right next to them. A 4:3 view has them all closer together instead.
return function(mod,rows)
    local m,game=mod.mem,mod.game
    local floor=math.floor
    local char=string.char
    local function own(offset,want)
        local at=mod.va.draw_ribbon+offset
        assert(m.read_bytes(at,#want)==want,('unexpected HUD ribbon +%x'):format(offset))
        return {at=at,original=want}
    end
    local count=own(0x262,char(0x66,0x3d,10,0))
    local from=own(0x315,char(0xb8,0x78,2,0,0))
    local loop=own(0x34e,char(0x8b,0x44,0x24,0x18,0x8b,0x6c,0x24,0x14,0x33,0xf6,0x25,255,255,0,0,0x89,0x74,0x24,0x10,0x89,0x44,0x24,0x20))
    local label=own(0x41e,char(0x66,0x3d,255,0,0x74,0x36))
    local pace=own(0x447,char(0x81,0xe6,255,255,0,0,0x51,0x8b,0x08,0x55,0x52,0x8b,0x0c,0xb1))
    local onward=own(0x463,char(0x83,0xc5,0x20))
    local width=own(0x49a,char(0x25,255,255,0,0,0xc1,0xe0,5))
    local function low(n) return char(n%256,floor(n/256)%256,0,0) end
    local lists={}
    local function build(n,wide)
        local list={}
        for j,r in ipairs(rows) do list[j]=r end
        local function code(site,want)
            assert(#site.original==#want)
            list[#list+1]={at=site.at,original=site.original,label=want}
        end
        code(count,char(0x66,0x3d,n,0))
        -- cmp ax,9 / ja: only ten number keys, only ten labels
        code(label,char(0x66,0x3d,9,0,0x77,0x36))
        if wide then
            local skip=n-10
            code(from,char(0xb8)..low(312+32*n)) -- the first native cell stands at 312
            -- movzx eax,word [esp+18] / sub eax,skip / push skip / pop esi / mov ebp,[esp+14] / as before
            code(loop,char(0x0f,0xb7,0x44,0x24,0x18, 0x83,0xe8,skip, 0x6a,skip, 0x5e, 0x8b,0x6c,0x24,0x14, 0x89,0x74,0x24,0x10, 0x89,0x44,0x24,0x20))
            code(width,char(0xb8)..low(320)..char(0x0f,0x1f,0)) -- mov eax,320 / nop: the name ends where it did
        else
            local step=floor(290/(n-1))
            code(from,char(0xb8)..low(600-step*(n-1)+32*n))
            -- movzx esi,si / push ecx / lea ecx,[ebp-n] / push ecx / mov ecx,[eax] / push edx /
            -- mov ecx,[ecx+esi*4]: only the key number moves left, clear of the next cell.
            code(pace,char(0x0f,0xb7,0xf6, 0x51, 0x8d,0x4d,256-(32-step), 0x51, 0x8b,0x08, 0x52, 0x8b,0x0c,0xb1))
            -- add ebp,step: every cell comes past here, also those without a number.
            code(onward,char(0x83,0xc5,step))
            code(width,char(0xb8)..low(32+step*(n-1))..char(0x0f,0x1f,0))
        end
        return list
    end

    -- The cells before the native ones: frame, icon and key number, from the game's
    -- own sheets, drawn where the native code would have put them.
    local cut={}
    local function cell(n,sheet,bank,at)
        local key=n..':'..at
        if not cut[key] then
            local w,h=bank.cell_w,bank.cell_h
            local im=mod.image.new(w,h)
            local per=floor(sheet.w/w)
            local x0,y0=at%per*w,floor(at/per)*h
            for y=0,h-1 do for x=0,w-1 do
                local v=sheet.px[(y0+y)*sheet.w+x0+x]
                local c=v~=0 and sheet.pal[v]
                if c then im:set(x,y,c[1],c[2],c[3],255) end
            end end
            cut[key]=im
        end
        return cut[key]
    end
    local sprites=game.sprites
    local frames,numbers,icons=sprites.bank(mod.va.bank.frame),sprites.bank(mod.va.bank.numbers),sprites.bank(mod.va.bank.icons)
    local frameSheet,numberSheet=assert(sprites.sheet(mod.va.bank.frame)),assert(sprites.sheet(mod.va.bank.numbers))
    mod.log('Ribbon frame',frames.cell_w,frames.cell_h,'numbers',numbers.cell_w,numbers.cell_h)
    local function paint(n,view)
        return function(open,selected,book,sheets)
            local y=(open-1000)*64/1000
            y=y<0 and -floor(-y) or floor(y)
            local x=view-8-32*n
            for j=1,n-10 do
                local on=j==selected
                mod.gfx.image(cell('f',frameSheet,frames,on and 11 or 10),x,on and y-4 or y-8)
                mod.gfx.image(cell('i',sheets.icons,icons,book[j].record[0xac/4]%65536),x,on and y+4 or y)
                mod.gfx.image(cell('n',numberSheet,numbers,21+j),x,y+1)
                x=x+32
            end
        end
    end
    local R={}
    function R.plan(known,mode)
        if known<=10 or mode~=1 then return rows end
        local cam=game.camera.get()
        local view=cam and floor(cam.width/100) or 640
        local wide=view>=800
        local key=known*2+(wide and 1 or 0)
        if not lists[key] then lists[key]=build(known,wide) end
        return lists[key],wide and paint(known,view) or nil
    end
    return R
end
