-- The orbiting stones, the rolling rock and its fracture, all from the hard-edged
-- pixels in orb_art.lua. Everything is a function of combat time. Sprites land on
-- whole pixels, turn by quarters and vanish by getting smaller, never by fading.
-- No game RNG, hit boxes, particle handles or render history.
return function(mod)
    local sin,cos,pi,floor,min,max,abs,sqrt=math.sin,math.cos,math.pi,math.floor,math.min,math.max,math.abs,math.sqrt
    local art=assert(loadfile(mod.dir..'orb_art.lua'))()
    local ink=art.ink
    local fx={duration=32}
    local function round(v) return floor(v+.5) end
    local function sprite(rows)
        local im=mod.image.new(#rows[1],#rows)
        for y,row in ipairs(rows) do
            for x=1,#row do
                local c=ink[row:sub(x,x)]
                if c then im:set(x-1,y-1,c[1],c[2],c[3],255) end
            end
        end
        return im
    end
    local core,chip,star,dot={},{},{},{}
    for k,rows in pairs(art.pose) do core[k]=sprite(rows) end
    for k,depths in ipairs(art.chip) do
        chip[k]={}
        for z,turns in ipairs(depths) do
            chip[k][z]={}
            for r,rows in ipairs(turns) do chip[k][z][r]=sprite(rows) end
        end
    end
    -- The same star, trimmed to a square of half-width n while it grows or dies.
    for n=1,6 do
        local rows={}
        for y,row in ipairs(art.star) do
            rows[y]=row:gsub('()(.)',function(x,c) return max(abs(x-7),abs(y-7))<=n and c or '.' end)
        end
        star[n]=sprite(rows)
    end
    for k,c in ipairs{'9','a','b'} do dot[k]={sprite{c},sprite{c..c,c..c}} end
    -- Orbit radius, foreshortening, tilt, initial phase, angular rate.
    local tracks={
        {30.2,.54,-.54,3.74,1.09},{30,.68,-.49,.27,1.23},
        {31.8,.73,.89,4.32,.95},{30,.49,-.68,2.06,1.36},
        {30.6,.80,.38,1.22,1.17},{26.6,.61,.95,3.14,1.51},
        {32.8,.84,-.23,4.75,1.02},{28.4,.62,-.42,2.77,1.47},
        {27.6,.43,-.62,5.21,1.54},{34,.77,.71,.94,.88}
    }
    for _,o in ipairs(tracks) do
        o.c,o.s,o.depth=cos(o[3]),sin(o[3]),sqrt(1-o[2]^2)
    end
    local function orbit(o,angle,r)
        local u,v=r*cos(angle),r*o[2]*sin(angle)
        return u*o.c-v*o.s,u*o.s+v*o.c,o.depth*sin(angle)
    end
    local function stone(k,z,turn) return chip[k][z>.32 and 3 or z<-.32 and 1 or 2][turn%4+1] end

    -- Cell seed, lateral and vertical impulse in free air, ground kick.
    local veins={
        {  4,-13,  1.35,-3.5,-5.0},{ 14, -5,  3.70,-1.9,-3.3},
        { 12,  8,  3.04, 1.2,-2.1},{  1, 14,   .52, 2.5,-1.5},
        {-10, 10, -2.66, 1.6,-2.4},{-14, -3, -3.45,-1.2,-3.6},
        { -8,-13, -1.92,-3.0,-4.6},{ -1,  0,  -.74,-1.0,-3.1},
    }
    local cells={}
    local function cellsOf(pose)
        if cells[pose] then return cells[pose] end
        local rows,map=art.pose[pose],{}
        for y=0,46 do for x=0,46 do
            if rows[y+1]:sub(x+1,x+1)~='.' then
                local X,Y=x-23,y-23
                local u=X+.75*sin(.69*Y+.2*X)+.38*sin(1.7*Y)
                local v=Y+.86*sin(.58*X-.3*Y)
                local best,k=1e4
                for j,s in ipairs(veins) do
                    local d=(u-s[1])^2+(v-s[2])^2
                    if d<best then best,k=d,j end
                end
                map[y*50+x]=k
            end
        end end
        -- A fresh break: pale amber on the upper lip, burnt orange on the lower.
        local pieces={}
        for k,s in ipairs(veins) do
            local grid={}
            for y=0,32 do
                local row={}
                for x=0,32 do
                    local px,py=x+s[1]+7,y+s[2]+7
                    local i,c=py*50+px,'.'
                    if px>=0 and px<=46 and py>=0 and py<=46 and map[i]==k then
                        c=rows[py+1]:sub(px+1,px+1)
                        if (px>0 and map[i-1] or k)~=k or (map[i-50] or k)~=k then c=(px+py)%3==0 and 'b' or 'a'
                        elseif (px<46 and map[i+1] or k)~=k or (map[i+50] or k)~=k then c='9' end
                    end
                    row[x+1]=c
                end
                grid[y+1]=row
            end
            pieces[k]={grid=grid}
        end
        cells[pose]=pieces
        return pieces
    end
    local function turned(piece,r)
        r=r%4
        if not piece[r] then
            local rows={}
            for y=1,33 do
                local row={}
                for x=1,33 do
                    local i,j=x,y
                    for _=1,r do i,j=j,34-i end
                    row[x]=piece.grid[j][i]
                end
                rows[y]=table.concat(row)
            end
            piece[r]=sprite(rows)
        end
        return piece[r]
    end
    local function land(y,floorY,bounce) return floorY and y>floorY and floorY-bounce or y end

    -- A star kindles in front of the palm while three stones close round it.
    local kindle={2,2,2,3,3,4,4,5,5,6,6}
    function fx.gather(q,x,y,put)
        local t,dir=q.t,q.sign
        x,y=round(x),round(y)
        if t>=16 then
            put(core[0],x,y)
            put(star[6],x+7,y-2)
            return
        end
        for k=0,5 do
            local h=(t-6-k)/5
            if h>0 and h<1 then
                local a=k*1.05+h*1.5
                put(dot[k%3+1][k%2+1],x+dir*(1-h)*15*cos(a),y+(1-h)*12*sin(a))
            end
        end
        put(star[kindle[max(1,t-4)]],x,y)
        for k=0,2 do
            local h=min(1,(t-8-k*2)/3)
            if h>0 then
                local a=k*2.094-.55
                put(stone(h<.7 and 3 or k==1 and 1 or 2,1,k),x+dir*(8*cos(a)*h-9*(1-h)),y+7*sin(a)*h+5*(1-h))
            end
        end
    end

    local function shatter(q,pose,x,y,dt,put)
        local quiet=q.why=='fade'
        if not quiet and dt>=2 and dt<9 then       -- broken arcs of the shock
            local r=13+36*(1-(1-dt/12)^2)
            local span=3-floor(dt/4)
            for k=0,11 do
                if k%3~=1 then
                    for i=-span,span do
                        local a=k*pi/6+.2+i*.035
                        put(dot[abs(i)<2 and dt<6 and 3 or dt<7 and 2 or 1][dt<5 and 2 or 1],x+r*cos(a),y+r*sin(a))
                    end
                end
            end
        end
        local force=quiet and .62 or .75
        local pieces=cellsOf(pose)
        for k,s in ipairs(veins) do
            local n=k-1
            local f=max(0,dt-2-n%2)
            local life=21+n%4*2
            if f<life then
                local g=f/(1+.035*f)
                local dx=s[1]+g*(s[3]*force+q.sign*.32)
                local dy
                if q.floorY then
                    local vy=s[5]
                    local hitAt=(sqrt(max(0,vy*vy+.8*(q.floorY-s[2])))-vy)/.4
                    if f<hitAt then dy=s[2]+f*(vy+.2*f)
                    else
                        local b=f-hitAt
                        dy=q.floorY+min(0,b*(.2*b-.36*(vy+.4*hitAt)))
                    end
                else dy=s[2]+s[4]*force*g+f*(.095*f-(q.aim==3 and 1.5 or .81)) end
                local im
                if f>=life-4 then im=stone(8+n%3,1,n)
                elseif f>=life-9 then im=stone(1+n%3,1,n+floor(f/4))
                else im=turned(pieces[k],floor(f/5)*(n%2==1 and 1 or -1)*q.sign) end
                put(im,x+dx,y+dy)
            end
        end
        for k=0,18 do
            local f=dt-k%5
            if f>=0 and f<12+k%7 then
                local a=k*2.4+q.orbitPhase
                local v=2.4+k%4*.8
                local g=f/(1+.05*f)
                local dy=v*sin(a)
                if q.floorY then dy=-abs(dy) end
                dy=dy*g-f*(1.4-.09*f)
                put(dot[f<5 and 3 or f<10 and 2 or 1][f<6 and k%2==1 and 2 or 1],
                    x+q.sign*(v*cos(a)*g+.5*f),y+land(dy,q.floorY,0))
            end
        end
        if dt<6 then put(star[quiet and max(1,4-dt) or ({6,6,6,5,4,2})[dt+1]],x+4*q.sign,y) end
    end

    function fx.draw(q,x,y,put)
        x,y=round(x),round(y)
        local age=(q.stop or q.t)-17
        local dt=q.stop and q.t-q.stop
        local t=age/24
        local lag=sin(pi*min(1,max(0,age/10)))
        local dir=q.sign
        local along=q.aim==3 and -.88 or q.aim==2 and .24 or .05
        -- Eight poses across the 48 steps, each held for six.
        local beat=max(0,floor(age/6))
        local pose=dir*min(8,beat)
        -- Back pass, central mass, front pass.
        for layer=0,1 do
            if layer==1 then
                if dt then shatter(q,pose,x,y,dt,put)
                else put(core[pose],x,y) end
            end
            for k,o in ipairs(tracks) do
                local n=k-1
                local phase=o[4]+q.orbitPhase*o[5]
                local a=phase+1.20*t*o[5]
                local r=o[1]+.9*sin(phase+1.05*t)
                local dx,dy,z=orbit(o,a,r)
                local f=dt and max(0,dt-1) or 0
                local life=20+n%4*2
                if (layer==1)==(z>=0) and f<life then
                    local drag=lag*(1.8+.42*k)
                    dx,dy=dx-drag,dy-drag*along
                    if q.aim==2 and dy>12 then dy=12+(dy-12)*.33 end
                    if age<=1 then dx=max(-21,dx) end
                    if dt then
                        -- Preserve each chip's tangent on release, then gravity takes over.
                        local tx,ty=orbit(o,a+pi/2,r)
                        local push=(q.why=='fade' and .059 or .088)*f/(1+.032*f)
                        local lift=ty*.047*o[5]+dy*.057-1.9
                        if q.floorY then lift=min(-1.5-k*.17,lift) end
                        dx=dx+tx*.051*o[5]*f+dx*push+.46*f
                        dy=dy+f*lift+.119*f*f
                        dy=land(dy,q.floorY,abs(sin(f*.4))*max(0,4-f*.2))
                    end
                    local shape=k
                    if f>=life-5 then shape=n%2==1 and 10 or 8 end
                    put(stone(shape,z,dir*beat*(n%2==1 and 1 or -1)+n+floor(f/3)),x+dir*dx,y+dy)
                end
            end
        end
    end
    return fx
end
