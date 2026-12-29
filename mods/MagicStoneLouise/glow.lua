-- Louise: luminous ink and inward motes, in the same view coordinates as the seal.
-- The base art is shared with preview.5. No frame history and no game RNG calls.
return function(mod)
    local ffi=require('ffi')
    local min,max,floor,abs=math.min,math.max,math.floor,math.abs
    local sin,cos=math.sin,math.cos
    local function smooth(x)
        x=max(0,min(1,x))
        return x*x*(3-2*x)
    end
    local W,R=296,148
    local fallback=mod.image.new(W,W)
    local fx={}
    ffi.cdef[[
    void louise_init(void);
    void louise_layers(uint32_t*,const uint8_t*,const uint8_t*,const uint32_t*,const uint32_t*);
    void louise_mask(uint32_t*,const uint8_t*);
    void louise_ink(const uint8_t*,float,float);
    void louise_sphere(float,float,float,float,int);
    int louise_add(void*,int,int,int,int);
    void louise_rgba(uint8_t*);
    ]]
    local lib=ffi.load(mod.dir..'LouiseLight.dll')
    lib.louise_init()
    fx.layers,fx.mask=lib.louise_layers,lib.louise_mask
    local function sphere(x,y,r,power,jade)
        lib.louise_sphere(x,y,r,power,jade and 1 or 0)
    end
    local function frac(x) return x-floor(x) end
    local function rand(j) return frac(sin(j*31.71+21.065)*14382.731) end
    local function motes(q,dir,hit)
        local t,age=q.t,q.age
        if age<15 or t>=114 then return end
        -- Spawn in staggered sectors, approximately ten in flight.
        -- Freeze the emitter on release and call every remaining orb home.
        local clock=age-15-(q.exit or 0)
        local call=q.exit and not q.aborted and smooth(q.exit/12) or 0
        local last=floor(clock/6)
        local fold=q.aborted and 1-smooth(q.exit/10) or 1
        local shine=0
        for j=max(0,last-11),last do
            local key=j+q.serial*19
            local dt=clock-j*6
            local life=50+rand(key+1.3)*17
            local t0=dt/life
            if t0<1 then
                local a=2.399963*j+q.serial*.73+(rand(key)-.5)*.83
                local bend=(rand(key+.5)-.5)*.57
                local r0=98+rand(key+.3)*29
                local size=2.65+rand(key+.7)*2.28
                local jade=rand(key+.8)<.40
                local p=t0+(1-t0)*call
                local amount=smooth(dt/8)*(1-smooth((p-.86)/.14))
                shine=shine+smooth((p-.78)/.22)*smooth(dt/8)
                -- Short echoes follow the same curved path. The squared
                -- term accelerates the light towards the book, never outward.
                for e=2,0,-1 do
                    local s=max(0,p-.029*e)
                    local distance=r0*(1-.33*s-.67*s*s)*fold
                    local angle=a+bend*s
                    local x=distance*cos(angle)+dir*4*s
                    local y=distance*sin(angle)+3*s
                    local guard=1-.87*smooth((18-abs(x))/12)*smooth((-y-2)/10)*smooth((y+34)/11)
                    sphere(x,y,size*(1-.20*e),amount*guard*(e==0 and 1 or e==1 and .35 or .16),jade)
                end
            end
        end
        local heart=smooth((age-15)/28)
        sphere(5*dir,4,9,heart*(.052+.012*cos(age*.14)+min(.085,.048*shine)+.14*hit),false)
    end
    function fx.build(img,q,dir)
        local hit=q.aborted and 0 or max(0,1-abs(q.t-112)/6)
        local pulse=1+.16*sin(q.age*.064)+.06*sin(q.age*.113)+hit*.38
        lib.louise_ink(img.px,pulse,hit)
        motes(q,dir,hit)
        if hit>0 then sphere(dir*16,4,10,.34*hit,false) end
    end

    -- Same JP 2.0002j screen and surface layout used by MagicStoneHD and
    -- SotES Mod Loader. Resolve it afresh for each present, even on resize.
    local m=mod.mem
    local function ptr(base,offset)
        if not base or base<65536 then return end
        return m.read_u32(base+offset)
    end
    local last
    function fx.draw(x,y,alpha)
        local a=floor(alpha*255+.5)
        if a<=0 then return end
        x,y=x-R,y-R
        local zdd=m.read_u32(mod.va.g_zdd)
        local surface=ptr(ptr(zdd,0x16c),0x2c)
        local depth=0
        if surface and surface>=65536 then
            depth=lib.louise_add(ffi.cast('void*',surface),x,y,a,mod.gfx.info().view_w or 640)
        end
        if depth~=last then
            mod.log('sigil light',depth>0 and 'additive' or 'rgba',depth)
            last=depth
        end
        if depth==0 then
            lib.louise_rgba(fallback.px)
            mod.gfx.image(fallback,x,y,{alpha=a})
        end
    end
    return fx
end
