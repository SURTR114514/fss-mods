-- Short glass chimes, synthesised here at start-up. No sample is shipped.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor=math.sin,math.exp,math.pi,math.floor
    local rate=22050
    local clips={}
    -- Deterministic noise, independent of the game's own generator.
    local seed=7
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    -- Each strike: start s, pitch Hz, level, decay per second.
    local ratio={{1,1},{2.76,.45},{5.40,.2}}
    local function render(length,strikes,hiss,level)
        local n=floor(length*rate)
        local out={}
        for k=1,n do out[k]=0 end
        for _,q in ipairs(strikes) do
            local at=floor(q[1]*rate)
            for _,r in ipairs(ratio) do
                local f=q[2]*r[1]
                if f<rate*.45 then
                    for k=at+1,n do
                        local t=(k-at)/rate
                        local e=exp(-q[4]*(.6+.4*r[1])*t)
                        if e<.001 then break end
                        out[k]=out[k]+sin(2*pi*f*t)*q[3]*r[2]*e*(t<.002 and t/.002 or 1)
                    end
                end
            end
        end
        if hiss then
            local last=0
            for k=1,n do
                local v=noise()
                out[k]=out[k]+(v-last)*hiss[1]*exp(-hiss[2]*k/rate)
                last=v
            end
        end
        local peak=0
        for k=1,n do peak=math.max(peak,math.abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*math.min(1,(n-k)/200) end
        return out
    end
    local ok,err=pcall(function()
        local function add(key,...) clips[key]=assert(audio.add(audio.wav(render(...),rate),{voices=3})) end
        add('grow',.30,{{0,1976,1,16},{.03,2637,.5,20}},nil,.30)
        add('set',.9,{{0,1568,1,6},{.05,1976,.8,6},{.10,2349,.8,5},{.16,3136,.6,5}},nil,.38)
        add('crack',.22,{{0,3300,.6,40},{.05,2700,.5,45}},{.8,45},.34)
        local fall={}
        for k=0,13 do fall[k+1]={.012*k*k*.32+.01*k,1500+(k*797)%2900,.9-.04*k,14+k%4*3} end
        add('shatter',1.1,fall,{1.1,13},.52)
        add('deny',.16,{{0,392,1,34},{.05,330,.9,34}},nil,.30)
    end)
    mod.log(ok and 'Glass audio ready' or 'Glass audio unavailable',err)
    return function(key)
        if not ok then return end
        local good,problem=pcall(audio.play,clips[key],-200)
        if not good then ok=false mod.log('Glass playback unavailable',problem) end
    end
end
