-- Shapes on a picture of real window pixels: rounded boxes, line icons, item pictures.
-- Text comes from the back end (text.lua, or a stand-in when testing). Colours are 0xRRGGBB.
local back=...
local ffi=require('ffi')
local floor,ceil,min,max,sqrt=math.floor,math.ceil,math.min,math.max,math.sqrt
local D={}
local function mix(a,b,t)          -- a over b, t = 0..1
    if t>=1 then return a elseif t<=0 then return b end
    local ar,ag,ab=floor(a/65536)%256,floor(a/256)%256,a%256
    local br,bg,bb=floor(b/65536)%256,floor(b/256)%256,b%256
    return floor(br+(ar-br)*t+.5)*65536+floor(bg+(ag-bg)*t+.5)*256+floor(bb+(ab-bb)*t+.5)
end
D.mix=mix
function D.new(w,h) local s=back.surface(w,h) return {w=w,h=h,px=ffi.cast('uint32_t*',s.px),s=s,texts={}} end
local function plot(p,k,c,t) if t>0 then p[k]=0xff000000+mix(c,p[k]%0x1000000,t) end end
-- The loader runs Lua without its compiler, so one pixel at a time is dear: whole runs are copied, only soft edges are worked out.
local rows={}                                                       -- a long run of each colour in use
local function run(c,w)
    local o=rows[c]
    if not o or o.w<w then
        o={w=max(w,2048)} o.px=ffi.new('uint32_t[?]',o.w) local px,s=o.px,0xff000000+c
        local n=min(o.w,64) for k=0,n-1 do px[k]=s end
        while n<o.w do local m=min(n,o.w-n) ffi.copy(px+n,px,m*4) n=n+m end
        rows[c]=o
    end
    return o.px
