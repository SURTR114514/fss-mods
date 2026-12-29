-- Louise's own growth. The game raises her with Arche's rows, because her slot is a
-- 50010 member and the party table has no row for her id. Here the same rise is taken
-- again from the rows below: every level closes a random part of the gap to its row,
-- just as for the other three. Nothing else is written to the save.
return function(mod,louise)
    local m=mod.mem
    local d,i=m.read_u32,m.read_i32
    local floor,max,min=math.floor,math.max,math.min
    local G={stats={}}

    -- One row for each level: HP, MP, attack, defence, spirit, resistance, EXP to the next.
    local ROWS={
        { 80, 65,16,16,16, 8,   220},
        { 95, 75,20,20,20,10,   440},
        {115, 85,23,23,24,13,   900},
        {135, 95,26,26,27,16,  1500},
        {145,110,28,28,29,18,  2000},
        {155,120,30,31,31,20,  3100},
        {165,130,32,32,33,22,  5200},
        {175,140,34,34,35,24,  7200},
        {185,150,36,36,37,26, 10500},
        {195,160,38,38,39,28, 14500},
        {205,170,42,41,41,30, 18500},
        {225,180,46,43,44,32, 22500},
        {235,190,50,45,47,35, 27500},
        {245,200,54,48,50,38, 32500},
        {255,210,58,51,53,41, 37500},
        {260,225,60,54,56,44, 45500},
        {270,240,64,56,60,47, 50500},
        {280,250,68,58,64,49, 56500},
        {285,260,72,61,67,52, 64500},
        {295,270,76,64,70,54, 88500},
        {305,285,78,67,74,56,111000},
        {310,295,82,70,77,58,133000},
        {320,310,84,72,80,60,145000},
    }
    G.rows=ROWS
    local TOP=#ROWS
    -- Arche's rows, read from the game itself.
    local HOST={}
    for lv=1,TOP do
        local at=mod.va.arche_growth+0xdc*(lv-1)
        assert(d(at)==50010 and d(at+4)==lv,'unexpected growth table')
        HOST[lv]={}
        for k=1,7 do HOST[lv][k]=i(at+4+4*k) end
    end
    G.host=HOST

    -- In the member's stat block: six base values, in the order of the rows.
    local BASE={0x58,0x60,0x64,0x68,0x6c,0x70}
    local COMBAT,ADVENTURE,NEXT=0xdc,0xe4,0xf0
    local function level(st) return i(st+COMBAT)+i(st+ADVENTURE) end
    local function read(st)
        local t={}
        for k,at in ipairs(BASE) do t[k]=i(st+at) end
        return t
    end
    local function write(st,t,lv)
        for k,at in ipairs(BASE) do m.write_u32(st+at,t[k]) end
        m.write_u32(st+NEXT,ROWS[lv][7])
    end
    local function show(t) return table.concat(t,' ') end

    -- Private noise, so that the game's own dice never notice.
    local seed=(os.time()*48271)%2147483646+1
    local function rnd() seed=(seed*16807)%2147483647 return seed/2147483647 end
    -- The rule at mh_409150: a quarter of the gap for sure, the rest by chance.
    local function rise(now,goal)
        if now>=goal then return now end
        local gap=goal-now
        local sure=floor(gap/4)
        return now+sure+floor(rnd()*(gap-sure+2))
    end
    G.rise=rise

    -- A member who grew up as Arche: an old save, or one who has just joined. The value
    -- still owed to her row and anything she was given on top of it carry over. Her rows
    -- are told apart by the EXP to the next level. At 4 and 5 both ask for the same, but
    -- there Arche has less than half of Louise's MP.
    local function foreign(st,lv)
        local need=i(st+NEXT)
        if need==ROWS[lv][7] then return need==HOST[lv][7] and i(st+BASE[2])<(HOST[lv][2]+ROWS[lv][2])/2 end
        return need==HOST[lv][7] or nil
    end
    -- `full`: what her equipment adds to the greatest HP and MP.
    local function refill(st,cur,base,bonus,old)
        local now=i(st+cur)
        local extra=i(st+bonus[1])+i(st+bonus[2])
        local top=i(st+base)+extra
        if now<=0 then return end
        if now>=old+extra then now=top else now=now+max(0,top-old-extra) end
        m.write_u32(st+cur,max(1,min(top,now)))
    end
    local function convert(st,lv)
        if lv<1 or lv>TOP or not foreign(st,lv) then return false end
        local was,t=read(st),{}
        for k=1,6 do t[k]=max(ROWS[1][k],ROWS[lv][k]+was[k]-HOST[lv][k]) end
        write(st,t,lv)
        refill(st,0x54,0x58,{0x84,0x9c},was[1])
        refill(st,0x5c,0x60,{0x88,0xa0},was[2])
        G.stats.converted=(G.stats.converted or 0)+1
        mod.log('Growth taken over, level',lv,'was',show(was),'now',show(t))
        return true
    end
    local function climb(st,was,from,to)
        local t={}
        for k=1,6 do
            t[k]=was[k]
            for lv=from+1,min(TOP,to) do t[k]=rise(t[k],ROWS[lv][k]) end
        end
        write(st,t,min(TOP,to))
        G.stats.raised=(G.stats.raised or 0)+1
        mod.log('Growth level',from,'->',to,'was',show(was),'now',show(t))
    end

    -- mh_409150 lifts one member to a row. Both callers have counted the level already.
    assert(mod.hook.typed(mod.va.mh_409150,'int __thiscall(uint32_t,uint32_t)',{
        pre=function(ctx)
            local slot,row=ctx.args[1],ctx.args[2]
            if d(slot+0xa10)~=louise or d(slot+4)~=50010 or d(row)~=50010 then return end
            local st,lv=slot+0xa30,i(row+4)
            if lv<2 or lv>TOP then return end
            convert(st,lv-1)
            ctx.was,ctx.lv=read(st),lv
        end,
        post=function(ctx)
            if ctx.was then climb(ctx.args[1]+0xa30,ctx.was,ctx.lv-1,ctx.lv) end
        end
    }))
    -- The story lifts everybody to a level of its own, on loading too. Not her: she grows by
    -- fighting only. tm_41d780 lifts one member.
    assert(mod.hook.typed(mod.va.tm_41d780,'int __thiscall(uint32_t,int,int,int)',{pre=function(ctx)
        if d(ctx.args[1]+0xa10)==louise then ctx.blocked,ctx.ret=true,0 end
    end}))
    -- room_party_level walks the whole party (+0x9e4: 1 along, 2 away) and passes over a 0.
    assert(mod.hook.typed(mod.va.room_party_level,'int __thiscall(uint32_t,int)',{
        pre=function(ctx)
            for n=0,7 do
                local p=d(ctx.args[1]+0x4030+4*n)
                if p~=0 and d(p+0xa10)==louise and d(p+0x9e4)~=0 then
                    ctx.slot,ctx.place=p,d(p+0x9e4)
                    m.write_u32(p+0x9e4,0)
                    return
                end
            end
        end,
        post=function(ctx) if ctx.slot then m.write_u32(ctx.slot+0x9e4,ctx.place) end end
    }))
    -- Up to `total` at once, `adv` of it as adventurer levels. For saves from before preview.48.
    function G.lift(slot,adv,total)
        local st=slot+0xa30
        local lv=level(st)
        convert(st,lv)
        local was=read(st)
        climb(st,was,lv,total)
        m.write_u32(st+ADVENTURE,adv)
        m.write_u32(st+COMBAT,total-adv)
        m.write_u32(st+0xec,0)
        refill(st,0x54,0x58,{0x84,0x9c},was[1])
        refill(st,0x5c,0x60,{0x88,0xa0},was[2])
    end

    -- Called for the live member on every frame. Returns her level.
    function G.frame(slot)
        local st=slot+0xa30
        local lv=level(st)
        convert(st,lv)
        -- The level-up window lists what is new between its two copies. Those are Arche's
        -- arts, which Louise never uses, so the second copy keeps the count of the first.
        if d(slot+8)==1 then
            local n=m.read_u16(slot+0xc+0x148)
            if m.read_u16(slot+0x4f8+0x148)>n then m.write_u16(slot+0x4f8+0x148,n) end
        end
        return max(1,min(TOP,lv))
    end
    mod.log('Growth ready',TOP,'levels')
    return G
end
