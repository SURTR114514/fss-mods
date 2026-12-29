-- Draft 2: overlaid above terrain and below/above Ward55. Native RGBA.
return function(mod)
    local ffi=require("ffi")
    local f=assert(io.open(mod.dir.."dust.bin","rb"))
    local data=f:read("*a")
    f:close()
    assert(data:sub(1,4)=="WD64","unexpected dust file")
    local offset=4
    local function clean(im,dst,soil,start)
        local w,h=im.w,im.h
        local p=ffi.cast('uint32_t*',im.px)
        local q=ffi.cast('uint32_t*',dst.px)
        local function visible(x,y)
            return y>=0 and y<h and p[y*w+x]>=0x01000000
        end
        for x=0,w-1 do
            local i=soil and (start+x) or x
            local level,lo,hi=0,0,0
            if soil then level,lo,hi=soil[i],soil[i-1],soil[i+1] end
            for y=0,h-1 do
                local k=y*w+x
                if level and p[k]>=0x01000000 and
                    (visible(x,y-1) or visible(x,y+1)
                    or (x>0 and lo and visible(x-1,y+level-lo))
                    or (x+1<w and hi and visible(x+1,y+level-hi))) then
                    q[k]=p[k]
                else q[k]=0 end
            end
        end
        return dst
    end
    local function layer()
        assert(offset+8<=#data)
        local p=ffi.cast("const uint8_t*",data)
        local head=ffi.cast("const int16_t*",p+offset)
        local x,y,w,h=head[0],head[1],head[2],head[3]
        offset=offset+8
        if w==0 and h==0 then return end
        assert(w>0 and h>0 and x>=-94 and y>=-150 and x+w<=162 and y+h<=26)
        local size=w*h*4
        assert(offset+2*size<=#data)
        local right,left=mod.image.new(w,h),mod.image.new(w,h)
        ffi.copy(right.px,p+offset,size)
        ffi.copy(left.px,p+offset+size,size)
        offset=offset+2*size
        clean(right,right)
        clean(left,left)
        return {right=right,left=left,x=x,lx=-x-w,y=y}
    end
    local tracks={slam={},sweep={},lift={}}
    for _,kind in ipairs({"slam","sweep","lift"}) do
        for n=31,87 do
            local back=layer()
            local front=layer()
            if back or front then tracks[kind][n]={back=back,front=front} end
        end
    end
    -- Original GroundHit was also baked into the rock layer of the slam.
    for n=40,62 do tracks.slam[n].clods=layer() end
    assert(offset==#data,"unexpected trailing dust data")
    -- WD56 uses a ground-relative baseline. Resolve exposed cell tops at
    -- world-pixel precision, including one-way platforms and slope samples.
    local m=mod.mem
    local floor,min,max,abs=math.floor,math.min,math.max,math.abs
    local function surface(grid,width,height,x,y)
        if x<0 or x>=width then return end
        local column=grid+0x140030+floor(x/32)*128*16
        for row=max(0,floor((y-1)/32)),min(height-1,floor((y+1)/32)) do
            local cell=column+row*16
            local kind=m.read_u16(cell)
            if kind==10 or kind==1 then
                local slope=m.read_u32(cell+8)
                local h=slope==0 and 0 or 33-m.read_u8(slope+x%32)
                if h>=0 and h<32 and abs(row*32+h-y)<=1 then
                    -- Do not count a buried tile boundary inside a wall.
                    if h==0 and row>0 and m.read_u16(cell-16)==10 then
                        local above=m.read_u32(cell-8)
                        if above==0 or m.read_u8(above+x%32)>1 then return end
                    end
                    return row*32+h
                end
            end
        end
    end
    local function ground(grid,x,y,left,half,old)
        if grid==0 then return end
        if old and old.x==x and old.y==y and old.left==left then return old end
        local width=min(512,m.read_u32(grid+0x2c1030))*32
        local height=min(128,m.read_u32(grid+0x2c1034))
        -- Either edge of the body may be supporting Louise on a ramp or ledge.
        local seed,top
        for offset=0,half do
            top=surface(grid,width,height,x-offset,y)
            if top then seed=-offset break end
            top=surface(grid,width,height,x+offset,y)
            if top then seed=offset break end
        end
        if not top then return end
        local soil={x=x,y=y,left=left,[seed]=top-y}
        -- Follow the connected floor in both directions. Stop at the first
        -- gap, wall or cliff instead of projecting to a different storey.
        for step=-1,1,2 do
            local last=top
            local limit=step<0 and (left and -162 or -110) or (left and 109 or 161)
            for k=seed+step,limit,step do
                last=surface(grid,width,height,x+k,last)
                if not last then break end
                soil[k]=last-y
            end
        end
        return soil
    end
    -- Use one source rectangle per level span. Flat ground stays one blit.
    local crop={}
    local function draw(part,soil,x,y)
        if not part then return end
        local img=soil.left and part.left or part.right
        local start=soil.left and part.lx+16 or part.x-16
        local finish=start+img.w
        -- On a slope or cliff, recheck only the visible part; never reconnect over a gap.
        if part.lastSoil~=soil then
            part.lastSoil=soil
            part.frame=img
            local ref=soil[start]
            for i=start+1,finish-1 do
                if soil[i]~=ref then
                    part.scratch=part.scratch or mod.image.new(img.w,img.h)
                    part.frame=clean(img,part.scratch,soil,start)
                    break
                end
            end
        end
        img=part.frame
        local k=start
        while k<finish do
            local h,first=soil[k],k
            repeat k=k+1 until k==finish or soil[k]~=h
            if h then
                crop.sx,crop.w=first-start,k-first
                mod.gfx.image(img,x+first,y+part.y+h,crop)
            end
        end
    end
    mod.log("Ward64 terrain dust ready",#data)
    return tracks,draw,ground,clean
end
