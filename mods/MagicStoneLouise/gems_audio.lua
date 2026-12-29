-- Sounds of 五光十色, synthesised at start-up. No recordings are shipped.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor,min,max=math.sin,math.exp,math.pi,math.floor,math.min,math.max
    local rate=22050
    local clips={}
    local seed=7331
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    local function make(key,length,level,fn)
        local n=floor(length*rate)
        local out,peak={},1e-6
        for k=1,n do out[k]=fn(k/rate) peak=max(peak,math.abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*min(1,(n-k)/300) end
        clips[key]=assert(audio.add(audio.wav(out,rate),{voices=2}))
    end
    local function bell(t,f,fall)
        if t<0 then return 0 end
        return (sin(2*pi*f*t)+.42*sin(2*pi*f*2.01*t)*exp(-4*t)+.22*sin(2*pi*f*3.9*t)*exp(-11*t))*exp(-fall*t)*min(1,t*700)
    end
    local function chip(t,f,fall)
        if t<0 then return 0 end
        return (sin(2*pi*f*t)+.5*sin(2*pi*f*2.76*t)*exp(-3*t)+.25*sin(2*pi*f*5.4*t)*exp(-9*t))*exp(-fall*t)*min(1,t*900)
    end
    -- One step up the scale for every stone: C D E G A C D.
    local notes={1046.5,1174.7,1318.5,1568,1760,2093,2349.3}
    local ok,err=pcall(function()
        make('charge',2.9,.26,function(t)
            local k=min(1,t/2.6)
            return (sin(2*pi*(262*t+18*t*t))*.4*k+sin(2*pi*(393*t+27*t*t))*.25*k*(.6+.4*sin(2*pi*5*t))+noise()*.05*(1-k))*min(1,t/.35)*min(1,(2.9-t)/.4)
        end)
        for k,f in ipairs(notes) do
            make('gem'..k,.75,.40,function(t) return bell(t,f,6)+.35*bell(t-.05,f*1.5,8)+noise()*.05*exp(-70*t) end)
        end
        -- They come down off the seal and start to circle.
        make('cast',1.3,.50,function(t)
            local v=noise()*.20*exp(-7*t)*min(1,t*14)
            for k,f in ipairs(notes) do v=v+.4*bell(t-.05*k,f,5.5) end
            return v
        end)
        local function shards(length,count,low)
            local s={}
            for k=1,count do s[k]={(k-1)*length/count*.7+.01*(noise()+1),low*(1+.55*(noise()+1)),18+14*(noise()+1)} end
            return function(t)
                local v=0
                for _,q in ipairs(s) do v=v+.5*chip(t-q[1],q[2],q[3]) end
                return v
            end
        end
        -- The blow stops dead on the stone, then the stone gives way.
        local falling=shards(.45,8,2100)
        make('break',.6,.62,function(t)
            return .9*sin(2*pi*(190*t-120*t*t))*exp(-22*t)+noise()*.55*exp(-48*t)+falling(t-.02)
        end)
        local all=shards(.7,14,1500)
        make('cancel',.85,.42,function(t) return noise()*.3*exp(-40*t)+all(t) end)
        make('deny',.18,.32,function(t) return bell(t,392,26)+.9*bell(t-.06,330,28) end)
    end)
    if ok then mod.log('Gems audio ready') else mod.log('Gems audio unavailable',err) end
    local volume={charge=-900,cast=-350,['break']=-250,cancel=-600,deny=-500}
    local last,at={},os.clock
    return function(key)
        if not ok or not clips[key] or at()-(last[key] or -1)<.12 then return end
        last[key]=at()
        audio.play(clips[key],volume[key] or -500)
    end
end
