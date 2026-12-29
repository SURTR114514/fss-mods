-- Sounds of 折射, synthesised at start-up. No recordings are shipped.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor,min,max=math.sin,math.exp,math.pi,math.floor,math.min,math.max
    local rate=22050
    local clips={}
    local seed=5417
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    local function make(key,length,level,fn)
        local n=floor(length*rate)
        local out,peak={},1e-6
        for k=1,n do out[k]=fn(k/rate) peak=max(peak,math.abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*min(1,(n-k)/300) end
        clips[key]=assert(audio.add(audio.wav(out,rate),{voices=2}))
    end
    -- A struck glass: three partials that are not in tune with each other.
    local function glass(t,f,fall)
        if t<0 then return 0 end
        return (sin(2*pi*f*t)+.5*sin(2*pi*f*2.76*t)*exp(-3*t)+.25*sin(2*pi*f*5.4*t)*exp(-9*t))*exp(-fall*t)*min(1,t*900)
    end
    local ok,err=pcall(function()
        -- Grains rub together and settle into one tone while she chants.
        make('charge',2.7,.34,function(t)
            local k=min(1,t/2.4)
            local v=sin(2*pi*(523*t+60*t*t))*.35*k+sin(2*pi*(1046*t+122*t*t))*.16*k*(.6+.4*sin(2*pi*7*t))
            return (v+noise()*.10*(1-k))*min(1,t/.3)*min(1,(2.7-t)/.35)
        end)
        make('ready',.7,.36,function(t) return glass(t,1568,6)+.6*glass(t-.07,2093,7) end)
        -- White light goes in, four notes come out, one for each of them.
        make('cast',1.6,.55,function(t)
            local v=noise()*.22*exp(-9*t)*min(1,t*30)
            for k,f in ipairs({1046,1318,1568,2093}) do v=v+.55*glass(t-.14-.064*k,f,4.2) end
            return v
        end)
        local function shards(length,count,low)
            local s={}
            for k=1,count do s[k]={(k-1)*length/count*.7+.01*(noise()+1),low*(1+.55*(noise()+1)),18+14*(noise()+1)} end
            return function(t)
                local v=noise()*.5*exp(-55*t)
                for _,q in ipairs(s) do v=v+.5*glass(t-q[1],q[2],q[3]) end
                return v
            end
        end
        make('break',.55,.50,shards(.5,9,1900))
        make('fade',.95,.38,shards(.9,11,1500))
        make('cancel',.35,.28,shards(.3,4,1300))
    end)
    if ok then mod.log('Refraction audio ready') else mod.log('Refraction audio unavailable',err) end
    local volume={charge=-900,ready=-900,cast=-350,['break']=-600,fade=-800,cancel=-900}
    local last,at={},os.clock
    return function(key)
        if not ok or not clips[key] or at()-(last[key] or -1)<.12 then return end
        last[key]=at()
        audio.play(clips[key],volume[key])
    end
end
