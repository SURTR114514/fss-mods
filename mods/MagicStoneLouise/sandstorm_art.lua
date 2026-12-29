-- The tornado of 沙暴. sandstorm.bin holds 59 frames painted pixel by pixel
-- (src/storm.py); only the lean towards its own path is added here, by rows.
-- 沙暴Ⅱ has frames of its own in sandstorm2.bin, in the same order.
return function(mod,level)
    local bin=level==2 and 'sandstorm2.bin' or 'sandstorm.bin'
    local ffi=require('ffi')
    local floor,min,max=math.floor,math.min,math.max
    local file=assert(io.open(mod.dir..bin,'rb'))
    local data=file:read('*a')
    file:close()
    assert(data:sub(1,4)=='SND1','Louise: mismatched '..bin)
    local px=ffi.cast('const uint8_t*',data)
    local at=4
    local function n8() at=at+1 return px[at-1] end
    local function n16() at=at+2 return px[at-2]+256*px[at-1] end
    local function s16() local v=n16() return v>32767 and v-65536 or v end
    local pal=ffi.new('uint32_t[256]')
    for k=1,n8() do local r,g,b=n8(),n8(),n8() pal[k]=r+256*g+65536*b+0xff000000 end
    local frames={}
    for k=0,n8()-1 do
        local f={x=s16(),y=s16(),w=n16(),h=n16()}
        f.at=at
        at=at+f.w*f.h
        frames[k]=f
    end
    assert(at==#data and #frames==58,'Louise: truncated '..bin)
    local W,H,CX,CY=256,176,128,172
    if level==2 then W,H,CX,CY=336,228,168,224 end
    local LOOP,RISE,GONE=24,24,37
    -- One canvas for each storm on the field, repainted only when its frame changes.
    local canvases={}
    local function canvas(n)
        local c=canvases[n]
        if not c then
            c={im=mod.image.new(W,H)}
            c.out=ffi.cast('uint32_t*',c.im.px)
            canvases[n]=c
        end
        return c
    end
    canvas(1)
    local shift={}
    for r=0,H do shift[r]=(min(r,CY-22)/(CY-22))^1.3 end
    -- px points into this string: keep it for as long as the art lives.
    local A={rise=26,fade=44,data=data}
    -- t = ticks since the cast, e = ticks since it began to fall apart
    function A.frame(t,e)
        if e then return GONE+min(21,floor(e/2)) end
        if t<A.rise then return RISE+floor(t/2) end
        return floor(t/2)%LOOP
    end
    function A.paint(n,k,lean)
        local c=canvas(n)
        local im,out=c.im,c.out
        lean=floor(max(-28,min(28,lean))+.5)
        if k==c.shown and lean==c.leaned then return im end
        c.shown,c.leaned=k,lean
        ffi.fill(im.px,W*H*4)
        local f=frames[k]
        for r=0,f.h-1 do
            local y=f.y+r
            local row=y+CY
            if row>=0 and row<H then
                local x=f.x+CX+floor(lean*shift[max(0,-y)]+.5)
                local src=px+f.at+r*f.w
                local dst=out+row*W
                for j=max(0,-x),min(f.w,W-x)-1 do
                    local v=src[j]
                    if v~=0 then dst[x+j]=pal[v] end
                end
            end
        end
        return im
    end
    function A.draw(n,k,lean,x,y) mod.gfx.image(A.paint(n,k,lean),x-CX,y-CY) end
    mod.log('Sandstorm art ready',#frames+1,#data)
    return A
end
