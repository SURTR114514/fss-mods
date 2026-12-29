-- LUO_bossbar 0.2.1-preview.1: every main-story boss has an HP bar of its own.
-- bossbar.bin holds the twelve bars, painted pixel by pixel (src/export.py): the
-- empty bar, and the slot rows once full and once in the colour of lost HP.
-- This mod only reads the game. It writes nothing to it.
local ffi=require('ffi')
local m,game=mod.mem,mod.game
local d,i,u=m.read_u32,m.read_i32,m.read_u16
local build=d(m.base()+d(m.base()+0x3c)+8)
if build~=0x6b21e77b and build~=0x6b21e796 then mod.log('LUO_bossbar requires SE 2.0002j/e') return end
local floor,min,max=math.floor,math.min,math.max

-- Settings --------------------------------------------------------------------
local T={
    -- Where the slot itself goes, the same for every boss; the art hangs around it and
    -- may leave the screen at the top. In game pixels: a 16:9 view is 854 x 480.
    middle=486,           -- x of the middle of the slot (where the numbers are); smaller = further left
    top=47,               -- y of the upper edge of the slot; smaller = higher. The skill icons end at 34
    topNarrow=88,         -- the same in a 4:3 view, where the icons reach over the boss's head
    fadeIn=.35,fadeOut=.45,
    rise=.8,              -- seconds the bar takes to fill when the boss appears
    hold=.45,             -- seconds the lost part stays before it drains
    after=.7,             -- seconds an empty bar stays after the boss falls
}
-- Character code -> bar. Special Edition numbers, 2.0002j and 2.0002e.
local BOSS={
    [100171]='skeleton', [100175]='merkid',   [59993]='stella',   [100176]='mage',
    [100177]='kobold',   [100178]='ogre',     [100184]='scorpion',[100183]='mushroom',
    [100191]='ghost',    [100185]='wyvern',   [100173]='sergeants',[100180]='selene',
}

-- Art -------------------------------------------------------------------------
local file=assert(io.open(mod.dir..'bossbar.bin','rb'))
local data=file:read('*a')
file:close()
assert(data:sub(1,4)=='LBB1','LUO_bossbar: mismatched bossbar.bin')
local at=5
local function n8() at=at+1 return data:byte(at-1) end
local function n16() local v=n8() v=v+256*n8() return v<32768 and v or v-65536 end
local W,H,TOP,ROWS=n16(),n16(),n16(),n16()
local glyph={}
for _=1,n8() do
    local ch,w,h=string.char(n8()),n8(),n8()
    local g={w=w,h=h}
    for r=1,8 do g[r]=n8() end
    glyph[ch]=g
end
local bytes=ffi.cast('const uint8_t*',data)
local bars={}
for _=1,n8() do
    local n=n8()
    local b={name=data:sub(at,at+n-1),seg={},data=data} -- the pointers below lead into data: keep it alive
    at=at+n
    for k=1,n8() do local a0,a1=n16(),n16() b.seg[k]={a0=a0,a1=a1,back=n8()==1} end
    b.base=bytes+at-1 at=at+W*H*4
    b.full=bytes+at-1 at=at+W*ROWS*4
    b.lost=bytes+at-1 at=at+W*ROWS*4
    bars[b.name]=b
