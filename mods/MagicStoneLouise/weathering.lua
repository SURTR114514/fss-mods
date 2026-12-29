-- 风化 / Weathered. Every blow of the sandstorm wears a foe down one layer.
-- Nothing is written to the save, the stat tables or the original status list:
-- only the live character's own resistance modifier and walking speed change.
return function(mod)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    local floor,min,max=math.floor,math.min,math.max

    -- Tuning. Ticks are 16 ms.
    local T={
        layers=3,             -- most layers
        guard=.10,            -- each layer takes this share of both resistances
        slow=.20,             -- walking speed lost at full layers
        life=500,             -- 8 s, started again by every blow
        boss=.5,              -- share of all of it that a boss feels
        -- Ghosts have no body to wear away: Ghost, Mage Ghost, Curse Ghost, Mother Ghost 1 and 2.
        immune={[51081]=true,[51082]=true,[51083]=true,[100191]=true,[100199]=true},
    }
    local W={T=T,stats={}}
    local worn={}             -- by character address
    local GUARD,WARD,BOSS=0xc7f0,0xc7f4,0x15ab8
    -- Top speeds: walking, running, in the air. JP offsets, 0x20 above the English edition.
    local SPEEDS={0x1598c,0x159b0,0x159c8}

    ------------------------------------------------------------------ rules
    local function same(q)
        return d(q.a+0x1d0)==1 and d(q.a+0x40)==q.b and d(q.a+0x1d4)==q.code and d(q.a+0x1d8)==q.handle and d(q.a+0x760)==q.st
    end
    local function stride(q,on)
        for k,at in ipairs(SPEEDS) do
            local now=i(q.a+at)
            if on then
                -- The game may set a new pace at any time: always slow the latest one.
                if now~=q.mine[k] and now>0 then
                    q.pace[k],q.mine[k]=now,floor(now*(1-T.slow*q.share)+.5)
                    m.write_u32(q.a+at,q.mine[k])
                end
            elseif q.mine[k] then
                if now==q.mine[k] then m.write_u32(q.a+at,q.pace[k]) end
                q.mine[k]=nil
            end
        end
    end
    -- The game sets these modifiers back to its own value on every step, after
    -- it has rolled the damage, so one write per step is worth exactly one step.
    -- If a step was skipped the value is still ours and must not be cut twice.
    local function soften(q,field,base)
        local now=i(q.a+field)
        if q[field] and q[field]~=0 and now==q[field..'at'] then return end
        local cut=floor(max(0,base)*T.guard*q.n*q.share+.5)
        q[field],q[field..'at']=cut,now-cut
        if cut>0 then m.write_u32(q.a+field,(now-cut)%4294967296) end
    end
    local function resist(st) return i(st+0x90)+i(st+0x78)+i(st+0x68),i(st+0x98)+i(st+0x80)+i(st+0x70) end
    function W.immune(a) return T.immune[d(a+0x1d4)]==true end
    -- One more layer. Returns the number of layers, or nil for a foe that cannot wear.
    function W.add(a)
        local b,st=d(a+0x40),d(a+0x760)
        if d(a+0x1d0)~=1 or b==0 or st==0 or W.immune(a) then return end
        local q=worn[a]
        if not q or not same(q) then
            q={a=a,b=b,st=st,code=d(a+0x1d4),handle=d(a+0x1d8),n=0,pace={},mine={},share=d(a+BOSS)==1 and T.boss or 1,seed=floor(a/16)%61}
            worn[a]=q
        end
        q.n,q.left,q.flash=min(T.layers,q.n+1),T.life,5
        W.stats.layers=(W.stats.layers or 0)+1
        W.shed(q,q.n==T.layers and 14 or 7)
        return q.n
    end
    function W.get(a) local q=worn[a] if q and same(q) then return q end end
    -- Nobody drags their feet through a scene. The next tick slows them again.
    function W.rest() for _,q in pairs(worn) do if same(q) then stride(q) end end end
    function W.clear()
        for a,q in pairs(worn) do if same(q) then stride(q) end worn[a]=nil end
        W.scrap()
    end

    ------------------------------------------------------------------ picture
    -- The foe's own current sprite is turned to sandstone patch by patch. Each
    -- pixel keeps the light and shade the original artist gave it.
    local SAND={}
    for k,h in ipairs({'3a3034','5e4c48','7e6a5e','9c8872','b8a488','d2c2a4','e6dabe','f6eed8'}) do
        SAND[k]={tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5,6),16)}
    end
    local LOOK={1,3,5}        -- layers to the five stages of the picture
    local SHARE={.17,.31,.45,.59,.73} -- of the body, exactly
    local seed=4099
    local function rnd() seed=(seed*16807)%2147483647 return seed/2147483647 end
    local grid=ffi.new('float[4096]')
    for k=0,4095 do grid[k]=rnd() end
    local function noise(x,y,sx,sy,k)
        x,y=x/sx+k*7,y/sy+k*13
        local ix,iy=floor(x),floor(y)
        local fx,fy=x-ix,y-iy
        fx,fy=fx*fx*(3-2*fx),fy*fy*(3-2*fy)
        local a,b=iy%64*64,(iy+1)%64*64
        local c,e=ix%64,(ix+1)%64
        return (grid[a+c]*(1-fx)+grid[a+e]*fx)*(1-fy)+(grid[b+c]*(1-fx)+grid[b+e]*fx)*fy
    end
    local sheets,made,count={},{},0
    local function sheetOf(bank)
        local s=sheets[bank]
        if s==nil then
            s=false
            local info=game.sprites.bank(bank)
            local ok,img=pcall(game.sprites.sheet,bank)
            if info and ok and img and info.cell_w>0 and info.cell_h>0 then
                s={w=info.cell_w,h=info.cell_h,mirror=info.mirror,img=img,across=max(1,floor(img.w/info.cell_w))}
                s.count=s.across*floor(img.h/s.h)
            else mod.log('Weathering: no sheet for bank',bank) end
            sheets[bank]=s
        end
        return s
    end
    -- img = sheet, ox oy = corner of the cell, foot = lowest row of the body in the cell
    local function crust(s,cell,left,n,k)
        local ox,oy=cell%s.across*s.w,floor(cell/s.across)*s.h
        local w,h,px,pal,W0=s.w,s.h,s.img.px,s.img.pal,s.img.w
        local top,foot
        for y=0,h-1 do for x=0,w-1 do if px[(oy+y)*W0+ox+x]~=0 then top=top or y foot=y break end end end
        if not top then return false end
        local im=mod.image.new(w,h)
        local tall=max(1,foot-top)
        local on=ffi.new('uint8_t[?]',w*h)
        local list={}
        for y=top,foot do
            local up=(foot-y)/tall
            for x=0,w-1 do if px[(oy+y)*W0+ox+x]~=0 then
                local X=left and w-1-x or x
                -- Broad patches with a ragged edge, thicker towards the feet.
                list[#list+1]={.80*noise(X,y,10,6.5,k)+.20*noise(X,y,2.6,2.2,k+3)+.30*up,y*w+x}
            end end
        end
        table.sort(list,function(p,q) if p[1]~=q[1] then return p[1]<q[1] end return p[2]<q[2] end)
        for j=1,floor(#list*SHARE[n]+.5) do on[list[j][2]]=1 end
        local function vein(x,y) return noise(x+.5*y,y-.25*x,8,9,k+9)>.5 end
        for y=top,foot do for x=0,w-1 do if on[y*w+x]==1 then
            local c=pal[px[(oy+y)*W0+ox+x]]
            local X=left and w-1-x or x
            local light=(c[1]*.30+c[2]*.59+c[3]*.11)/255
            local l=1.5+6.2*light^.8+(noise(X,y,1.7,1.3,k+5)-.5)*1.7
            local below=y<foot and on[(y+1)*w+x]==0
            local above=y>top and on[(y-1)*w+x]==0 and px[(oy+y-1)*W0+ox+x]~=0
            if above then l=l+1.1 elseif below then l=l-1.8 end
            -- From the third layer on the crust cracks through.
            if n>=3 then
                local v=vein(X,y)
                if (vein(X+1,y)~=v or vein(X,y+1)~=v) and noise(X,y,6,6,k+11)<.42+.12*(n-3) then l=n>=5 and 1.2 or 2 end
            end
            local q=SAND[max(1,min(8,floor(l+.5)))]
            im:set(x,y,q[1],q[2],q[3],255)
        end end end
        return im
    end
    function W.crust(bank,cell,left,n,k)
        local key=((bank*4096+cell)*8+n)*64+k
        local im=made[key]
        if im==nil then
            local s=sheetOf(bank)
            if not s or cell>=s.count then return end
            if count>=240 then made,count={},0 end
            im=crust(s,cell,left,n,k)
            made[key]=im
            count=count+1
        end
        return im or nil,sheets[bank]
    end

    -- Grains that crumble off.
    local dot={}
    for k=2,8 do
        dot[k]={}
        for n,size in ipairs({{1,1},{2,1},{2,2}}) do
            local im=mod.image.new(size[1],size[2])
            for y=0,size[2]-1 do for x=0,size[1]-1 do
                local c=SAND[max(1,k-(y>0 and 2 or 0)-(x>0 and 1 or 0))]
                im:set(x,y,c[1],c[2],c[3],255)
            end end
            dot[k][n]=im
        end
    end
    local grains={}
    function W.scrap() grains={} end
    local function grain(q,push)
        local x,y,w,h=i(q.b+4)/100,i(q.b+8)/100,i(q.b+12)/100,i(q.b+16)/100
        local side=rnd()*2-1
        grains[#grains+1]={x=x+w/2+side*w*.45,y=y+h*(.15+.8*rnd()),vx=side*push*(.4+.9*rnd()),vy=push>0 and -.5-1.2*rnd() or .1,
            floor=y+h,t=0,life=22+floor(20*rnd()),im=dot[3+floor(rnd()*5.99)][rnd()<.6 and 1 or rnd()<.6 and 2 or 3]}
    end
    function W.shed(q,n) for _=1,n do grain(q,1) end end

    local function tick()
        for a,q in pairs(worn) do
            if not same(q) then worn[a]=nil
            elseif i(q.st+0x54)<=0 then
                stride(q)
                W.shed(q,18)
                worn[a]=nil
            else
                q.left,q.flash=q.left-1,max(0,q.flash-1)
                if q.left<=0 then
                    stride(q)
                    W.shed(q,16)
                    worn[a]=nil
                    W.stats.ended=(W.stats.ended or 0)+1
                else
                    local body,spirit=resist(q.st)
                    soften(q,GUARD,body)
                    soften(q,WARD,spirit)
                    stride(q,q.n>=T.layers)
                    if rnd()<.035*q.n then grain(q,0) end
                end
            end
        end
        if #grains>0 then
            local keep={}
            for _,g in ipairs(grains) do
                g.t=g.t+1
                g.x,g.y,g.vy=g.x+g.vx,g.y+g.vy,g.vy+.11
                if g.y>g.floor-1 then g.y,g.vy,g.vx=g.floor-1,0,g.vx*.5 end
                if g.t<g.life then keep[#keep+1]=g end
            end
            while #keep>140 do table.remove(keep,1) end
            grains=keep
        end
    end
    function W.busy() return next(worn)~=nil or #grains>0 end
    assert(game.script.on_tick(function()
        if not W.busy() then return end
        local ok,err=pcall(tick)
        if not ok then mod.log('Weathering error',err) pcall(W.clear) worn={} end
    end))

    -- The game's own pose resolver says which cell is on screen and where.
    local pose=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,uint32_t)',mod.va.entity_sprite_desc)
    local desc=ffi.new('uint8_t[64]')
    local descAt=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',desc)))
    function W.locate(q)
        ffi.fill(desc,64)
        if pose(q.a,q.b,descAt)==0 then return end
        local p,c=ffi.cast('int32_t*',desc),ffi.cast('uint16_t*',desc)
        return floor(i(q.b+4)/100)+i(q.b+0x40)+p[0],floor(i(q.b+8)/100)+i(q.b+0x44)+p[1],c[4],c[5]
    end
    function W.draw(left,top)
        for _,q in pairs(worn) do
            if same(q) and byte(q.b)==1 then
                local x,y,bank,cell=W.locate(q)
                if x then
                    local im=W.crust(bank,cell,u(q.b+0x2c)==3,LOOK[q.n],q.seed)
                    if im then mod.gfx.image(im,x-left,y-top) q.seen=(q.seen or 0)+1 end
                end
            end
        end
        for _,g in ipairs(grains) do mod.gfx.image(g.im,floor(g.x+.5)-left,floor(g.y+.5)-top) end
    end
    mod.log('Weathering ready')
    return W
end
