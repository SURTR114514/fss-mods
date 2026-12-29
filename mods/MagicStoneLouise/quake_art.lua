-- The broken ground of 土崩瓦解. quake.bin holds every rock, stone and puff as
-- painted pixel by pixel, plus what stands where on every tick (src/export_art.py).
-- Here each piece is only put on the real floor; LouiseStone.dll paints it.
return function(mod)
    local ffi=require('ffi')
    local abs=math.abs
    ffi.cdef[[
    typedef struct {int frame,x,y,bottom,stage;} LouiseStoneOp;
    typedef struct {uint16_t frame;int16_t x,y,anchor;uint8_t stage,kind;} LouiseStoneCue;
    int stone_open(const uint8_t*,int,uint32_t);
    void stone_set(int,int,const LouiseStoneOp*,int);
    uint32_t stone_entry(void);
    const int* stone_stats(void);
    void stone_reset(void);
    ]]
    local file=assert(io.open(mod.dir..'quake.bin','rb'))
    local data=file:read('*a')
    file:close()
    assert(data:sub(1,4)=='QKE1' and ffi.sizeof('LouiseStoneCue')==10,'Louise: mismatched quake.bin')
    local px=ffi.cast('const uint8_t*',data)
    local function n32(at) return ffi.cast('const int32_t*',px+at)[0] end
    local at=12+768+512+n32(4)*12+n32(8)
    local ticks=n32(at)
    local first=ffi.cast('const int32_t*',px+at+4)
    local cues=ffi.cast('const LouiseStoneCue*',px+at+4+4*(ticks+1))
    assert(at+4+4*(ticks+1)+10*first[ticks]==#data,'Louise: truncated quake.bin')

    local lib=ffi.load(mod.dir..'LouiseStone.dll')
    local LIMIT=2048
    local ops=ffi.new('LouiseStoneOp[?]',LIMIT)
    local flush
    local A={data=data,ticks=ticks} -- the library reads this string while the game runs
    -- Between 折射, which it draws through, and 有顶天变, which draws through it.
    function A.attach(chain)
        assert(lib.stone_open(px,#data,chain.next)>0,'Louise: unreadable quake.bin')
        chain.next=lib.stone_entry()
        chain.add('stone',chain.next,1.5)
        flush=chain
        mod.log('Quake art ready',n32(4),ticks)
    end
    -- kind 0 is rooted in the floor, 1 is in the air, 2 is dust, 3 a crack.
    local function put(q,n)
        for k=first[q.t],first[q.t+1]-1 do
            local c=cues[k]
            local far,kind=abs(c.anchor),c.kind
            local side=c.anchor<0 and q.left or q.right
            local reach,y=side.reach,nil
            if far+(kind==0 and 8 or 0)<=reach then y=side.y[far]
            elseif kind==1 and not side.wall and c.y<-3 then y=side.y[reach] end
            if y and n<LIMIT then
                local o=ops[n]
                n=n+1
                o.frame,o.x,o.y,o.stage=c.frame,q.x+c.x,y+c.y,c.stage
                o.bottom=y+(kind==3 and 5 or 1)
            end
        end
        return n
    end
    function A.show(list,split)
        if not flush.route('stone',true) then return false end
        local n=0
        for _,q in ipairs(list) do if q.t>=0 and q.t<ticks then n=put(q,n) end end
        A.count=n
        lib.stone_set(1,split,ops,n)
        return true
    end
    function A.hide()
        lib.stone_set(0,1,ops,0)
        return flush.route('stone',false)
    end
    function A.stats()
        local s=lib.stone_stats()
        return {frames=s[0],missed=s[1],shared=s[2],us=s[3],worst=s[4],mean=s[0]>0 and s[5]*10/s[0] or 0,depth=s[6],ops=A.count or 0}
    end
    A.reset=lib.stone_reset
    A.ops=ops
    return A
end
