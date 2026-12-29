-- 琉璃桥. Temporary one-way floor written into the live collision grid.
-- Nothing here touches map resources, the save file or the combat RNG.
return function(mod,rockfall)
    local ffi=require('ffi')
    local m,game=mod.mem,mod.game
    local u,d,i,byte=m.read_u16,m.read_u32,m.read_i32,m.read_u8
    local floor,min,max=math.floor,math.min,math.max

    -- Runtime tuning. Ticks are 16 ms simulation steps, lengths are pixels.
    local T={
        cost=4,          -- MP, charged by the native stage only on release
        rate=35,              -- 29 charge ticks, excluding the opening and release
        grow=6,          -- ticks per 32 px cell, about 0.1 s
        cells=40,        -- longest bridge
        life=1875,       -- 30 seconds, counted from the last cell
        crack=190,       -- first cracks this long before the end, about 3 s
        blink=64,        -- flicker during the last second
        burst=44,        -- lifetime of the falling shards
        reach=64,        -- how far past her feet an edge still counts
        depth=96,        -- a drop shallower than this is a step, not a gap
        body=56,         -- head room needed above the glass
        material=6,      -- footstep surface used by stock one-way platforms
        still=60,        -- ticks an object must hold still under her feet
    }
    local CELL=32

    -- Same stage machine and action id as 岩石落, like 磐岩加护.
    local s={zh=string.char(193,240,193,167,199,197),en='Glass Bridge',duration=30}
    s.record=ffi.new('uint32_t[192]')
    ffi.copy(s.record,rockfall.record,0x300)
    s.id=rockfall.id
    s.hudId=rockfall.id+2
    s.record[0x2d4/4]=T.cost
    s.record[0x2d8/4]=T.rate
    s.record[0xac/4]=0x10000+130 -- third extra cell of the private HUD sheet
    s.cost,s.rate,s.T=T.cost,T.rate,T

    local art=assert(loadfile(mod.dir..'glass_art.lua'))()(mod)
    local cue=assert(loadfile(mod.dir..'glass_audio.lua'))()(mod)

    -- One 32-byte height profile per sub-cell level. Surface = 33-height, so
    -- the glass meets the ledge to the pixel. The address also marks a cell
    -- as ours: no stock record can point here. Keep the array referenced.
    local levels=ffi.new('uint8_t[32][32]')
    for sub=0,31 do ffi.fill(levels[sub],32,33-sub) end
    local base=tonumber(ffi.cast('uintptr_t',ffi.cast('void*',levels)))
    s.levels=levels
    local function ours(ref) return ref>=base and ref<base+1024 end

    local function place()
        local w,map=game.roster.world(),game.map.get()
        if not w or w.room==0 or not map then return end
        local grid=d(w.world+0x1048)
        if grid~=0 then return map.area,w.room,grid end
    end
    local function dims(grid)
        return min(512,d(grid+0x2c1030)),min(128,d(grid+0x2c1034))
    end
    local function cellAt(grid,col,row) return grid+0x140030+(col*128+row)*16 end

    -- Highest walkable top inside [y0,y1] at one pixel column.
    local function find(grid,rows,x,y0,y1)
        local col=floor(x/CELL)
        for row=max(0,floor(y0/CELL)),min(rows-1,floor(y1/CELL)) do
            local cell=cellAt(grid,col,row)
            local kind=u(cell)
            if kind==1 or kind==10 then
                local ref=d(cell+8)
                local h=ref==0 and 33 or byte(ref+x%CELL)
                local top=row*CELL+33-h
                if h>1 and top>=y0 and top<=y1 then return top,ref end
            end
        end
    end
    local function solid(grid,rows,x,y)
        local row=floor(y/CELL)
        if row<0 or row>=rows then return false end
        local cell=cellAt(grid,floor(x/CELL),row)
        if u(cell)~=10 then return false end
        local ref=d(cell+8)
        return ref==0 or y%CELL>32-byte(ref+x%CELL)
    end

    -- Wooden bridges, crates and shelves are not in the grid. They are map
    -- objects in the world's collision list that bodies can stand on.
    -- These codes have no motion of their own, so they also count as a bank.
    local fixed={}
    for _,code in ipairs({70270,70280,70281,70282,70290,70303,70352,70355,70367,70380}) do fixed[code]=true end
    local lift={[70201]=true,[70202]=true} -- baskets pause at both ends
    local rest={}   -- the object under her feet, and since when it has not moved
    local function top(e)
        local b=d(e+0x40)
        return floor((i(b+8)+i(b+20))/100)
    end
    local function settled(e)
        local code=d(e+0x1d4)
        return fixed[code] or not lift[code] and rest.e==e and rest.n>=T.still
    end
    -- Object floors that may carry or stop the glass. "under" is her own.
    local function objects(under)
        local w,out=game.roster.world(),{}
        local list=w and d(w.world+0x3790) or 0
        if list==0 then return out end
        local items=d(list+4)
        for k=0,u(list+8)-1 do
            local e=d(items+k*4)
            local kind=e~=0 and d(e+0x108) or 0
            -- A story switch hides a bridge section by clearing its mode.
            if d(e+0x104)==3 and (kind==2 or kind==3) and (fixed[d(e+0x1d4)] or e==under) then
                local b=d(e+0x40)
                if byte(b)~=0 and byte(b+0x7c)==0 then
                    out[#out+1]={e=e,x0=floor(i(b+4)/100),x1=floor((i(b+4)+i(b+12))/100),y=top(e)}
                end
            end
        end
        return out
    end
    local function object(list,x,y0,y1,skip)
        for _,o in ipairs(list) do
            if o.e~=skip and x>=o.x0 and x<o.x1 and o.y>=y0 and o.y<=y1 then return o.y,o end
        end
    end

    -- The broken bridge on the Barness road also has an unseen wall in its
    -- gap until the story repairs it. Glass opens that one wall only, for as
    -- long as it stands. Empty this table to keep the original limit.
    local gates={[260130]=260130510}
    local function gate()
        local w,map=game.roster.world(),game.map.get()
        local handle=w and map and gates[map.area]
        local list=handle and d(w.world+0x3790) or 0
        if list==0 then return end
        local items=d(list+4)
        for k=0,u(list+8)-1 do
            local e=d(items+k*4)
            if e~=0 and d(e+0x1d4)==70820 and d(e+0x1d8)==handle then return e end
        end
    end

    -- Ask the engine's own horizontal mover, in probe mode, whether a body
    -- standing on the glass could cross this cell. It sees crates, doors and
    -- pushable blocks. "nocollide" leaves monsters and people out of it.
    local move=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,int,int,int,int,int,int)',mod.va.ent_move_h)
    local ghost=ffi.new('uint32_t[192]')
    local ghostAt=tonumber(ffi.cast('uintptr_t',ghost))
    local function crosses(a,b,col,y,dir)
        ffi.copy(ghost,ffi.cast('void*',b),0x294)
        local w,h=i(b+12),i(b+16)
        ghost[1]=(dir>0 and col*3200-w or (col+1)*3200)%4294967296
        ghost[2]=(y*100-h)%4294967296
        ffi.cast('uint8_t*',ghost)[0x7c]=1
        ghost[0x284/4]=0
        -- The probe looks past the gate and puts it straight back.
        local e=gate()
        local mode=e and d(e+0x104) or 0
        if mode~=0 then m.write_u32(e+0x104,0) end
        local free=move(a,ghostAt,dir*3200,0,0,0,0,1)~=0
        if mode~=0 then m.write_u32(e+0x104,mode) end
        return free
    end

    -- Why the next cell cannot be glazed, or nil when it is free.
    local function blocked(q,col)
        local list=objects()
        local grid=q.grid
        local cols,rows=dims(grid)
        if col<0 or col>=cols then return 'map' end
        local cell=cellAt(grid,col,q.row)
        if u(cell)~=0 then return 'bank' end
        if d(cell+12)~=0 or d(cell+8)~=0 then return 'object' end
        local y=q.y
        for row=max(0,floor((y-T.body)/CELL)),floor((y-1)/CELL) do
            if row<rows and u(cellAt(grid,col,row))==10 then return 'wall' end
        end
        -- A bank within one easy step above or below is the far side.
        for _,off in ipairs({2,16,29}) do
            if find(grid,rows,col*CELL+off,y-16,y+CELL) then return 'bank' end
            if object(list,col*CELL+off,y-16,y+CELL,q.under) then return 'bank' end
        end
        if not crosses(q.a,q.b,col,y,q.dir) then return 'object' end
    end

    -- Incomplete ground: she stands on fixed floor that ends in front of her.
    -- Returns the first empty column, the height to match, and a direction.
    local function edge(a,b)
        local area,room,grid=place()
        if not area then return nil,'map' end
        local air=d(b+36)==0
        local under=air and 0 or d(b+0x284)
        if under~=0 and not settled(under) then return nil,'moving floor' end
        local list=objects(under)
        local cols,rows=dims(grid)
        local dir=u(b+44)==3 and -1 or 1
        local half=floor(i(b+12)/200)
        local mid=floor((i(b+4)+i(b+12)/2)/100)
        local feet=floor((i(b+8)+i(b+16))/100)
        local limit=cols*CELL
        local x,y,ref
        -- Match her heel on the ground. In the air use the first bank below
        -- her footprint, including the lip she just jumped past within reach.
        local from,to=air and feet or feet-1,air and rows*CELL or feet+1
        for off=half-1,-half-(air and T.reach or 0),-1 do
            local at=mid+dir*off
            if at>=0 and at<limit then
                local top,mark=find(grid,rows,at,from,to)
                if air then
                    for _,p in ipairs(list) do
                        if at>=p.x0 and at<p.x1 and p.y>=from and p.y<=to and (not top or p.y<top) then
                            top,mark=p.y,0
                        end
                    end
                elseif not top then top,mark=object(list,at,from,to),0 end
                if top then
                    x,y,ref=at,top,mark
                    if not air or y==from then break end
                    to=y-1
                end
            end
        end
        if not x then return nil,'no floor' end
        if ours(ref) then return nil,'on glass' end
        local plank=select(2,object(list,x,y-1,y+1))
        for at=x+dir,mid+dir*(half+T.reach),dir do
            if at<0 or at>=limit then return nil,'map' end
            if solid(grid,rows,at,y-6) or solid(grid,rows,at,y-28) or solid(grid,rows,at,y-52) then return nil,'wall' end
            local top,mark=find(grid,rows,at,y-3,y+3)
            local held
            if not top then
                top,held=object(list,at,y-3,y+3)
                mark=0
            end
            if top then
                if ours(mark) then return nil,'on glass' end
                y,plank=top,held
            elseif find(grid,rows,at,y-CELL,y+T.depth) then return nil,'step'
            else
                -- Floors end on a cell boundary. Anything else is scenery.
                -- An object may end anywhere: the glass starts under its end.
                if not plank and at%CELL~=(dir>0 and 0 or CELL-1) then return nil,'broken cell' end
                local q={a=a,b=b,area=area,room=room,grid=grid,dir=dir,y=y,row=floor(y/CELL),col=floor(at/CELL),under=plank and plank.e}
                if q.row<0 or q.row>=rows then return nil,'map' end
                local why=blocked(q,q.col)
                if why then return nil,why end
                return q
            end
        end
        return nil,'whole ground'
    end
    function s.ready(a,b)
        local q,why=edge(a,b)
        return q~=nil,why
    end

    -- ---------------------------------------------------------------- bridge
    local G={}
    local live      -- the one standing bridge
    local shards    -- falling pieces of the last one, drawing only
    local beat=0
    G.stats={}
    local function same(q)
        local area,room,grid=place()
        return area==q.area and room==q.room and grid==q.grid
    end
    local function address(q,col) return cellAt(q.grid,col,q.row) end
    local function mine(q,col)
        local cell=address(q,col)
        return u(cell)==1 and d(cell+8)==q.ref
    end
    local function put(q,col)
        local cell=address(q,col)
        local mark=q.grid+0x2c1040+(col*128+q.row)*2
        q.saved[#q.saved+1]={col=col,data=assert(m.read_bytes(cell,16)),mark=mark,d=u(mark)}
        -- Region D is 0 under every stock one-way platform. A wooden bridge
        -- marks its whole span, also where sections are missing. Clear that
        -- for as long as the glass stands, or the fall-recovery point would
        -- be taken on glass and drop her into the gap again and again.
        if u(mark)~=0 then m.write_u16(mark,0) end
        m.write_u32(cell+4,T.material)
        m.write_u32(cell+8,q.ref)
        m.write_u32(cell+12,0)
        m.write_u16(cell,1)
    end
    -- Give back exactly the cells that still carry our mark. A reloaded room
    -- has rebuilt its grid, so those records are no longer ours to restore.
    local function restore(q)
        local n=0
        for _,c in ipairs(q.saved) do
            if mine(q,c.col) then
                local cell=address(q,c.col)
                ffi.copy(ffi.cast('void*',cell),c.data,16)
                if c.d~=0 and u(c.mark)==0 then m.write_u16(c.mark,c.d) end
                n=n+1
            end
        end
        return n
    end
    local function finish(why,broken)
        local q=live
        if not q then return end
        live=nil
        local here=same(q)
        if q.gate and here and gate()==q.gate and d(q.gate+0x104)==0 then
            m.write_u32(q.gate+0x104,q.mode)
            mod.log('Glass gate closed')
        end
        local n=here and restore(q) or 0
        if broken and n>0 then
            shards={q=q,t=0}
            cue('shatter')
        end
        mod.log('Glass end',why,n,#q.saved)
        G.stats.ended,G.stats.restored=why,n
    end
    function G.clear() finish('clear') shards=nil end
    function G.active() return live end

    function s.deny() cue('deny') end
    function s.aim() end
    function s.launch(e)
        local q,why=edge(e.a,e.b)
        if not q then mod.log('Glass refused',why) return end
        finish('recast',true)
        q.saved,q.t,q.ref={},0,base+(q.y%CELL)*CELL
        q.first=q.col
        live=q
        local e=gate()
        if e and d(e+0x104)~=0 then
            q.gate,q.mode=e,d(e+0x104)
            m.write_u32(e+0x104,0)
            mod.log('Glass gate open')
        end
        put(q,q.col)
        cue('grow')
        mod.log('Glass start',q.area,q.col,q.row,q.y%CELL,q.dir)
    end
    function s.step() end
    function s.draw() end

    local function advance()
        if shards then
            shards.t=shards.t+1
            if shards.t>T.burst then shards=nil end
        end
        local q=live
        if not q then return end
        if not same(q) then finish('map') return end
        if not mine(q,q.first) then finish('rebuilt') return end
        q.t=q.t+1
        if not q.done then
            if q.t%T.grow==0 then
                local col=q.col+q.dir
                local why=#q.saved>=T.cells and 'length' or blocked(q,col)
                if why then
                    q.done,q.why=q.t,why
                    cue('set')
                    mod.log('Glass complete',#q.saved,why)
                else
                    q.col=col
                    put(q,col)
                    if #q.saved%2==0 then cue('grow') end
                end
            end
            return
        end
        -- Nobody falls off for having stopped to talk.
        if game.map.event and game.map.event() then q.done=q.done+1 return end
        local left=T.life-(q.t-q.done)
        if left==T.crack or left==floor(T.crack*.55) then cue('crack') end
        if left<=0 then finish('time',true) end
    end
    -- Her own simulation step is the clock. If she is down or not simulated,
    -- frame() keeps the same pace so that no floor can outlive its time.
    local lastBeat,lastClock,idle=0,os.clock(),0
    function G.step(b)
        beat=beat+1
        local e=b and d(b+0x284) or 0
        if e==0 then rest.e=nil
        else
            local o=d(e+0x40)
            local x,y=i(o+4),i(o+8)
            if rest.e==e and rest.x==x and rest.y==y then rest.n=rest.n+1
            else rest.e,rest.x,rest.y,rest.n=e,x,y,0 end
        end
        advance()
    end
    function G.frame(running)
        local now=os.clock()
        local dt=min(.1,max(0,now-lastClock))
        lastClock=now
        if beat~=lastBeat or not running then lastBeat,idle=beat,0 return end
        if not live and not shards then idle=0 return end
        idle=idle+dt
        while idle>=.25 do
            idle=idle-.016
            advance()
        end
    end

    function G.draw(w,rl)
        if not live and not shards then return end
        if rl==0 or d(rl+20)~=0 or u(rl+44)~=0 or d(w.world+0x3760)~=0 then return end
        local cam=game.camera.get()
        if not cam then return end
        local left,top=floor(cam.left/100),floor(cam.top/100)
        local wide=floor(cam.width/100)
        local function each(q,f)
            local n=#q.saved
            for k=1,n do
                local col=q.first+(k-1)*q.dir
                local x=col*CELL-left
                if x>-CELL-16 and x<wide+16 then f(k,n,col,x,q.y-top) end
            end
        end
        local q=live
        if q and same(q) then
            local remain=q.done and T.life-(q.t-q.done) or T.life
            local stage=remain<=T.crack and min(3,1+floor((T.crack-remain)*3/T.crack)) or 0
            local alpha=remain<T.blink and floor(remain/5)%2==0 and 150 or 255
            local part=q.done and 1 or min(1,(q.t%T.grow+1)/T.grow)
            -- The light breathes, and falters once the glass starts to crack.
            local glow=floor(198+50*math.sin(q.t*.035))
            if stage>0 then glow=floor((q.t%23<3 and .35 or 1.05-stage*.2)*glow) end
            if alpha<255 then glow=floor(glow*.5) end
            each(q,function(k,n,col,x,y)
                art.light(col,x,y,q.dir,k==1,k==n and q.done~=nil,k==n and part or 1,glow)
                art.cell(col,x,y,q.dir,k==1,k==n and q.done~=nil,k==n and part or 1,stage,alpha)
            end)
            if not q.done then
                local tip=q.col*CELL-left+(q.dir>0 and floor(32*part) or 32-floor(32*part))
                art.spark(tip,q.y-top,q.t,q.dir)
            else
                local n,age=#q.saved,q.t-q.done
                if age<18 then art.sweep(q.first*CELL-left,q.y-top,q.dir,n,age/18)
                elseif stage==0 then art.pulse(q.first*CELL-left,q.y-top,q.dir,n,age-18) end
                if stage==0 then each(q,function(_,_,col,x,y) art.rise(col,x,y,q.t) end) end
            end
        end
        if shards and same(shards.q) then
            each(shards.q,function(_,_,col,x,y) art.burst(col,x,y,shards.t) end)
        end
    end
    s.glass=G
    return s
end
