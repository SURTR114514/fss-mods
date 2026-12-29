-- Everything 有顶天变 shows. Swords, shards, dust and sparks were painted pixel
-- by pixel (uchoten.bin). LouiseSky.dll puts them between the scenery and the
-- characters and gives the scenery, never the characters, the scarlet light.
return function(mod)
    local ffi=require('ffi')
    local m=mod.mem
    local floor,min,max,abs,sin,cos,sqrt,rad=math.floor,math.min,math.max,math.abs,math.sin,math.cos,math.sqrt,math.rad
    ffi.cdef[[
    typedef struct {int type,frame,x,y,top,bottom,stage,fade,seed,color,w,h;} LouiseSkyOp;
    typedef struct {int on,t,open,close,cx,cy,split,rain;} LouiseSkyState;
    int sky_open(const uint8_t*,int,uint32_t);
    void sky_set(const LouiseSkyState*,const LouiseSkyOp*,int);
    uint32_t sky_entry(void);
    const int* sky_stats(void);
    void sky_reset(void);
    ]]
    local file=assert(io.open(mod.dir..'uchoten.bin','rb'))
    local data=file:read('*a')
    file:close()
    local F=assert(loadfile(mod.dir..'uchoten_frames.lua'))()
    local lib=ffi.load(mod.dir..'LouiseSky.dll')
    local flush=assert(loadfile(mod.dir..'flush.lua'))()(mod)
    local frames=lib.sky_open(ffi.cast('const uint8_t*',data),#data,flush.next)
    assert(frames>0,'Louise: mismatched uchoten.bin')
    local A={frames=F,data=data} -- the library reads this string while the game runs

    flush.add('sky',lib.sky_entry(),2)
    local function route(want) return flush.route('sky',want) end

    local HI={0x3a0f22,0x6e1626,0xa82420,0xdc4a1e,0xf8842a,0xffbe4a,0xffe891,0xfffbe0}
    local GRIT={0x704e47,0x936e54,0xae835e,0xc69c70,0xdbb582,0xecc990,0x503344,0x71505a,0x93655d,0xb78161}
    local LIMIT=4000
    local ops=ffi.new('LouiseSkyOp[?]',LIMIT)
    local state=ffi.new('LouiseSkyState')
    local n=0
    local function h(a,b) local v=sin(a*12.9898+b*78.233+4.137)*43758.5453 return v-floor(v) end
    local function round(x) return floor(x+.5) end
    local function sprite(stage,frame,x,y,top,bottom,fade,seed)
        if n>=LIMIT then return end
        local o=ops[n]
        n=n+1
        o.type,o.stage,o.frame,o.x,o.y=0,stage,frame,round(x),round(y)
        o.top,o.bottom,o.fade,o.seed=top or -100000,bottom or 100000,fade or 0,seed or 0
    end
    local function rect(stage,color,x,y,w,hh,top,bottom)
        if n>=LIMIT then return end
        local o=ops[n]
        n=n+1
        o.type,o.stage,o.color,o.x,o.y,o.w,o.h=1,stage,color,round(x),round(y),w or 1,hh or 1
        o.top,o.bottom=top or -100000,bottom or 100000
    end

    local function grit(s,e,b)
        local count,up,life=floor(9*b)+3,1.9*b+.5,24
        for k=1,count do
            local key=s.seed+k*7.31
            local a=e-h(key,0)*6
            if a>=0 and a<=life*(.6+.5*h(key,1)) then
                local x0=(h(key,2)*2-1)*6*b
                local x=x0+((h(key,3)-.5)*2.6+x0/(12*b+1)*1.8)*a
                local y=min(-1,-1-up*(.45+.75*h(key,4))*a+.115*a*a)
                if s.L>60 and k%3==0 then sprite(2,F.chips[1+floor(h(key,5)*12)],s.x+x,s.y+min(y,-2),nil,s.y+1)
                else rect(2,GRIT[1+floor(h(key,7)*10)],s.x+x,s.y+y,h(key,8)>.55 and 2 or 1,1) end
            end
        end
    end
    -- One sword: falls, stands in the ground, lights up, comes apart hilt first.
    -- s.t is the landing tick. The same motions as the approved animation.
    local function draw(s,t)
        local e=t-s.t
        local a=rad(s.deg)
        local ux,uy,L=sin(a),cos(a),s.L
        local tip=s.y+L*.13
        local top=s.top
        if e<0 then
            local dist=-e*s.v
            local x,y=s.x-ux*dist,tip-uy*dist
            for k=0,8 do
                local key=s.seed+k
                local q=L*1.12+(k*9+(t*5+h(key,1)*40)%14)
                local o=(h(key,2)-.5)*s.hw*2.6
                for j=0,floor(2+4*h(key,3)*(1-k/11))-1 do
                    rect(1,HI[k<3 and 6 or k<6 and 5 or 4],x-ux*(q+j)+uy*o,y-uy*(q+j)-ux*o,1,1,top)
                end
            end
            sprite(1,s.f+floor(t/8)%3,x,y,top,s.y+3)
            if dist<95 and not s.pit then
                local w=floor(3+dist/11)
                rect(2,HI[5],s.x-w,s.y,3) rect(2,HI[5],s.x+w-2,s.y,3) rect(2,HI[6],s.x-1,s.y,3)
            end
            return
        end
        local st=s.stay
        local b=F.big[s.size]
        if e<st+5 then
            local wob=e<12 and ({2,-2,1,-1,1,0})[floor(e/2)+1] or 0
            local glow=(e<3 or (e>st-6 and e<=st+1)) and 3 or e>st+1 and 4 or floor(t/12)%3
            sprite(1,s.f+glow,s.x+wob*.5,tip,top,s.y+2)
        end
        if e<3 then sprite(2,F.stars[s.size][e+1],s.x,s.y) end
        for k,side in ipairs({-1,1,-.4,.7}) do
            local g=(e-k)/(12+3*k)
            if g>=0 and g<1 then
                sprite(2,F.puffs[s.size][(floor(s.seed)+k)%3+1][min(10,floor(g*10)+1)],s.x+side*(3+15*b*g^.6),s.y+1)
            end
        end
        if e<34 then grit(s,e,b) end
        local f=e-st-5
        if f<0 then return end
        for k,p in ipairs(s.parts) do
            local key=s.seed+k*3.7
            local ff=max(0,f-(p[4]*5+h(key,0)*2))
            local vx,vy=(h(key,1)-.5)*1.7+ux*.3,-.2-1.3*h(key,2)
            local y=L*.13+p[3]+vy*ff+.13*ff*ff
            if y<-2 and ff<30 then
                sprite(1,p[1],s.x+p[2]+vx*ff,s.y+y,top,s.y+1,ff<9 and 0 or (ff-9)*45,k*17)
            elseif p[3]+L*.13<-3 then
                local hit=(-vy+sqrt(vy*vy+.52*max(0,-2-L*.13-p[3])))/.26
                local late=ff-hit
                if late>=0 and late<16+12*h(key,3) then
                    for j=0,1 do
                        sprite(1,F.chips[late<13 and 1+floor(h(key,4+j)*4) or 1],s.x+p[2]+vx*hit+(h(key,6+j)-.5)*1.8*min(late,12),
                            s.y-2-max(0,(1+h(key,8+j))*late-.1*late*late),nil,s.y+1)
                    end
                end
            end
            for j=0,1 do                             -- embers drift up
                local q=ff-j*3
                if q>0 and q<20+14*h(key,10+j) then
                    rect(1,HI[q<7 and 6 or q<15 and 5 or 4],s.x+p[2]+(h(key,12+j)-.5)*14+sin(q*.2+j)*2,s.y+p[3]-q*(.45+.5*h(key,14+j)),1,1,top)
                end
            end
        end
    end
    A.gone=60                                        -- ticks from breaking to nothing left

    function A.show(q,swords)
        if not route(true) then return false end
        n=0
        if q.t<44 then
            local o=ops[0]
            n=1
            o.type,o.stage,o.frame,o.x,o.y,o.top=2,1,q.t,q.x,q.y,q.roof
        end
        for _,s in ipairs(swords) do draw(s,q.t) end
        state.on,state.t,state.open,state.close=1,q.t,q.open,q.close or -1
        state.cx,state.cy,state.split,state.rain=q.x,q.y-210,q.split,q.rain
        lib.sky_set(state,ops,n)
        return true
    end
    function A.hide()
        state.on=0
        lib.sky_set(state,ops,0)
        return route(false)
    end
    function A.stats()
        local s=lib.sky_stats()
        return {frames=s[0],missed=s[1],runs=s[2],us=s[3],worst=s[4],mean=s[0]>0 and s[5]*10/s[0] or 0,depth=s[6],width=s[7],ops=n}
    end
    A.reset=lib.sky_reset
    mod.log('Uchoten art ready',frames)
    return A
end
