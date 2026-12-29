-- Sounds of 叠峰, synthesised at start-up. No recordings are shipped.
return function(mod)
    local audio=mod.game.sound
    local sin,exp,pi,floor,min,max,abs=math.sin,math.exp,math.pi,math.floor,math.min,math.max,math.abs
    local rate=22050
    local clips={}
    local seed=9173
    local function noise() seed=(seed*16807)%2147483647 return seed/1073741823.5-1 end
    local function finish(out,level,tail)
        local n,peak=#out,1e-6
        for k=1,n do peak=max(peak,abs(out[k])) end
        for k=1,n do out[k]=out[k]/peak*level*min(1,(n-k)/tail) end
        return out
    end
    -- Rock bursting through: a dry crack, a falling thump driven hard, the rumble
    -- under it, and a hail of single stones that thins out.
    local function burst(length,pitch,weight,stones,level)
        local n=floor(length*rate)
        local out={}
        local a,b,c,phase=0,0,0,0
        local click,ring,tone=0,0,0
        for k=1,n do
            local t=k/rate
            local v=noise()
            a=a+(v-a)*.55
            b=b+(a-b)*.16
            c=c+(b-c)*.035
            phase=phase+2*pi*pitch*(1+2.2*exp(-30*t))/rate
            if noise()>1-stones*exp(-3.2*t/length) then click,tone=.35+.65*abs(noise()),.25+.4*abs(noise()) end
            click=click*(1-.022)
            ring=ring+(v*click-ring)*tone
            -- Driven hard, so that small speakers carry the thump as well.
            local body=(sin(phase)*2.4*exp(-t*5.5/length)+c*4*exp(-t*3.6/length))*weight
            body=1.9*body/(1+abs(body))+(b-c)*2.2*weight*exp(-t*3/length)
            local crack=(v-a)*1.3*exp(-190*t)+(a-b)*2.6*exp(-19*t)
            local s=body+crack+ring*1.25*min(1,t*30)
            out[k]=s/(1+.75*abs(s))
        end
        return finish(out,level,500)
    end
    -- The rocks slump: no strike, only stones over a low roll.
    local function slump(length,level)
        local n=floor(length*rate)
        local out={}
        local a,b,c,click,ring,tone=0,0,0,0,0,.4
        for k=1,n do
            local t=k/rate
            local v=noise()
            a=a+(v-a)*.3
            b=b+(a-b)*.05
            c=c+(b-c)*.05
            local e=min(1,t/.12)*exp(-2.4*t/length)
            if noise()>1-.0075*e then click,tone=.3+.7*abs(noise()),.12+.4*abs(noise()) end
            click=click*(1-.016)
            ring=ring+(v*click-ring)*tone
            out[k]=(a-b)*.35*e+(b-c)*2.6*e+c*3*e+ring*1.5
        end
        return finish(out,level,900)
    end
    local ok,err=pcall(function()
        local function add(key,voices,out) clips[key]=assert(audio.add(audio.wav(out,rate),{voices=voices})) end
        -- Five columns: each a sharper stab than 土崩瓦解's waves, lower and longer in turn.
        add('column1',2,burst(.24,150,.55,.006,.74))
        add('column2',2,burst(.27,132,.62,.007,.78))
        add('column3',2,burst(.31,116,.72,.008,.83))
        add('column4',2,burst(.38,100,.85,.010,.88))
        add('column5',2,burst(1.05,72,1.15,.013,.97))
        add('fall',2,slump(1.05,.74))
        add('hita',2,burst(.26,112,1.0,.004,.92))
        add('hitb',2,burst(.26,96,1.0,.004,.92))
        local q={}
        for k=1,floor(.18*rate) do local t=k/rate q[k]=(sin(2*pi*174*t)*exp(-26*t)+noise()*.25*exp(-40*t)) end
        add('deny',1,finish(q,.32,200))
    end)
    if ok then mod.log('Peaks audio ready') else mod.log('Peaks audio unavailable',err) end
    local volume={column1=-500,column2=-450,column3=-400,column4=-300,column5=0,fall=-500,deny=-500}
    local turn=0
    return function(key,n)
        if not ok then return end
        if key=='column' then key='column'..n end
        if key=='hit' then
            turn=turn+1
            audio.play(clips[turn%2==0 and 'hita' or 'hitb'],-250)
        elseif clips[key] then audio.play(clips[key],volume[key]) end
    end
end
