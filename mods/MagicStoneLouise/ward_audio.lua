-- WS01: ASCII keys padded to 16 bytes, little-endian length, mono PCM WAV.
-- Register at startup. No decoding, file I/O or timers in the action callbacks.
return function(mod)
    local audio=mod.game.sound
    local clips={}
    local function loadBank()
        local f=assert(io.open(mod.dir..'ward.sfx','rb'))
        local data=f:read('*a')
        f:close()
        assert(data:sub(1,4)=='WS01','invalid ward.sfx')
        local pos=5
        local waves={}
        while pos<=#data do
            local key=data:sub(pos,pos+15):match('^%a+')
            local a,b,c,d=data:byte(pos+16,pos+19)
            local len=a+256*b+65536*c+16777216*d
            pos=pos+20
            assert(key and not waves[key] and len>=44 and pos+len-1<=#data,'invalid ward clip')
            local wav=data:sub(pos,pos+len-1)
            assert(wav:sub(1,4)=='RIFF' and wav:sub(9,12)=='WAVE' and wav:sub(37,40)=='data','invalid WAV')
            waves[key]=wav
            waves[#waves+1]=key
            pos=pos+len
        end
        assert(#waves==27,'incomplete ward.sfx')
        for _,key in ipairs(waves) do
            clips[key]=assert(audio.add(waves[key],{voices=2}))
        end
        mod.log('Ward audio ready',#waves)
    end
    local ok,err=pcall(loadBank)
    if not ok then mod.log('Ward audio unavailable',err) end
    return function(key,trim)
        if not ok or not clips[key] then return end
        local success,problem=pcall(audio.play,clips[key],-150+(trim or 0))
        if not success then
            ok=false
            mod.log('Ward playback unavailable',problem)
        end
    end
end
