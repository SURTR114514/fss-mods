-- Stone sounds. The fall reuses 岩石落's own impact; the rest is synthesised.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor,min=math.sin,math.exp,math.pi,math.floor,math.min
    local rate=22050
    local clips={}
    local seed=23
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    -- grain: low-passed noise {level, cutoff 0..1, decay}, knocks: {start, Hz, level, decay}
    local function render(length,grain,knocks,level,swell)
        local n=floor(length*rate)
        local out={}
        local lo,lo2=0,0
        for k=1,n do
            local t=k/rate
            lo=lo+(noise()-lo)*grain[2]
            lo2=lo2+(lo-lo2)*grain[2]
            local e=swell and min(1,t/swell) or 1
            -- Rock grinds unevenly.
            out[k]=lo2*grain[1]*e*exp(-grain[3]*t)*(swell and .7+.3*sin(2*pi*13*t+2*sin(9*t)) or 1)
        end
        for _,q in ipairs(knocks) do
            local at=floor(q[1]*rate)
            for k=at+1,n do
                local t=(k-at)/rate
                local e=exp(-q[4]*t)
                if e<.002 then break end
                out[k]=out[k]+sin(2*pi*q[2]*t*(1-.12*min(1,t*8)))*q[3]*e*min(1,t/.0015)
            end
        end
        local peak=1e-6
        for k=1,n do peak=math.max(peak,math.abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*min(1,(n-k)/400) end
        return out
    end
    local ok,err=pcall(function()
        local function add(key,voices,...) clips[key]=assert(audio.add(audio.wav(render(...),rate),{voices=voices})) end
        add('rise',2,1.05,{6,.10,2.4},{{0,62,.5,9},{.16,54,.6,8},{.30,48,.7,7},{.44,70,.8,9},{.50,44,.7,6}},.62,.12)
        add('hit',4,.24,{5,.34,26},{{0,118,1,26},{.004,196,.4,40}},.46)
        add('crack',2,.42,{6,.55,18},{{0,150,.7,24},{.07,205,.5,30},{.13,130,.6,22}},.50)
        add('absorb',3,.75,{.3,.5,20},{{0,740,.7,9},{.05,1109,.7,8},{.11,1480,.6,8},{.18,2217,.4,9}},.34)
        add('deny',1,.18,{1,.2,30},{{0,196,1,26},{.06,165,.9,28}},.32)
        local f=assert(io.open(mod.dir..'crag.sfx','rb'))
        local b=f:read('*a')
        f:close()
        local function size(k) local p,q,r,s=b:byte(k,k+3) return p+256*(q+256*(r+256*s)) end
        assert(b:sub(1,4)=='SFX1','incompatible crag.sfx')
        clips.shatter=assert(audio.add(b:sub(13+size(5)),{voices=2}))
    end)
    mod.log(ok and 'Barrier audio ready' or 'Barrier audio unavailable',err)
    return function(key)
        if not ok then return end
        local good,problem=pcall(audio.play,clips[key],key=='shatter' and -300 or -200)
        if not good then ok=false mod.log('Barrier playback unavailable',problem) end
    end
end
