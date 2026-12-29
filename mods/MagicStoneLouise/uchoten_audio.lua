-- Sounds of 有顶天变. Opening, fall and fade are synthesised at start-up, the
-- great sword's landing is 岩石落's own impact, and the swords' landings and
-- hits are baked in uchoten.sfx (src/build_audio.py). No recordings are shipped.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor,min,max=math.sin,math.exp,math.pi,math.floor,math.min,math.max
    local rate=22050
    local clips={}
    local seed=41
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    -- hiss: {level, low-pass 0..1, decay}, rise = seconds of swell,
    -- tones: {start, Hz, level, decay, bend}
    local function render(length,hiss,rise,tones,level)
        local n=floor(length*rate)
        local out={}
        local a,b=0,0
        for k=1,n do
            local t=k/rate
            a=a+(noise()-a)*hiss[2]
            b=b+(a-b)*hiss[2]
            local e=rise>0 and min(1,t/rise)^2 or 1
            out[k]=b*hiss[1]*e*exp(-hiss[3]*max(0,t-rise))
        end
        for _,q in ipairs(tones) do
            local at,phase=floor(q[1]*rate),0
            for k=at+1,n do
                local t=(k-at)/rate
                local e=exp(-q[4]*t)
                if e<.002 then break end
                phase=phase+2*pi*q[2]*(1+(q[5] or 0)*t)/rate
                out[k]=out[k]+sin(phase)*q[3]*e*min(1,t/(q[6] or .002))
            end
        end
        local peak=1e-6
        for k=1,n do peak=max(peak,math.abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*min(1,(n-k)/600) end
        return out
    end
    local ok,err=pcall(function()
        local function add(key,voices,...) clips[key]=assert(audio.add(audio.wav(render(...),rate),{voices=voices})) end
        -- The sky opens: a long swell with a low bell under it.
        add('open',1,2.6,{5,.09,1.3},.55,{{.1,73.4,.9,1.2,0,.35},{.35,146.8,.5,1.4,0,.3},{.5,220,.35,1.6,0,.25},{.6,293.7,.22,1.8,0,.25}},.60)
        add('fall',1,1.0,{4,.30,3},.75,{{0,520,.25,1.2,-.55,.3}},.40)
        add('fade',1,1.9,{2,.12,2},.2,{{0,293.7,.4,2.0,0,.05},{.12,220,.45,1.8,0,.08},{.26,146.8,.5,1.5,0,.1}},.38)
        add('deny',1,.18,{1,.2,30},0,{{0,196,1,26},{.06,165,.9,28}},.32)
        local file=assert(io.open(mod.dir..'crag.sfx','rb'))
        local bytes=file:read('*a')
        file:close()
        local function size(k) local a,b,c,d=bytes:byte(k,k+3) return a+256*(b+256*(c+256*d)) end
        assert(bytes:sub(1,4)=='SFX1','incompatible crag.sfx')
        clips.crash=assert(audio.add(bytes:sub(13+size(5)),{voices=1}))
        file=assert(io.open(mod.dir..'uchoten.sfx','rb'))
        bytes=file:read('*a')
        file:close()
        assert(bytes:sub(1,4)=='UC01','incompatible uchoten.sfx')
        local at,count=5,0
        while at<=#bytes do
            local key,n=bytes:sub(at,at+7):match('^%w+'),size(at+8)
            clips[key]=assert(audio.add(bytes:sub(at+12,at+11+n),{voices=2}))
            at,count=at+12+n,count+1
        end
        assert(count==9,'incomplete uchoten.sfx')
    end)
    if ok then mod.log('Uchoten audio ready') else mod.log('Uchoten audio unavailable',err) end
    local volume={open=-300,fall=-500,fade=-600,deny=-500,crash=0}
    -- Hundredths of dB. A big sword lands harder than a small one; biting into a
    -- foe stands above all of them, and the great sword's crash above that.
    local LAND,HIT={-920,-680,-430},-320
    local landed,bit,turn,chop=-1,-1,0,0
    return function(key,size)
        if not ok then return end
        if key=='land' then
            local now=os.clock()
            if now-landed<.07 then return end
            landed,turn=now,turn+1
            -- Two takes, and never the same pitch twice running (1000 = a tenth higher). Under a hit it steps back.
            audio.play(clips['land'..size..(turn%2==0 and 'a' or 'b')],LAND[size]-(turn*2%5)*40-(now-bit<.05 and 300 or 0),(turn*3%7-3)*350)
        elseif key=='hit' then
            local now=os.clock()
            if now-bit<.07 then return end
            bit,chop=now,chop+1
            audio.play(clips['hit'..({'a','b','c'})[chop%3+1]],HIT-(chop*2%3)*60,(chop*3%5-2)*400)
        elseif clips[key] then audio.play(clips[key],volume[key]) end
    end
end
