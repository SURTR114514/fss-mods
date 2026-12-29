-- LUO_Smartpet 1.1.1 | Fortune Summoners SE JP and EN, Steam 27429345
-- One unit of screen distance is 100 world units. Time advances on room pickup passes.
local RANGE, SPEED, RETRY = 320, 6, 120
local m = mod.mem
local d, i, u, put = m.read_u32, m.read_i32, m.read_u16, m.write_u32
local scan, touch = mod.sym.va('room_pickups'), mod.sym.va('pickup_touch')
local build=d(m.base()+d(m.base()+0x3c)+8)
if (build~=0x6b21e77b and build~=0x6b21e796) or not scan or scan == 0
    or not touch or touch == 0 or not mod.hook.typed then
    mod.log('unsupported game or loader, disabled')
    return
end

local flight, area, owner, step, wait = nil, nil, nil, 0, {}
local delivery
local function reset()
    flight, area, owner, wait = nil, nil, nil, {}
end

local function center(b)
    return i(b+4)+i(b+12)/2, i(b+8)+i(b+16)/2
end
local function dist2(x,y) return x*x+y*y end

-- Search active slots by story id. A newly spawned copy of the actor is not the companion.
local function companion(room)
    local arche, pet
    for k=0,7 do
        local s=d(room+0x4030+4*k)
        if s~=0 and d(s+0x9e4)==1 then
            local id=d(s+0xa10)
            if id==100000101 then arche=true end
            if id==100000104 and i(s+0xa84)>0 then pet=d(s+0xa14) end
        end
    end
    if arche and pet and pet~=0 and d(pet+0x1d0)==1 and d(pet+0x1d4)==50013
        and d(pet+0x1d8)==100000104 and d(pet+0x40)~=0 then return pet end
end

-- Only ordinary monster loot. Ignore scripted objects, expiring drops and negative amounts.
local function target(p, cash, lx, ly, range)
    if p==0 or d(p+0x1d0)==0 or i(p+0x204)>0 then return end
    local code, kind=d(p+0x1d4),d(p+0x1fc)
    if kind==1 then
        if not cash or code<100165 or code>100167 or i(p+0x200)<=0 then return end
    elseif kind==2 and code==100168 and i(p+0x208)>0 then
        if wait[p] and step<wait[p] then return end
    else return end
    local b=d(p+0x40)
    if b==0 then return end
    local x,y=center(b)
    if dist2(x-lx,y-ly)<=range*range then return x,y,kind end
end

local function nearest(world,cash,lx,ly,x,y)
    local best, tx, ty, kind, score
    for k=0,95 do
        local p=d(world+0x33e0+4*k)
        local dx,dy,t=target(p,cash,lx,ly,RANGE*100)
        if dx then
            local s=dist2(dx-x,dy-y)
            if not score or s<score then best,tx,ty,kind,score=p,dx,dy,t,s end
        else
            if wait[p] and (step>=wait[p] or d(p+0x1d0)==0 or i(p+0x204)>0) then wait[p]=nil end
        end
    end
    return best,tx,ty,kind
end

local function before(ctx)
    delivery=nil
    step=step+1
    local room=ctx.args[1]
    local w=mod.game.roster.world()
    if not w or w.room~=room then reset() return end
    local loop=d(w.world+0x1044)
    if loop==0 or d(w.world+0x3760)~=0 or d(loop+0x14)~=0 or d(loop+0x20)~=0
        or u(loop+0x2c)~=0 or mod.game.map.event() then reset() return end
    local here=d(room+0x4024)
    if here~=area or owner~=room then reset() area,owner=here,room end
    if not flight and step%5~=0 then return end
    local slot=d(room+0x200c)
    local leader=slot~=0 and d(slot+0xa14) or 0
    local pet=companion(room)
    if not pet or leader==0 or leader==pet or d(leader+0x40)==0 then flight=nil return end
    local b=d(pet+0x40)
    -- Give native actions (including Chiffon's skill animations) priority.
    if u(b+72)>=75 then flight=nil return end
    local lx,ly=center(d(leader+0x40))
    local x,y=center(b)
    if flight and (flight.body~=b or dist2(x-flight.x,y-flight.y)>6400^2) then flight=nil end
    if flight then x,y=flight.x,flight.y end
    local cash=i(room+0x4014)<i(room+0x4020)
    local p=flight and flight.p
    local tx,ty,kind
    if p then tx,ty,kind=target(p,cash,lx,ly,(RANGE+48)*100) end
    if not tx then p,tx,ty,kind=nearest(w.world,cash,lx,ly,x,y) end
    if not p then
        if not flight then return end
        -- Fly back towards the party, then let normal formation AI take over.
        tx,ty=lx,ly-1600
        if dist2(tx-x,ty-y)<4800^2 then flight=nil return end
    else
        ty=ty-800
    end
    -- Rise on long crossings and approach a low target from above.
    -- This keeps the sprite clear of platform lips without changing the drop's position.
    local dx,dy=tx-x,ty-y
    local span=math.abs(dx)
    if span>1800 then
        local lift=math.min(4800,(span-1800)*0.36)
        dy=dy-lift
        if dy>0 then dy=dy*math.max(0.12,1800/span) end
        if dy < -span then dx=dx*0.5 end
    end
    local scale=math.min(1,SPEED*100/math.max(1,math.sqrt(dist2(dx,dy))))
    x,y=math.floor(x+dx*scale+0.5),math.floor(y+dy*scale+0.5)
    x,y=math.max(i(b+12)/2,x),math.max(i(b+16)/2,y)
    put(b+4,x-i(b+12)/2)
    put(b+8,y-i(b+16)/2)
    if math.abs(dx)>250 then put(b+0x2c,dx>0 and 1 or 3) end
    flight={body=b,x=x,y=y,p=p}
    if kind==2 and dist2(tx-x,ty-y)<1100^2 then
        delivery={p=p,pet=pet,leader=leader}
    end
end

-- The engine credits coins to any party member. Items require the leader's turn.
-- For this one nearby item let the original collision test check the pet's body.
-- Neither the leader, the drop, the inventory nor the money counter is moved or edited.
local function contact(ctx)
    if delivery and ctx.args[1]==delivery.p and ctx.args[2]==delivery.leader and ctx.args[3]==0 then
        ctx.args[2]=delivery.pet
        delivery.attempt=true
    end
end
local function after()
    local a=delivery
    delivery=nil
    if a and a.attempt and d(a.p+0x1d0)~=0 and i(a.p+0x204)<=0 then
        wait[a.p]=step+RETRY -- Full bag. Leave the item available and look for other loot.
    end
end
assert(mod.hook.typed(touch,'int __thiscall(uint32_t,uint32_t,int)',{pre=contact}))
assert(mod.hook.typed(scan,'void __stdcall(uint32_t)',{pre=before,post=after}))
mod.log('1.1.1 ready',RANGE,SPEED)