end
-- For each row of a round corner: where the solid part starts, then the soft pixels before it {offset, cover, ...}.
local corners={}
local function corner(r)
    local m=corners[r] if m then return m end
    m={}
    for j=0,ceil(r)-1 do
        local dy=r-j-.5
        if dy>0 then
            local e={from=0}
            for k=0,ceil(r)-1 do
                local dx=r-k-.5
                local a=dx>0 and max(0,min(1,r-sqrt(dx*dx+dy*dy)+.5)) or 1
                if a<1 then e.from=k+1 if a>0 then e[#e+1]=k e[#e+1]=a end end
            end
            m[j]=e
        end
    end
    corners[r]=m return m
end
-- A filled box with round corners. It has to lie inside the picture; what sticks out is cut off square.
function D.box(v,x,y,w,h,r,c)
    x,y,w,h=floor(x+.5),floor(y+.5),floor(w+.5),floor(h+.5)
    if x<0 then w=w+x x=0 end if y<0 then h=h+y y=0 end
    w,h=min(w,v.w-x),min(h,v.h-y)
    if w<=0 or h<=0 then return end
    r=min(r or 0,w/2,h/2)
    local p,W,src=v.px,v.w,run(c,w)
    local m=r>0 and corner(r)
    for j=0,h-1 do
        local at=(y+j)*W+x
        local e=m and m[min(j,h-1-j)]
        if not e then ffi.copy(p+at,src,w*4)
        else
            local f=e.from
            if w>2*f then ffi.copy(p+at+f,src,(w-2*f)*4) end
            for i=1,#e,2 do local k,a=e[i],e[i+1] plot(p,at+k,c,a) if w-1-k~=k then plot(p,at+w-1-k,c,a) end end
        end
    end
end
-- Line icons on a 24 x 24 grid: strokes {x1,y1,x2,y2,...} and circles {c=true,x,y,r}.
D.icons={
    common={{12,3,14.6,8.9,21,9.6,16.2,13.9,17.6,20.2,12,17,6.4,20.2,7.8,13.9,3,9.6,9.4,8.9,12,3}},
    party={{c=true,9,8,3.6},{2.5,20,3.2,16.4,5.8,14.4,9,14,12.2,14.4,14.8,16.4,15.5,20},{16,4.8,18.2,6,18.8,8.4,17.8,10.6,16,11.4},{18,14.6,20.6,16.8,21.5,20}},
    foes={{c=true,12,13.5,6.5},{8.6,8,6.5,3.8},{15.4,8,17.5,3.8},{9.6,12.6,9.6,13.8},{14.4,12.6,14.4,13.8},{9.6,16.6,12,17.4,14.4,16.6}},
    map={{3,6,9,3.5,15,6,21,3.5,21,18,15,20.5,9,18,3,20.5,3,6},{9,3.5,9,18},{15,6,15,20.5}},
    items={{4,8,12,3.8,20,8,20,16.2,12,20.4,4,16.2,4,8},{4,8,12,12.2,20,8},{12,12.2,12,20.4}},
    story={{4,4.5,20,4.5,20,16,11,16,6.5,20,6.5,16,4,16,4,4.5},{8,8.8,16,8.8},{8,12,13,12}},
    view={{3,4.5,21,4.5,21,16.5,3,16.5,3,4.5},{8.5,20.5,15.5,20.5},{12,16.5,12,20.5}},
    saves={{4,4,16.5,4,20,7.5,20,20,4,20,4,4},{8,4,8,9,15,9,15,4},{7.5,20,7.5,14,16.5,14,16.5,20}},
    close={{6,6,18,18},{18,6,6,18}},
    left={{14.5,6,8.5,12,14.5,18}},right={{9.5,6,15.5,12,9.5,18}},
}
local masks={}
local function mask(name,size)
    local key=name..size
    local m=masks[key] if m then return m end
    m={} local k=24/size local half=.85
    for y=0,size-1 do for x=0,size-1 do
        local px,py,best=(x+.5)*k,(y+.5)*k,99
        for _,s in ipairs(D.icons[name]) do
            if s.c then best=min(best,math.abs(sqrt((px-s[1])^2+(py-s[2])^2)-s[3]))
            else for i=1,#s-3,2 do
                local ax,ay,bx,by=s[i],s[i+1],s[i+2],s[i+3]
                local dx,dy=bx-ax,by-ay
                local t=max(0,min(1,((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy)))
                best=min(best,sqrt((px-ax-dx*t)^2+(py-ay-dy*t)^2))
            end end
        end
        local a=max(0,min(1,(half-best)/k+.5))
        if a>0 then m[#m+1]=x m[#m+1]=y m[#m+1]=a end
    end end
    masks[key]=m return m
end
function D.icon(v,name,x,y,size,c)
    x,y,size=floor(x+.5),floor(y+.5),floor(size+.5)
    local m=mask(name,size)
    if x<0 or y<0 or x+size>v.w or y+size>v.h then return end
    for i=1,#m,3 do plot(v.px,(y+m[i+1])*v.w+x+m[i],c,m[i+2]) end
end
-- An RGBA picture, whole pixels only. The first time it is taken apart into solid runs and soft pixels, which is slow:
-- D.budget says how many may be done now. Returns false when this one has to wait.
D.budget=0
local function takeapart(im,zoom)
    local w=im.w*zoom
    local o={px=ffi.new('uint32_t[?]',w*im.h),runs={},soft={}}
    local px,runs,soft,q=o.px,o.runs,o.soft,im.px
    for r=0,im.h-1 do
        local from
        for k=0,im.w-1 do
            local i=(r*im.w+k)*4 local a=q[i+3]
            if a==255 then
                local c=0xff000000+q[i]*65536+q[i+1]*256+q[i+2]
                for z=k*zoom,k*zoom+zoom-1 do px[r*w+z]=c end
                from=from or k
            else
                if from then runs[#runs+1]=r runs[#runs+1]=from*zoom runs[#runs+1]=(k-from)*zoom from=nil end
                if a>0 then soft[#soft+1]=r soft[#soft+1]=k*zoom soft[#soft+1]=q[i]*65536+q[i+1]*256+q[i+2] soft[#soft+1]=a/255 end
            end
        end
        if from then runs[#runs+1]=r runs[#runs+1]=from*zoom runs[#runs+1]=(im.w-from)*zoom end
    end
    return o
end
function D.image(v,im,x,y,zoom)
    x,y=floor(x+.5),floor(y+.5) zoom=zoom or 1
    if x<0 or y<0 or x+im.w*zoom>v.w or y+im.h*zoom>v.h then return true end
    local o=im.parts
    if not o or im.zoom~=zoom then
        if D.budget<=0 then return false end
        D.budget=D.budget-1
        o=takeapart(im,zoom) im.parts,im.zoom=o,zoom
    end
    local p,W,w=v.px,v.w,im.w*zoom
    local runs,soft=o.runs,o.soft
    for i=1,#runs,3 do local r,k,n=runs[i],runs[i+1],runs[i+2]
        for z=r*zoom,r*zoom+zoom-1 do ffi.copy(p+(y+z)*W+x+k,o.px+r*w+k,n*4) end
    end
    for i=1,#soft,4 do local r,k,c,a=soft[i],soft[i+1],soft[i+2],soft[i+3]
        for z=r*zoom,r*zoom+zoom-1 do for u=0,zoom-1 do plot(p,(y+z)*W+x+k+u,c,a) end end
    end
    return true
end
-- Text is kept back and written last, in one go. align: nil left, 1 centre, 2 right.
function D.text(v,x,y,w,h,s,size,c,align,bold) v.texts[#v.texts+1]={floor(x+.5),floor(y+.5),floor(w+.5),floor(h+.5),s,floor(size+.5),c,align or 0,bold} end
function D.face(s) if back.face then back.face(s) end end
function D.width(s,size,bold) return back.width(s,floor(size+.5),bold) end
-- Letters, then the outer corners: everything inside is solid.
function D.finish(v,r)
    back.write(v,v.texts)
    local p,W,H=v.px,v.w,v.h
    -- Windows leaves the letters see-through: make them solid again.
    if back.solid then back.solid(v) else for _,b in ipairs(v.texts) do
        for y=max(0,b[2]),min(H,b[2]+b[4])-1 do for k=y*W+max(0,b[1]),y*W+min(W,b[1]+b[3])-1 do p[k]=0xff000000+p[k]%0x1000000 end end
    end end
    v.texts={}
    local function fade(x0,x1,y0,y1) for y=max(0,y0),min(H,y1)-1 do for x=max(0,x0),min(W,x1)-1 do
        local dx,dy=max(0,r-x-.5,x+.5-(W-r)),max(0,r-y-.5,y+.5-(H-r))
        local a=dx>0 and dy>0 and max(0,min(1,r-sqrt(dx*dx+dy*dy)+.5)) or 1
        if a<1 then p[y*W+x]=floor(a*255+.5)*0x1000000+mix(p[y*W+x]%0x1000000,0,a) end      -- Windows wants the colour already multiplied
    end end end
    local n=ceil(r)
    fade(0,n,0,n) fade(W-n,W,0,n) fade(0,n,H-n,H) fade(W-n,W,H-n,H)
end
return D
