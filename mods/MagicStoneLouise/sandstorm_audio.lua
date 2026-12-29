-- Sounds of 沙暴, synthesised at start-up. No recordings are shipped.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor,min,max=math.sin,math.exp,math.pi,math.floor,math.min,math.max
    local rate=22050
    local clips={}
    local seed=733
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    local function finish(out,level,tail)
        local n,peak=#out,1e-6
        for k=1,n do peak=max(peak,math.abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*min(1,(n-k)/tail) end
        return out
    end
    -- Wind with sand in it: a wandering band of noise, plus dry grains on top.
    local function wind(length,swell,fall,level,grains)
        local n=floor(length*rate)
        local out={}
        local a,b,low,dry=0,0,0,0
        for k=1,n do
            local t=k/rate
            local f=.17+.06*sin(2*pi*1.7*t)+.04*sin(2*pi*2.9*t+1)
            local v=noise()
            low=low+f*b
            local high=v-low-.55*b
            b=b+f*high
            a=a+(low-a)*.02
            if noise()>1-grains then dry=noise() end
            dry=dry*.72
            local e=min(1,t/swell)*min(1,(length-t)/fall)
            out[k]=(b*(.8+.2*sin(2*pi*2.35*t))+a*1.6+dry*.55)*e
        end
        return finish(out,level,200)
    end
    -- A blow: a low thump, a burst of gravel and a few late stones.
    local function blow(pitch,level)
        local n=floor(.34*rate)
        local out={}
        local p,l,phase=0,0,0
        for k=1,n do
            local t=k/rate
            local v=noise()
            l=l+(v-l)*.42
            p=p+(l-p)*.10
            phase=phase+2*pi*(pitch*(1+1.6*exp(-38*t)))/rate
            local late=0
            for j=1,3 do local q=t-.045*j-.01*j*j if q>0 then late=late+(l-p)*exp(-70*q)*(.75-.17*j) end end
            out[k]=sin(phase)*1.15*exp(-17*t)+(l-p)*1.5*exp(-26*t)+late
            out[k]=out[k]/(1+.55*math.abs(out[k]))
        end
        return finish(out,level,300)
    end
    local ok,err=pcall(function()
        local function add(key,voices,out) clips[key]=assert(audio.add(audio.wav(out,rate),{voices=voices})) end
        add('rise',1,wind(1.15,.42,.5,.62,.010))
        add('wind',2,wind(1.9,.45,.5,.50,.014))
        add('fade',1,wind(1.2,.06,1.05,.42,.020))
        add('hita',2,blow(92,.80))
        add('hitb',2,blow(78,.80))
        add('hitc',2,blow(106,.76))
        local d={}
        for k=1,floor(.18*rate) do local t=k/rate d[k]=(sin(2*pi*174*t)*exp(-26*t)+noise()*.25*exp(-40*t)) end
        add('deny',1,finish(d,.32,200))
    end)
    if ok then mod.log('Sandstorm audio ready') else mod.log('Sandstorm audio unavailable',err) end
    local volume={rise=-350,wind=-650,fade=-600,deny=-500}
    local bit,chop=-1,0
    return function(key)
        if not ok then return end
        if key=='hit' then
            local now=os.clock()
            if now-bit<.07 then return end
            bit,chop=now,chop+1
            audio.play(clips['hit'..({'a','b','c'})[chop%3+1]],-300-(chop*2%3)*60,(chop*3%5-2)*400)
        elseif clips[key] then audio.play(clips[key],volume[key]) end
    end
end
