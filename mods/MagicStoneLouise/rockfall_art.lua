-- The boulders of 岩石落 and 岩石落Ⅱ. rockfall.bin holds every rock, crystal and puff
-- as painted pixel by pixel, plus what stands where on every tick: level one on the
-- ground and in midair, then level two (src/export_crag.py). LouiseCrag.dll, the same
-- library as LouisePeak.dll under a name of its own, paints them into the scene.
return function(mod)
    local ffi=require('ffi')
    local floor=math.floor
    -- LouiseStoneCue and the library's functions are declared by quake_art and peaks_art.
    local file=assert(io.open(mod.dir..'rockfall.bin','rb'))
    local data=file:read('*a')
    file:close()
    assert(data:sub(1,4)=='QKE1' and ffi.sizeof('LouiseStoneCue')==10,'Louise: mismatched rockfall.bin')
    local px=ffi.cast('const uint8_t*',data)
    local function n32(at) return ffi.cast('const int32_t*',px+at)[0] end
    local at=12+768+512+n32(4)*12+n32(8)
    local all=n32(at)
    local first=ffi.cast('const int32_t*',px+at+4)
    local cues=ffi.cast('const LouiseStoneCue*',px+at+4+4*(all+1))
    local tail=at+4+4*(all+1)+10*first[all]
    assert(tail+20==#data,'Louise: truncated rockfall.bin')
    local start={} for k=0,4 do start[k]=n32(tail+4*k) end
    assert(start[4]==all)

    -- The falling rocks: height of the middle on impact, tick it appears, ticks it falls.
    local ROCKS={{[4]={54,0,23}},{[4]={38,0,23},[5]={56,17,30}}}
    local lib=ffi.load(mod.dir..'LouiseCrag.dll')
    local LIMIT=2048
    local ops=ffi.new('LouisePeakOp[?]',LIMIT)
    local flush
    local A={data=data}
    function A.length(level) return start[2*level-1]-start[2*level-2] end
    function A.attach(chain)
        assert(lib.peak_open(px,#data,chain.next)>0,'Louise: unreadable rockfall.bin')
        chain.next=lib.peak_entry()
        chain.add('crag',chain.next,1.8)
        flush=chain
        mod.log('Rockfall art ready',n32(4),all)
    end
    -- kind 0 is rooted in the floor, 1 is in the air, 2 is dust, 3 belongs to the spot
    -- that was hit, 4 and 5 are the first and the second rock on their way down.
    local function put(q,n)
        local track=2*q.rank-2+(q.grounded and 0 or 1)
        local t=start[track]+q.t
        if t>=start[track+1] then return n end
        local falling=ROCKS[q.rank]
        local drop={}
        for kind,r in pairs(falling) do
            local k=(q.t-r[2])/r[3]
            drop[kind]=-r[1]-floor(q.height*(1-k*k)+.5)
        end
        local fore,back=q.fore,q.back
        -- The boulder itself is cut off by the nearer wall.
        local side
        if fore and (fore.wall or back.wall) then side=(not back.wall or fore.wall and fore.reach<=back.reach) and fore or back end
        for k=first[t],first[t+1]-1 do
            local c=cues[k]
            local kind=c.kind
            local y,s=q.py,side
            if kind>=4 then y=y+drop[kind]
            elseif kind<3 and fore then
                local far=c.anchor
                s=far<0 and back or fore
                if far<0 then far=-far end
                if far<=s.reach then y=s.y[far]
                elseif kind==1 and not s.wall and c.y<-3 and far<=s.reach+40 then y=s.y[s.reach]
                else y=nil end
            end
            if y and n<LIMIT then
                local o=ops[n]
                n=n+1
                o.frame,o.x,o.y,o.stage=c.frame,q.px+c.x,y+c.y,c.stage
                o.bottom=not fore and 1000000 or (kind>=3 and q.py or y)+1
                local w=s and s.wall
                if w then o.wall,o.crest,o.dir=w.x,w.crest,s==fore and 1 or -1 else o.dir=0 end
            end
        end
        return n
    end
    function A.show(list,split)
        if not flush.route('crag',true) then return false end
        local n=0
        for _,q in ipairs(list) do n=put(q,n) end
        A.count=n
        lib.peak_set(1,split,ops,n)
        return true
    end
    function A.hide()
        lib.peak_set(0,1,ops,0)
        return flush.route('crag',false)
    end
    function A.stats()
        local s=lib.peak_stats()
        return {frames=s[0],missed=s[1],shared=s[2],us=s[3],worst=s[4],mean=s[0]>0 and s[5]*10/s[0] or 0,depth=s[6],ops=A.count or 0}
    end
    A.reset=lib.peak_reset
    A.ops=ops
    return A
end
