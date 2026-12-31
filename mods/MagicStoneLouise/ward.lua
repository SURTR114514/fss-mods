-- Five-core Bedrock Ward. Native actor poses; one sparse, masked FX layer.
return function(mod)
    local ffi=require('ffi')
    local s=mod.game.sprites
    local floor=math.floor
    local file=assert(io.open(mod.dir..'ward.bin','rb'))
    local bytes=file:read('*a')
    file:close()
    local ptr=ffi.cast('const uint8_t*',bytes)
    local hdr=ffi.cast('const uint32_t*',ptr)
    assert(#bytes>=16 and bytes:sub(1,4)=='WR08','invalid ward.bin')
    local count,inks,n=hdr[1],hdr[2],hdr[3]
    assert(count>=1 and count<=471 and inks==33 and n>=inks and n<=65535,'unexpected ward palette or poses')
    local off=16+n*4
    assert(#bytes>off+942+6400*count)
    local atlas=s.image(640,80*math.ceil(count*2/8))
    for i=1,inks-1 do
        local p=ptr+16+i*4
        atlas.pal[i]={p[0],p[1],p[2]}
    end
    local poses={}
    for i=0,470 do
        poses[i]=ptr[off+2*i]+ptr[off+2*i+1]*256
        assert(poses[i]<count)
    end
    off=off+942
    -- The file holds only the pixels drawn for this mod. The rest of each pose is a list
    -- of places in the player's own sheets, read here: no game artwork on disk.
    local cells=ffi.new('uint8_t[?]',6400*count)
    ffi.copy(cells,ptr+off,6400*count)
    do
        local function u32(at) return ptr[at]+256*ptr[at+1]+65536*ptr[at+2]+16777216*ptr[at+3] end
        local student=assert(s.sheet(mod.va.bank.npc),'ward: the student sheet cannot be read')
        local caster=assert(s.sheet(mod.va.bank.caster),'ward: the caster sheet cannot be read')
        assert(student.w==640 and student.h==320,'ward: unexpected student sheet size')
        assert(caster.w==640 and caster.h==2720,'ward: unexpected caster sheet size')
        local from,inkOf={[0]=student,caster},{}
        local at=off+6400*count
        local stop=at+4+u32(at)
        at=at+4
        assert(stop<=#bytes,'truncated ward.bin')
        -- Colour number in the sheet, the student colour it is dyed to (0: none), pose ink.
        for k=0,1 do
            local map=ffi.new('uint8_t[256]')
            local entries=u32(at)
            at=at+4
            for _=1,entries do
                local c,dyed,own=ptr[at],ptr[at+1],ptr[at+2]
                local a,b=(dyed>0 and student or from[k]).pal[dyed>0 and dyed or c],atlas.pal[own]
                assert(a and b and a[1]==b[1] and a[2]==b[2] and a[3]==b[3],'ward: unexpected colour in the game sheet')
                map[c]=own
                at=at+4
            end
            inkOf[k]=map
        end
        local want=u32(at)
        at=at+4
        for i=0,count-1 do
            local runs=u32(at)
            at=at+4
            for _=1,runs do
                local x,y,len,kind=ptr[at],ptr[at+1],ptr[at+2],ptr[at+3]
                local sx,sy=ptr[at+4]+256*ptr[at+5],ptr[at+6]+256*ptr[at+7]
                at=at+8
                local k,step=floor(kind/2),kind%2==1 and -1 or 1
                local sheet,map=from[k],inkOf[k]
                local last=sx+step*(len-1)
                assert(x+len<=80 and y<80 and sy<sheet.h and sx<640 and last>=0 and last<640,'ward: bad reference')
                local dst,src=i*6400+y*80+x,sy*640+sx
                for j=0,len-1 do cells[dst+j]=map[sheet.px[src+step*j]] end
            end
        end
        assert(at==stop,'ward: bad reference list')
        local sum=0
        for i=0,6400*count-1 do sum=(sum*31+cells[i])%16777213 end
        assert(sum==want,'ward: the game sheets differ from the supported version')
        off=stop
    end
    for i=0,count-1 do
        local p=cells+i*6400
        local l=i+count
        for y=0,79 do
            local src=p+y*80
            ffi.copy(atlas.px+(floor(i/8)*80+y)*640+i%8*80,src,80)
            local row=atlas.px+(floor(l/8)*80+y)*640+l%8*80
            for x=0,79 do row[79-x]=src[x] end
        end
    end
    mod.costume.ward(atlas,count)
    local bank=assert(s.new_bank{like=mod.va.bank.hero,image=atlas,mirror=count})
    local tracks={}
    -- Offsets are byte counts, the file is packed for little-endian x86.
    for i=0,5546 do
        tracks[i]=off
        for side=0,1 do
            assert(off+2<=#bytes)
            local len=ptr[off]+256*ptr[off+1]
            off=off+2+len*4
            assert(off<=#bytes)
        end
    end
    assert(off==#bytes,'trailing bytes in ward.bin')
    -- 磐岩加护Ⅱ: what goes over the same rocks on the same paths, one list for each
    -- track (src/export_ward2.py). Stage 1 lies under the rocks behind her, 2 over
    -- them, 3 over the rocks in front of her.
    local over={}
    do
        local f=assert(io.open(mod.dir..'ward2.bin','rb'))
        local data=f:read('*a')
        f:close()
        assert(data:sub(1,4)=='QKE1','invalid ward2.bin')
        ffi.cdef[[
        typedef struct {int16_t ox,oy,w,h;uint32_t at;} LouiseWardCel;
        typedef struct {uint16_t cel;int16_t x,y,anchor;uint8_t stage,kind;} LouiseWardCue;
        ]]
        local base=ffi.cast('const uint8_t*',data)
        local function n32(at) return ffi.cast('const int32_t*',base+at)[0] end
        local cels,len=n32(4),n32(8)
        over.data=data -- the pointers below lead into it
        over.cel=ffi.cast('const LouiseWardCel*',base+1292)
        over.bits=base+1292+12*cels
        local at=1292+12*cels+len
        assert(n32(at)==5547,'ward2.bin does not fit ward.bin')
        over.first=ffi.cast('const int32_t*',base+at+4)
        over.cue=ffi.cast('const LouiseWardCue*',base+at+4+4*5548)
        assert(at+4+4*5548+10*over.first[5547]==#data,'truncated ward2.bin')
        over.ink=ffi.new('uint32_t[256]')
        for k=1,255 do over.ink[k]=base[12+3*k]+256*base[13+3*k]+65536*base[14+3*k]+0xff000000 end
    end
    local fx=mod.image.new(288,200)
    local rgba=ffi.cast('uint32_t*',fx.px)
    local A={bank=bank,sheet=atlas}
    function A.pose(id,left) return poses[id]+(left and count or 0) end
    -- The first 36 ticks originate at one of 48 positions in the orbit.
    -- 41 shared frames then carry the contact and recovery for each strike.
    local index={sweep=0,lift=1,slam=2}
    function A.attackPose(kind,t,left)
        return A.pose(240+77*index[kind]+t,left)
    end
    function A.track(kind,entry,t)
        return 240+1769*index[kind]+(t<36 and 36*entry+t or 1728+t-36)
    end
    -- Discard unsupported tips after actor occlusion, without touching the actor bank.
    local active=ffi.new('uint16_t[57600]')
    local function trimRock(count)
        local stride=288
        for j=0,count-1 do
            local k=active[j]
            if rgba[k]~=0 and (k<stride or rgba[k-stride]==0)
                and (k>=57312 or rgba[k+stride]==0)
                and (k%stride==0 or rgba[k-1]==0)
                and (k%stride==287 or rgba[k+1]==0) then
                rgba[k]=0
            end
        end
    end
    local function overlay(id,left,stage,pixels,start)
        for k=over.first[id],over.first[id+1]-1 do
            local c=over.cue[k]
            if c.stage==stage then
                local q=over.cel[c.cel]
                local w,src=q.w,over.bits+q.at
                for j=0,q.h-1 do
                    local v=174+c.y+j
                    if v>=0 and v<200 then
                        for n=0,w-1 do
                            local ink=src[j*w+n]
                            local u=94+c.x+n
                            if ink~=0 and u>=0 and u<288 then
                                if left then u=187-u end
                                local col,row=u-54,v-95
                                local dst=u+(left and 100 or 0)
                                if dst>=0 and dst<288 and not (stage<3 and pixels and col>=0 and col<80 and row>=0 and row<80
                                    and pixels.px[start+row*640+col]~=0) then
                                    rgba[v*288+dst]=over.ink[ink]
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    local prev,mask,frame,flip,rank
    function A.draw(id,left,x,y,alpha,level)
        if alpha<1 then return end
        local pixels=A.mask
        if id~=prev or pixels~=mask or A.frame~=frame or left~=flip or level~=rank then
            ffi.fill(fx.px,288*200*4)
            -- Retain the Lua string for the life of both pointers.
            local r=ffi.cast('const uint16_t*',ffi.cast('const uint8_t*',bytes)+tracks[id])
            local pal=ffi.cast('const uint32_t*',bytes)+4
            local start=pixels and (floor(A.frame/8)*80*640+A.frame%8*80)
            local count=0
            if level==2 then overlay(id,left,1,pixels,start) end
            for side=0,1 do
                local len=r[0]
                r=r+1
                for j=0,len-1 do
                    local k,c=r[j*2],r[j*2+1]
                    if k<57600 and c<n then
                        local u,v=k%288,floor(k/288)
                        if left then u=187-u end
                        local col,row=u-54,v-95
                        local covered=side==0 and pixels and col>=0 and col<80 and row>=0 and row<80
                            and pixels.px[start+row*640+col]~=0
                        if not covered then
                            local dst=v*288+u+(left and 100 or 0)
                            if rgba[dst]==0 then active[count]=dst count=count+1 end
                            rgba[dst]=pal[c]
                        end
                    end
                end
                r=r+len*2
                if level==2 then overlay(id,left,side+2,pixels,start) end
            end
            trimRock(count)
            prev,mask,frame,flip,rank=id,pixels,A.frame,left,level
        end
        mod.gfx.image(fx,x-(left and 194 or 94),y-174,alpha<255 and {alpha=floor(alpha+.5)} or nil)
    end
    mod.log('Ward58 ready',bank,count,#bytes)
    return A
end