end
assert(at==#data+1,'LUO_bossbar: truncated bossbar.bin')
for code,name in pairs(BOSS) do assert(bars[name],code) end

local canvas=mod.image.new(W,H)
local px=ffi.cast('uint32_t*',canvas.px)
local INK,PALE,WHITE=0xff20222c,0xffe2e2e2,0xffffffff
local MID=206               -- the middle of the slot inside the picture
local BIT={1,2,4,8,16,32,64,128}
local function write(s,x,y)
    local w=0
    for c in s:gmatch('.') do w=w+(c==' ' and 5 or 6) end
    x=x-floor(w/2)
    for pass=1,2 do
        local X=x
        for c in s:gmatch('.') do
            local g=glyph[c]
            if g then
                for r=1,g.h do for k=1,g.w do if floor(g[r]/BIT[k])%2==1 then
                    local p=(y+r-1)*W+X+k-1
                    if pass==2 then px[p]=r<=5 and WHITE or PALE
                    else for a=-1,1 do for b=-1,1 do px[p+a*W+b]=INK end end end
                end end end
            end
            X=X+(c==' ' and 5 or 6)
        end
    end
end
-- Two pixels at least while the boss lives, so the last HP can be seen.
local function width(s,f) return f>0 and max(2,floor((s.a1-s.a0)*min(1,f)+.5)) or 0 end
local shown
local function paint(b,S)
    local key={b.name}
    for k,s in ipairs(b.seg) do
        local q=S.unit[k]
        key[#key+1]=q and width(s,q.fill)..':'..width(s,max(q.fill,q.lost))..':'..q.hp..':'..q.cap or '-'
    end
    key=table.concat(key,' ')
    if key==shown then return end
    if not shown or shown:match('^%S+')~=b.name then ffi.copy(px,b.base,W*H*4)
    else ffi.copy(px+TOP*W,b.base+TOP*W*4,ROWS*W*4) end
    shown=key
    local full,lost=ffi.cast('const uint32_t*',b.full),ffi.cast('const uint32_t*',b.lost)
    for k,s in ipairs(b.seg) do
        local q=S.unit[k]
        if q then
            local n,l=width(s,q.fill),width(s,max(q.fill,q.lost))
            local from,to=#b.seg>1 and (s.back and floor(W/2) or 0) or 0,#b.seg>1 and not s.back and floor(W/2) or W
            for r=0,ROWS-1 do
                local lean=(ROWS-1-r)*.45
                local row,out=r*W,(TOP+r)*W
                for x=from,to-1 do
                    -- how far x is into the bar, from the end the HP starts at
                    local e=s.back and s.a1+lean-1-x or x-s.a0-lean
                    if n>0 and e<n then px[out+x]=full[row+x]
                    elseif l>0 and e<l and e>=(n>0 and n or 0) then px[out+x]=lost[row+x] end
                end
            end
        end
    end
    if #b.seg==1 then
        local q=S.unit[1]
        write(q.hp..' / '..q.cap,MID,TOP+1)
    else
        for k,s in ipairs(b.seg) do if S.unit[k] then write(S.unit[k].hp..' / '..S.unit[k].cap,k==1 and 134 or 240,TOP+1) end end
    end
end

-- Game ------------------------------------------------------------------------
-- Current and highest HP as the status panel counts them (base + worn + bonus).
local function health(p)
    local s=d(p+0x760)
    if not s or s==0 then return end
    local hp,cap=i(s+0x54),i(s+0x58)
    if not hp or not cap then return end
    cap=cap+(i(s+0x84) or 0)+(i(s+0x9c) or 0)
    if cap<=0 then return end
    return max(0,hp),max(cap,hp)
end
local function hostile(a,b) return a~=0 and b~=0 and (a~=b or a==3) end
local function living(p,code) return d(p+0x1d0)==1 and d(p+0x1d4)==code end
local S                           -- the fight on screen
local function find(w)
    local list=game.actors.list()
    local lead
    for _,a in ipairs(list or {}) do if a.leader then lead=a end end
    if not lead then return end
    local side=d(lead.ptr+0x1dc)
    local got={}
    for _,a in ipairs(list) do
        local name=BOSS[a.code]
        if name and not a.party and hostile(side,d(a.ptr+0x1dc) or 0) and (health(a.ptr) or 0)>0
            and (not S or S.code==a.code) and (not got[1] or got[1].code==a.code) then got[#got+1]=a end
    end
    if not got[1] then return end
    if not S then
        table.sort(got,function(a,b) return a.x<b.x end)
        S={code=got[1].code,bar=bars[BOSS[got[1].code]],unit={},alpha=0,age=0}
    end
    for _,a in ipairs(got) do
        local known
        for _,q in ipairs(S.unit) do known=known or q.ptr==a.ptr and not q.gone end
        if not known then
            -- A second fight against the same boss takes the place of the first.
            if S.over then S.unit,S.over,S.age={},nil,0 end
            if #S.unit<#S.bar.seg then
                local hp,cap=health(a.ptr)
                S.unit[#S.unit+1]={ptr=a.ptr,hp=hp,cap=cap,fill=0,lost=0,wait=0}
            end
        end
    end
end
-- What stands in the way of a bar: 'hide' at once, 'fade' softly, or nothing.
local function blocked(w)
    local rl=d(w.world+0x1044)
    if not rl or rl==0 or d(rl+0x20)==1 or d(w.world+0x3760)~=0 then return 'hide' end
    if u(rl+0x2c)~=0 or game.map.event() then return 'fade' end
end
local function follow(q,dt,rising)
    local hp,cap
    if not q.gone and living(q.ptr,S.code) then hp,cap=health(q.ptr) end
    if hp then
        if hp<q.hp then q.wait=T.hold end
        q.hp,q.cap=hp,cap
        if hp==0 then q.gone=true end
    elseif not q.gone then q.gone=true q.left=q.hp>0 q.hp=0 q.wait=T.hold end
    local f=q.hp/q.cap
    if rising then q.fill=min(f,q.fill+dt/T.rise) q.lost=q.fill return end
    q.fill=f<q.fill and f or min(f,q.fill+dt*.6)
    q.wait=max(0,q.wait-dt)
    if q.wait==0 and q.lost>q.fill then q.lost=max(q.fill,q.lost-dt*max(.12,3*(q.lost-q.fill))) end
    q.lost=max(q.lost,q.fill)
end
local area,frames,failed=nil,0,0
local ready,drawn=false,false     -- a picture is due / it is already in this frame
local function draw()
    local view=mod.gfx.info().view_w or 640
    -- A 4:3 view has less room on the right, a wider one than 16:9 has the slot in its middle.
    local x=max(min(T.middle,view-W+MID),floor(view/2))-MID
    mod.gfx.image(canvas,x,(view<800 and T.topNarrow or T.top)-TOP,S.alpha<1 and {alpha=floor(255*S.alpha+.5)} or nil)
end
ffi.cdef[[uint32_t GetTickCount(void);]]
local last=ffi.C.GetTickCount()
local function step()
    local done=drawn
    ready,drawn=false,false
    local t=ffi.C.GetTickCount()
    local dt=min(.1,((t-last)%4294967296)/1000)
    last=t
    frames=frames+1
    local w=game.roster.world()
    local here=w and w.room~=0 and game.map.get()
    if not here then S,area=nil,nil return end
    if here.area~=area then S,area=nil,here.area end
    local stop=blocked(w)
    if not stop and frames%6==0 then find(w) end
    if not S or stop=='hide' then return end
    local rising=S.age<T.rise+.1
    local alive,rest=false,true
    if not stop or S.over then
        S.age=S.age+dt
        for _,q in ipairs(S.unit) do
            follow(q,dt,rising)
            alive=alive or not q.gone
            rest=rest and q.lost<=q.fill
        end
        if not alive and not S.over then S.over=0 end
        if S.over and rest then S.over=S.over+dt end
    end
    local want=not stop and not (S.over and S.over>T.after)
    S.alpha=want and min(1,S.alpha+dt/T.fadeIn) or max(0,S.alpha-dt/T.fadeOut)
    if S.alpha==0 then if S.over and not want then S=nil end return end
    paint(S.bar,S)
    ready=true
    -- LUO_console may have put the whole display away.
    local con=package.loaded.luoConsole
    if not done and not (con and con.C.state.nohud) then draw() end
end
mod.on_frame(function()
    if failed>=3 then return end
    local ok,why=pcall(step)
    if not ok then failed=failed+1 S,shown=nil,nil mod.log('Boss bar error',why) end
end)
-- The art reaches up between the skill icons. Drawn just before the game's own row of
-- icons, it stays behind them. When that row is not drawn, step() puts the bar on screen.
-- 2.0002j has no symbol for the skill row. Check the entry and its icon-loop bound.
local geom=mod.sym.va('hud_bar_row_geom')
local ribbon=geom and geom~=0 and geom+0x2e0
local installed,seen
if ribbon and m.read_bytes(ribbon,6)=='\129\236\108\1\0\0'
        and m.read_bytes(ribbon+0x262,8)=='\102\61\10\0\137\68\36\16' then
    installed=mod.hook.typed(ribbon,'int __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int,int,int,int)',{pre=function()
        if not ready or drawn or not S or S.alpha==0 then return end
        local w=game.roster.world()
        if not w or w.room==0 or blocked(w)=='hide' then return end
        draw()
        if not seen then mod.log('drawing behind skill icons') seen=true end
        drawn=true
    end})
end
if not installed then mod.log('LUO_bossbar: using foreground fallback') end
mod.log('LUO_bossbar 0.2.1-preview.1 ready')
