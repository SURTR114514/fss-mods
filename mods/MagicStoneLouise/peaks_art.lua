-- The stone columns of 叠峰. peaks.bin holds every column, stone and puff as painted
-- pixel by pixel, plus what stands where on every tick, once for each direction
-- (src/export_art.py). Here each piece is put on the real floor; LouisePeak.dll paints it.
return function(mod,level)
    local bin=level==2 and 'peaks2.bin' or 'peaks.bin'
    local name=level==2 and 'peak2' or 'peak'
    local ffi=require('ffi')
    -- LouiseStoneCue is declared by quake_art.lua, which loads first.
    -- Each level has a library of its own, the same file under two names.
    if not package.loaded.louisePeakTypes then package.loaded.louisePeakTypes=true ffi.cdef[[
    typedef struct {int frame,x,y,bottom,stage,wall,crest,dir;} LouisePeakOp;
    int peak_open(const uint8_t*,int,uint32_t);
    void peak_set(int,int,const LouisePeakOp*,int);
    uint32_t peak_entry(void);
    const int* peak_stats(void);
    void peak_reset(void);
    ]] end
    local file=assert(io.open(mod.dir..bin,'rb'))
    local data=file:read('*a')
    file:close()
    assert(data:sub(1,4)=='QKE1' and ffi.sizeof('LouiseStoneCue')==10,'Louise: mismatched '..bin)
    local px=ffi.cast('const uint8_t*',data)
    local function n32(at) return ffi.cast('const int32_t*',px+at)[0] end
    local at=12+768+512+n32(4)*12+n32(8)
    local both=n32(at)
    local ticks=both/2        -- the first half faces right, the second left
    local first=ffi.cast('const int32_t*',px+at+4)
    local cues=ffi.cast('const LouiseStoneCue*',px+at+4+4*(both+1))
    assert(both%2==0 and at+4+4*(both+1)+10*first[both]==#data,'Louise: truncated '..bin)

    local lib=ffi.load(mod.dir..(level==2 and 'LouisePeak2.dll' or 'LouisePeak.dll'))
    local LIMIT=2048
    local ops=ffi.new('LouisePeakOp[?]',LIMIT)
    local flush
    local A={data=data,ticks=ticks} -- the library reads this string while the game runs
    -- Just in front of 土崩瓦解 in the chain.
    function A.attach(chain)
        assert(lib.peak_open(px,#data,chain.next)>0,'Louise: unreadable '..bin)
        chain.next=lib.peak_entry()
        chain.add(name,chain.next,level==2 and 1.7 or 1.6)
        flush=chain
        mod.log(level==2 and 'Peaks II art ready' or 'Peaks art ready',n32(4),ticks)
    end
    -- kind 0 is rooted in the floor, 1 is in the air, 2 is dust, 3 broken turf.
    local function put(q,n)
        local dir,at=q.dir,q.dir==1 and q.t or q.t+ticks
        for k=first[at],first[at+1]-1 do
            local c=cues[k]
            local kind,far=c.kind,c.anchor*dir-q.shift
            local side=q.fore
            if far<0 then side,far=q.back,-far end
            local y
            if far+(kind==0 and 8 or 0)<=side.reach then y=side.y[far]
            elseif kind==1 and not side.wall and c.y<-3 and far<=side.reach+40 then y=side.y[side.reach] end
            if y and n<LIMIT then
                local o=ops[n]
                n=n+1
                o.frame,o.x,o.y,o.stage=c.frame,q.x+c.x-dir*q.shift,y+c.y,c.stage
                o.bottom=y+(kind==3 and 5 or 1)
                local w=q.fore.wall
                if w then o.wall,o.crest,o.dir=w.x,w.crest,dir else o.dir=0 end
            end
        end
        return n
    end
    function A.show(list,split)
        if not flush.route(name,true) then return false end
        local n=0
        for _,q in ipairs(list) do if q.t>=0 and q.t<ticks then n=put(q,n) end end
        A.count=n
        lib.peak_set(1,split,ops,n)
        return true
    end
    function A.hide()
        lib.peak_set(0,1,ops,0)
        return flush.route(name,false)
    end
    function A.stats()
        local s=lib.peak_stats()
        return {frames=s[0],missed=s[1],shared=s[2],us=s[3],worst=s[4],mean=s[0]>0 and s[5]*10/s[0] or 0,depth=s[6],ops=A.count or 0}
    end
    A.reset=lib.peak_reset
    A.ops=ops
    return A
end
