-- Outlines on the picture: every body, and every blow for a few frames after it is dealt.
return function(mod,S,va)
local mem,game,gfx=mod.mem,mod.game,mod.gfx
local d,i=mem.read_u32,mem.read_i32
local floor,max,min=math.floor,math.max,math.min
local B={blows={}}
local hooked
-- body_hit_spawn lays one blow on the attacker's body: dx, dy, width, height, seen from the way it faces.
function B.on()
    if hooked then return end
    -- Only watched, never changed. It takes 24 words, more than a typed hook can pass on.
    assert(mod.hook.entry(va.body_hit_spawn,function(ctx)
        if not S.box then return end
        local sp=ctx.esp                       -- the way back, then what it was called with
        local b=d(sp+8)
        if b==0 then return end
        local dx,dy,w,h=i(sp+12),i(sp+16),i(sp+20),i(sp+24)
        local x=i(b+0x2c)==3 and i(b+4)-dx or i(b+4)+i(b+0xc)-w+dx
        local y,at=i(b+8)+dy,S.drawn or 0
        -- The game asks once for every possible target, some fifty times a tick: keep one of each.
        for k=#B.blows,1,-1 do
            local q=B.blows[k]
            if q.at~=at then break end
            if q.body==b and q[1]==x and q[2]==y and q[3]==w and q[4]==h then return end
        end
        if #B.blows<64 then B.blows[#B.blows+1]={x,y,w,h,left=8,body=b,at=at} end
    end))
    hooked=true
end
local function outline(x,y,w,h,r,g,b,fill)
    if w<1 or h<1 then return end
    if fill then gfx.fill(x,y,w,h,r,g,b,fill) end
    gfx.fill(x,y,w,1,r,g,b,230) gfx.fill(x,y+h-1,w,1,r,g,b,230)
    gfx.fill(x,y,1,h,r,g,b,230) gfx.fill(x+w-1,y,1,h,r,g,b,230)
end
function B.draw(hostile)
    local cam,view=game.camera.get(),gfx.info().view_w or 640
    if not cam or (cam.width or 0)<=0 or (cam.height or 0)<=0 then return end
    local kx,ky=view/cam.width,480/cam.height
    local function box(x,y,w,h,...)
        local l,t=floor((x-cam.left)*kx+.5),floor((y-cam.top)*ky+.5)
        local r,b=floor((x+w-cam.left)*kx+.5),floor((y+h-cam.top)*ky+.5)
        l,t,r,b=max(0,l),max(0,t),min(view,r),min(480,b)
        outline(l,t,r-l,b-t,...)
    end
    for _,v in ipairs(game.actors.list() or {}) do
        local b=d(v.ptr+0x40)
        if b~=0 then
            local r,g,l=120,170,255
            if v.party then r,g,l=90,230,130 elseif hostile(v.ptr) then r,g,l=255,90,80 end
            box(i(b+4),i(b+8),i(b+0xc),i(b+0x10),r,g,l)
        end
    end
    -- A swing is dealt again on every tick: only the latest of each body, or they pile up into a solid block.
    local newest={}
    for _,q in ipairs(B.blows) do newest[q.body]=max(newest[q.body] or 0,q.at) end
    S.drawn=(S.drawn or 0)+1
    local filled={}             -- a spell can be a dozen shots in a row: tint the first, outline the ones over it
    for k=#B.blows,1,-1 do
        local q=B.blows[k]
        if q.at==newest[q.body] then
            local tint=70
            for _,o in ipairs(filled) do
                if q[1]<o[1]+o[3] and o[1]<q[1]+q[3] and q[2]<o[2]+o[4] and o[2]<q[2]+q[4] then tint=nil break end
            end
            if tint then filled[#filled+1]=q end
            box(q[1],q[2],q[3],q[4],255,215,60,tint)
        end
        if not S.paused or S.stepped then q.left=q.left-1 end
        if q.left<=0 then table.remove(B.blows,k) end
    end
end
return B
end
