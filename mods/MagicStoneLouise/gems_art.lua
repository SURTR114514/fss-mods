-- The seven stones of 五光十色. gems.bin holds every stone in 16 lights, bright and
-- in shade, painted pixel by pixel (src/export_art.py). All of it goes on one canvas
-- that follows Louise; stones that break stay where they broke, on their own canvas.
return function(mod)
    local ffi=require('ffi')
    local floor,min,max=math.floor,math.min,math.max
    local sin,cos,pi=math.sin,math.cos,math.pi
    local function round(v) return floor(v+.5) end
    local file=assert(io.open(mod.dir..'gems.bin','rb'))
    local data=file:read('*a')
    file:close()
    assert(data:sub(1,4)=='GEM1','Louise: mismatched gems.bin')
    local px=ffi.cast('const uint8_t*',data)
    local at=4
    local function n8() at=at+1 return px[at-1] end
    local function rgb() local r,g,b=n8(),n8(),n8() return r+256*g+65536*b end
    local pal=ffi.new('uint32_t[256]')
    for k=1,n8() do pal[k]=rgb()+0xff000000 end
    local gems={}
    for k=1,7 do
        local g={w=n8(),h=n8(),ramp={}}
        for j=0,8 do g.ramp[j]=rgb() end
        g.at=at
        at=at+32*g.w*g.h
        gems[k]=g
    end
    assert(at==#data,'Louise: truncated gems.bin')

    -- Canvas: Louise's foot centre is at (CX,CY).
    local W,H,CX,CY=272,208,136,184
    -- px points into this string: keep it for as long as the art lives.
    local A={data=data,W=W,H=H,CX=CX,CY=CY}
    local function canvas()
        local im=mod.image.new(W,H)
        return {im=im,px=ffi.cast('uint32_t*',im.px)}
    end
    local main,pool=canvas(),{}
    local dst,floorY=main.px,H
    local function blend(a,b,f) -- two packed colours, f = share of b
        local r=a%256 local g=floor(a/256)%256 local u=floor(a/65536)%256
        local R=b%256 local G=floor(b/256)%256 local U=floor(b/65536)%256
        return round(r+(R-r)*f)+256*round(g+(G-g)*f)+65536*round(u+(U-u)*f)
    end
    -- x,y are measured from the foot centre.
    local function dot(x,y,c,alpha)
        x,y=round(x)+CX,round(y)+CY
        if x<0 or x>=W or y<0 or y>=min(H,floorY) then return end
        local k=y*W+x
        local old=dst[k]
        alpha=alpha or 1
        if alpha<=0 then return end
        if old==0 then dst[k]=c+16777216*round(255*min(1,alpha))
        else
            local top=floor(old/16777216)
            dst[k]=blend(old%16777216,c,alpha)+16777216*max(top,round(255*min(1,alpha)))
        end
    end
    A.dot=dot
    local WHITE=0xffffff
    local function star(x,y,n,c,c2)
        for k=-n,n do
            local ink=math.abs(k)<=n*.55 and (c2 or WHITE) or c
            dot(x+k,y,ink) dot(x,y+k,ink)
        end
    end
    A.star=star
    function A.stone(k,x,y,light,shade,flash)
        local g=gems[k]
        local src=px+g.at+((light%16)*2+(shade and 1 or 0))*g.w*g.h
        x,y=round(x)-floor(g.w/2)+CX,round(y)-floor(g.h/2)+CY
        for r=0,g.h-1 do
            local Y=y+r
            if Y>=0 and Y<H then
                local s,t=src+r*g.w,dst+Y*W+x
                for j=max(0,-x),min(g.w,W-x)-1 do
                    local v=s[j]
                    if v~=0 then
                        local c=pal[v]
                        if flash and flash>0 then c=blend(c%16777216,WHITE,min(1,flash))+0xff000000 end
                        t[j]=c
                    end
                end
            end
        end
    end
    function A.ink(k,tone) return gems[k].ramp[tone] end
    -- Cut out the figure Louise shows right now: 80x80, feet on the last row but one.
    function A.behind(mask,frame)
        if not mask then return end
        local src=mask.px+floor(frame/8)*80*640+frame%8*80
        for y=0,79 do
            local s,t=src+y*640,dst+(CY-79+y)*W+CX-40
            for x=0,79 do if s[x]~=0 then t[x]=0 end end
        end
    end
    function A.open()
        dst,floorY=main.px,H
        ffi.fill(dst,W*H*4)
    end
    function A.show(x,y) mod.gfx.image(main.im,x-CX,y-CY) end

    -- One seed for each splinter: the same burst at every redraw.
    local function chance(seed) local v=sin(seed*12.9898+4.137)*43758.5453 return v-floor(v) end
    local TONES={4,5,6,8,5}
    local function shards(k,x,y,e,seed,push)
        if e<0 or e>=44 then return end
        for j=0,17 do
            local s=seed*97+j*7
            if e<=26+16*chance(s+5) then
                local a,v=2*pi*chance(s),(.5+1.4*chance(s+1))*push
                local X=x+cos(a)*v*e*(1-e/120)+8*chance(s+2)-4
                local Y=min(-1,y+sin(a)*v*e*.7-.5*e+.045*e*e+8*chance(s+3)-4)
                local n=(e<30 and 2 or 1)+(j%3>0 and 1 or 0)+(j%4==0 and e<20 and 1 or 0)
                local tone=(j+floor(e/5))%5+1
                for q=0,n-1 do for z=0,n-q-1 do
                    dot(X+z,Y+q,gems[k].ramp[TONES[min(5,tone+((q==0 and z==0) and 1 or 0))]])
                end end
            end
        end
    end
    local SIZE={[0]=7,12,16,14,10,6,3}
    -- A stone darts to the blow and bursts: from (x0,y0) to (x,y), e = ticks since.
    local function burst(q,e)
        local k,x,y=q.k,q.x,q.y
        local ramp=gems[k].ramp
        if e<3 then
            for j=0,5 do
                local f=max(0,min(1,(e+1)/3-j*.07))
                local X,Y=q.x0+(x-q.x0)*f,q.y0+(y-q.y0)*f
                dot(X,Y,ramp[j<2 and 6 or 5],.8-.1*j)
                dot(X,Y+1,ramp[4],.5)
            end
            local f=(e+1)/3
            A.stone(k,q.x0+(x-q.x0)*f,q.y0+(y-q.y0)*f,0,false,e*.35)
            return
        end
        e=e-3
        local n=SIZE[e]
        if n then
            star(x,y,n,ramp[5])
            star(x+1,y+1,n-3,ramp[4],ramp[8])
            for j=-floor(n/2),floor(n/2) do dot(x+j,y+j,ramp[8]) dot(x+j,y-j,ramp[8]) end
        end
        if e>=2 and e<14 then -- a broken ring of facet edges, pushed outwards
            local r=6+e*1.7
            for a=0,floor(r) do if (a+e)%4<(e<8 and 3 or 1) then
                for sx=-1,1,2 do for sy=-1,1,2 do for z=0,1 do
                    dot(x+sx*a+z,y+sy*(r-a),ramp[(e<6 and 8 or e<10 and 6 or 5)-z])
                end end end
            end end
        end
        shards(k,x,y,e-2,q.seed,1)
    end
    -- An event keeps its own canvas: it stays on the ground it happened on.
    A.LAST=50
    function A.event(slot,q,e,x,y)
        local c=pool[slot]
        if not c then c=canvas() pool[slot]=c end
        if c.q~=q or c.e~=e then
            c.q,c.e=q,e
            dst,floorY=c.px,H
            ffi.fill(dst,W*H*4)
            if q.hit then burst(q,e)
            else
                for _,g in ipairs(q.stones) do
                    if e<5 then A.stone(g.k,g.x,g.y,0,false,e<3 and .8 or .3)
                    else shards(g.k,g.x,g.y,e-5,g.k+q.seed,.55) end
                end
            end
        end
        mod.gfx.image(c.im,x-CX,y-CY)
    end
    pool[1],pool[2]=canvas(),canvas()
    mod.log('Gems art ready',#gems,#data)
    return A
end
