-- The two slabs as native sprite sheets, plus the grit thrown off by a blow.
-- Every frame was painted pixel by pixel; barrier.bin only stores them.
return function(mod)
    local ffi=require('ffi')
    local m,S=mod.mem,mod.game.sprites
    local floor,min,max,sin=math.floor,math.min,math.max,math.sin
    local file=assert(io.open(mod.dir..'barrier.bin','rb'))
    local data=file:read('*a')
    file:close()
    assert(data:sub(1,4)=='BAR1','Louise: mismatched barrier.bin')
    local px=ffi.cast('const uint8_t*',data)
    local at=4
    local function n8() at=at+1 return px[at-1] end
    local function n16() at=at+2 return px[at-2]+256*px[at-1] end
    local pal={[0]={0,0,0}}
    for k=1,n8() do pal[k]={n8(),n8(),n8()} end
    for k=0,255 do pal[k]=pal[k] or {0,0,0} end
    local levels={}
    for level=1,2 do
        local v={w=n16(),h=n16(),ax=n16(),ay=n16(),n=n16(),banks={},trims={},cut=0}
        local across=floor(640/v.w)
        v.per=across*floor(4800/v.h)
        local left=v.n
        while left>0 do
            local cells=min(left,v.per)
            local sheet=S.image(across*v.w,math.ceil(cells/across)*v.h,pal)
            local boxes={n=math.ceil(cells/across)*across}
            for c=0,cells-1 do
                local x0,y0,w,h=n16(),n16(),n16(),n16()
                local ox,oy=c%across*v.w+x0,floor(c/across)*v.h+y0
                for y=0,h-1 do ffi.copy(sheet.px+(oy+y)*sheet.w+ox,px+at+y*w,w) end
                at=at+w*h
                boxes[c]={x0,x0+w-1,y0,y0+h-1,w>0}
            end
            local bank=assert(S.new_bank{like=mod.va.bank.hero,image=sheet,cell_w=v.w,cell_h=v.h,mirror=0})
            v.banks[#v.banks+1]=bank
            v.trims[#v.trims+1]=boxes
            left=left-cells
        end
        levels[level]=v
    end
    assert(at==#data,'Louise: truncated barrier.bin')
    local A={}
    function A.ax(l) return levels[l].ax end
    function A.ay(l) return levels[l].ay end
    function A.locate(l,f)
        local v=levels[l]
        return v.banks[floor(f/v.per)+1],f%v.per
    end
    function A.clip() return S.clip{frames={0},loop=true} end
    -- space = pixels between floor and ceiling. Nothing is drawn above it.
    function A.crop(l,space)
        local v=levels[l]
        local full=l==1 and 128 or 176
        local cut=space<full and v.ay-space or 0
        if cut==v.cut then return end
        v.cut=cut
        for k,t in ipairs(v.trims) do
            -- These sheets have no trim table: the engine scans each cell. Give
            -- it one (x0,x1,y0,y1, has pixels, has key) only while cropped.
            local at=0
            if cut>0 then
                t.own=ffi.new('int32_t[?]',6*t.n)
                for c=0,t.n-1 do
                    local q,r=t[c],t.own+6*c
                    if q and q[5] and q[4]>=cut then
                        r[0],r[1],r[2],r[3],r[4],r[5]=q[1],q[2],max(cut,q[3]),q[4],1,1
                    else r[0],r[2],r[5]=v.w,v.h,1 end
                end
                at=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',t.own)))
            end
            m.write_u32(S.bank(v.banks[k]).slot+0x34,at)
            S.reload(v.banks[k])
        end
    end

    ------------------------------------------------------------------ grit
    local function image(rows,ink)
        local im=mod.image.new(#rows[1],#rows)
        for y,row in ipairs(rows) do for x=1,#row do
            local c=ink[row:sub(x,x)]
            if c then im:set(x-1,y-1,c[1],c[2],c[3],255) end
        end end
        return im
    end
    local ink={}
    for k,h in ipairs({'201927','332336','503344','71505a','93655d','b78161','d8a16f','ffdb99'}) do
        ink[tostring(k-1)]={tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5,6),16)}
    end
    local stone={image({'.65','.41'},ink),image({'..51','.642','.21.'},ink),image({'.176.','16431','.321.'},ink),image({'64','21'},ink)}
    local cold,warm={},{}
    for k,c in ipairs({{47,111,192},{95,176,238},{169,224,255},{242,252,255}}) do cold[k]=image({'ab','.a'},{a=c,b=c}) end
    for k,c in ipairs({{200,96,28},{240,147,42},{255,195,83},{255,236,159}}) do warm[k]=image({'ab','.a'},{a=c,b=c}) end
    local bits={}
    -- Private noise, so that the game's own dice never notice.
    local seed=11
    local function rnd() seed=(seed*16807)%2147483647 return seed/2147483647 end
    function A.clear() bits={} end
    function A.busy() return #bits>0 end
    function A.chips(q,x,y)
        local s=x<q.cx and -1 or 1
        for k=1,9 do
            bits[#bits+1]={im=stone[k%4+1],x=x+s*4*rnd(),y=y+(rnd()-.5)*18,vx=s*(.3+1.5*rnd()),vy=-.4-1.7*rnd(),t=0,life=34+floor(22*rnd()),floor=q.base}
        end
    end
    function A.absorb(q,x,y)
        local s=x<q.cx and -1 or 1
        for k=1,40 do
            bits[#bits+1]={hx=x+s*4,hy=y,sx=x+s*(6+17*rnd()),sy=y+(rnd()-.5)*48,ex=q.cx,ey=max(q.base-92,q.base-q.h+20),t=-floor(7*rnd()),life=16+floor(10*rnd()),
                c=1+floor(rnd()*3.99),k=k}
        end
    end
    function A.step()
        local keep={}
        for _,b in ipairs(bits) do
            b.t=b.t+1
            if b.vx then
                b.x,b.y,b.vy=b.x+b.vx,b.y+b.vy,b.vy+.13
                if b.y>b.floor-2 then b.y,b.vy,b.vx=b.floor-2,-b.vy*.35,b.vx*.6 end
            end
            if b.t<b.life then keep[#keep+1]=b end
        end
        while #keep>160 do table.remove(keep,1) end
        bits=keep
    end
    function A.draw(left,top)
        for _,b in ipairs(bits) do
            local im,x,y=b.im,b.x,b.y
            if not b.vx then
                if b.t>=0 then
                    -- Thrown back first, then drawn into the crystals.
                    local f=b.t/b.life
                    local o=min(1,f*4)
                    local e=max(0,f-.25)/.75
                    e=e*e
                    local px,py=b.hx+(b.sx-b.hx)*o,b.hy+(b.sy-b.hy)*o
                    x,y=px+(b.ex-px)*e,py+(b.ey-py)*e+sin(f*5+b.k)*3*(1-e)
                    im=(f<.55 and cold or warm)[b.c]
                end
            end
            if im then mod.gfx.image(im,floor(x+.5)-left,floor(y+.5)-top) end
        end
    end
    mod.log('Barrier art ready',#levels[1].banks,#levels[2].banks)
    return A
end
