-- Louise's clothes. The game dyes a girl by laying the colours of what she wears (places 5 to 8: clothes, hair, socks,
-- boots) over the palette of her sheet, and so do we. Her sheets are renumbered first, so that every part sits on the
-- colour numbers the game uses for the others: hair clips 64-67, vest 80-82, skirt 84-87, blouse 88-91, lace 92-95,
-- boots and belt 96-99, socks 108-111. The socks and boots everyone shares then fit her with their own tables.
-- Nothing is redrawn: walking, spells, dances and the Ward take the new colours together.
local ffi=require('ffi')
return function(mod,louise)
    local m,s,va=mod.mem,mod.game.sprites,mod.va
    local d,u=m.read_u32,m.read_u16
    local floor=math.floor
    local data=assert(loadfile(mod.dir..'costume_data.lua'))()
    local C={who=50}                                 -- item +0x7c: hers alone
    local PART={vest=80,skirt=84,shirt=88,hem=92,clip=64,shoe=96,sock=108,cloak=100,trim=104,clasp=106}
    local MOVE={[48]=84,[49]=85,[50]=86,[51]=87,[52]=80,[53]=81,[54]=82}
    for k=0,3 do MOVE[60+k],MOVE[68+k],MOVE[72+k],MOVE[56+k]=88+k,92+k,108+k,96+k end

    local function renumber(img,map)
        local px,n=img.px,img.w*img.h-1
        for k=0,n do px[k]=map[px[k]] end
    end
    function C.recut(img)
        local out=img:clone()
        local map=ffi.new('uint8_t[256]')
        for k=0,255 do map[k]=MOVE[k] or k end
        for from,to in pairs(MOVE) do out.pal[to]=img.pal[from] end
        renumber(out,map)
        return out
    end
    -- The Ward poses have 32 inks of their own and one set of whites for eyes, blouse, lace and socks.
    local INK={[12]=64,[11]=65,[10]=66,[15]=67,[23]=80,[24]=81,[22]=82,[30]=84,[29]=85,[28]=86,[32]=96,[27]=97,[26]=98,[31]=99}
    local WHITE={[16]=0,[18]=1,[14]=2,[25]=3}
    local CLASS={a=false,b=88,c=92,d=108}
    function C.ward(img,count)
        local lines=assert(loadfile(mod.dir..'ward_parts.lua'))()
        assert(#lines==count,'ward_parts.lua does not fit ward.bin')
        local want={[12]=0xd0add0,[23]=0x90bf8e,[30]=0x847b87,[32]=0x886b51,[16]=0xffffff,[25]=0xaaaaaa}
        for k,v in pairs(want) do local p=img.pal[k] assert(p[1]*65536+p[2]*256+p[3]==v,'ward: other inks') end
        for from,to in pairs(INK) do img.pal[to]=img.pal[from] end
        for from,k in pairs(WHITE) do for _,to in pairs(CLASS) do if to then img.pal[to+k]=img.pal[from] end end end
        for pose=0,count-1 do
            local x0,y0,other=pose%8*80,floor(pose/8)*80,pose+count
            local x1,y1=other%8*80,floor(other/8)*80
            local runs=lines[pose+1]:gmatch('(%d+)(%a)')
            local left,class=0
            for y=0,79 do for x=0,79 do
                local at=(y0+y)*640+x0+x
                local ink=img.px[at]
                local to=INK[ink]
                if WHITE[ink] then
                    if left==0 then
                        local n,c=runs()
                        left,class=tonumber(n),CLASS[c]
                    end
                    left=left-1
                    to=class and class+WHITE[ink]
                end
                if to then
                    img.px[at]=to
                    img.px[(y1+y)*640+x1+79-x]=to
                end
            end end
            assert(left==0 and not runs(),'ward: whites differ')
            -- Some stockings have one row of skin in them. It never showed on white; dark ones would look striped.
            local function sock(x,y)
                for _,k in ipairs{0,1,-1} do
                    local v=img.px[(y0+y)*640+x0+x+k]
                    if v>=108 and v<=111 then return v end
                end
            end
            for y=62,78 do for x=1,78 do
                local at=(y0+y)*640+x0+x
                local ink=img.px[at]
                local to=ink>=5 and ink<=8 and sock(x,y-1) and sock(x,y+1)
                if to then img.px[at],img.px[(y1+y)*640+x1+79-x]=to,to C.mended=(C.mended or 0)+1 end
            end end
        end
    end

    -- Items -------------------------------------------------------------------------------------
    pcall(ffi.cdef,'int __stdcall MultiByteToWideChar(unsigned,int,const char*,int,unsigned short*,int);')
    pcall(ffi.cdef,'int __stdcall WideCharToMultiByte(unsigned,int,const unsigned short*,int,char*,int,const char*,int*);')
    pcall(ffi.cdef,'void* __stdcall VirtualAlloc(void*,size_t,uint32_t,uint32_t);')
    local lang=va.en and 3 or va.zh and 1 or 2
    local function native(t)
        if va.en then return t end
        local w,b=ffi.new('unsigned short[600]'),ffi.new('char[1200]')
        local n=ffi.C.MultiByteToWideChar(65001,8,t,#t,w,600)
        return ffi.string(b,ffi.C.WideCharToMultiByte(va.zh and 936 or 932,0,w,n,b,1200,nil,nil))
    end
    local W={
        dress={'学者服（%s）','学者の服（%s）','Scholar Dress (%s)'},
        dressAbout={'鲁伊泽的衬衫、马甲和裙子。发夹、袜子和短靴会配成同一套颜色，也可以另外换。',
            'ルイーゼのブラウスとベストとスカート。髪留めやくつしたも同じ色でそろう。別のものに替えてもよい。',
            "Louise's blouse, vest and skirt. Hair clips, socks and boots come in matching colors, and can be changed on their own."},
        clip={'小发夹（%s）','髪留め（%s）','Hair Clips (%s)'},
        clipAbout={'鲁伊泽戴的一对小发夹。','ルイーゼがつけている一対の髪留め。','A pair of small hair clips for Louise.'},
    }
    local function rgb(t) local r={} for h in t:gmatch('%x+') do r[#r+1]=tonumber(h,16) end return r end
    -- The game keeps its palettes as 0x00bbggrr.
    local function colours(t)
        local r=rgb(t)
        for k,v in ipairs(r) do r[k]=v%256*65536+floor(v/256)%256*256+floor(v/65536) end
        return r
    end
    local list={}                                    -- item id -> its colours by part
    C.items=list
    local cells={}
    local function icons()
        local banks=va.en and {56,446} or {60,450}
        local info=assert(s.bank(banks[1]))
        local old,blob=s.sheet(banks[1])
        assert(old and old.w==256 and blob,'icon sheet')
        local n=#data.outfits+#data.clips
        local img=s.image(256,old.h+32*math.ceil(n/8),old.pal)
        ffi.copy(img.px,old.px,256*old.h)
        local used,pal,free,near={},{},{},{}
        for k=0,256*old.h-1 do used[old.px[k]]=true end
        for k=1,255 do if used[k] then pal[#pal+1]={k,old.pal[k][1],old.pal[k][2],old.pal[k][3]} else table.insert(free,1,k) end end
        local function match(v)
            if near[v] then return near[v] end
            local r,g,b=floor(v/65536),floor(v/256)%256,v%256
            local best,far=1,1e9
            for _,c in ipairs(pal) do
                local x,y,z=c[2]-r,c[3]-g,c[4]-b
                local q=3*x*x+4*y*y+2*z*z
                if q<far then best,far=c[1],q end
            end
            if far>500 and free[1] then
                best=table.remove(free) img.pal[best]={r,g,b} pal[#pal+1]={best,r,g,b}
            end
            near[v]=best
            return best
        end
        local plain=data.outfits[1]
        local function paint(k,rows,o)
            local ink={o=0x3a2630,i=0xfffafa}
            for _,p in ipairs{{'shirt','1234'},{'vest','abc'},{'skirt','pqrs'},{'hem','5678'},{'clip','jklm'},{'belt','tuv'},{'cloak','ABCD'},{'trim','T'},{'clasp','gk'}} do
                local c=rgb(p[1]=='belt' and plain.shoe or o[p[1]] or plain[p[1]] or '')
                for j=1,#p[2] do ink[p[2]:sub(j,j)]=c[j] end
            end
            local x0,y0=k%8*32,old.h+floor(k/8)*32
            for y=0,31 do for x=0,31 do
                local c=ink[rows[y+1]:sub(x+1,x+1)]
                img.px[(y0+y)*256+x0+x]=c and match(c) or 0
            end end
            cells[k+1]=old.h/4+k
        end
        for k,o in ipairs(data.outfits) do paint(k-1,o.rows or data.dress,o) end
        for k,o in ipairs(data.clips) do paint(#data.outfits+k-1,data.clip,o) end
        local out=s.encode(img,blob)
        assert(mod.res.set('DATA',info.res,out,m.base()),'icon sheet refused')
        for _,b in ipairs(banks) do
            local slot=s.bank(b).slot
            assert(s.reload(b)) assert(m.write_u32(slot+0x34,0))
        end
        local sheet=s.sheet
        s.sheet=function(b)
            if b==banks[1] or b==banks[2] then return img:clone(),out end
            return sheet(b)
        end
    end
    local pictures,why=pcall(icons)
    if not pictures then cells={} mod.log('Louise clothes: icons left out',why) end
    local stock={}                                   -- end of a uniform's number -> hers
    local special={}
    local function define(id,like,place,o,k,text,about,price)
        assert(mod.game.items.define{id=id,like=like,price=price,icon=cells[k],
            name=native(o.name and o.name[lang] or text[lang]:format(o[lang])),desc=native((o.about or about)[lang]),
            set={[0x78]=place,[0x7c]=C.who,[0x2ac]=0,[0x2b4]=0}})
        local t={place=place,cape=o.cape}
        for part,at in pairs(PART) do if o[part] then t[#t+1]={at,colours(o[part])} end end
        list[id]=t
    end
    for k,o in ipairs(data.outfits) do
        local id=931000+k
        define(id,511001,5,o,k,W.dress,W.dressAbout,o.price or data.like[k] and 48 or 90)
        if data.like[k] then stock[data.like[k]]=id else special[#special+1]=id end
    end
    for k,o in ipairs(data.clips) do
        define(931100+k,515010,6,o,#data.outfits+k,W.clip,W.clipAbout,k<=9 and 14 or 26)
        special[#special+1]=931100+k
    end

    -- Dyeing --------------------------------------------------------------------------------------
    local clone=mod.sym.va('slot_clone')
    local sys=mod.sym.va('g_sys')
    assert(m.read_u8(clone+0x156)==0x8b and u(clone+0x157)==0xbd84,'Louise clothes: slot_clone')
    local descs                                      -- known in C.start: the loader moves the table with the first new bank
    local load=clone-0xd0
    assert(u(load)==0xff6a,'Louise clothes: palette loader')
    local loadPalette=ffi.cast('int (__thiscall *)(uint32_t,uint32_t *)',load)
    local function palette(bank)
        local p=ffi.new('uint32_t[256]')
        assert(loadPalette(s.bank(bank).slot,p)~=0,'palette')
        return p
    end
    local sheets={}
    function C.start(banks)
        descs=(sys+d(clone+0x159))%4294967296        -- the game's own instruction says where to
        for _,b in ipairs(banks) do
            local desc=d(descs+4*b)
            assert(desc~=0 and u(desc)==s.bank(b).mirror,'Louise clothes: bank table')
            local base=palette(b)
            sheets[#sheets+1]={bank=b,desc=desc,base=base,now=ffi.new('uint32_t[256]')}
        end
        local v,p=sheets[1].base[80],data.outfits[1].vest
        assert(v%16777216==colours(p)[1],('Louise clothes: palette order %x'):format(v))
    end
    local shared={}
    local function table_(row)                       -- the game's own socks and boots
        local id=d(row)
        if shared[id] then return shared[id] end
        local at,t=d(row+0x2b4),{}
        if at~=0 then
            local from=u(at)~=0 and palette(u(at)) or sheets[1].base
            for k=0,255 do
                local a,b=m.read_u8(at+0x102+k),m.read_u8(at+2+k)
                if a==0 then break end
                t[#t+1]={b,{from[a]%16777216}}
            end
        end
        shared[id]=t
        return t
    end
    local function dye(out,base,worn)
        ffi.copy(out,base,1024)
        for place=5,8 do
            local row=worn[place]
            for _,p in ipairs(row and (list[d(row)] or table_(row)) or {}) do
                for k,v in ipairs(p[2]) do out[p[1]+k-1]=v end
            end
        end
    end
    local function wearing(room)
        local t={}
        if room and room~=0 then
            for k=0,u(room+0x4010)-1 do
                local at=room+0x2010+16*k
                if d(at+4)==louise then
                    local row=d(at+0xc)
                    local place=row~=0 and d(row+0x78) or 0
                    if place>=5 and place<=8 then t[place]=row end
                end
            end
        end
        return t
    end
    local shown='0 0 0 0'
    local decode                                    -- (sys, bank, frame), found below
    function C.refresh(room)
        local t=wearing(room)
        local key=''
        for place=5,8 do key=key..(place>5 and ' ' or '')..(t[place] and d(t[place]) or 0) end
        if key==shown then return end
        shown=key
        C.swap(t[5] and list[d(t[5])] and list[d(t[5])].cape)
        for _,q in ipairs(sheets) do
            dye(q.now,q.base,t)
            m.write_u32(q.desc+0xc,tonumber(ffi.cast('uint32_t',ffi.cast('uintptr_t',q.now))))
            -- The small figures in the menus take frames with the palette cached at the last decoding, and the room
            -- then keeps those frames. So a sheet in use is decoded again at once, by the call that renews the cache.
            local frames=d(s.bank(q.bank).slot)
            local used=frames~=0 and d(frames)~=0
            s.reload(q.bank)
            if used then decode(sys,q.bank,0) end
        end
        C.shown=key
        mod.log('Louise wears',key)
    end
    local beat=0
    function C.frame(room)
        beat=beat+1
        if beat%6==0 then C.refresh(room) end
    end

    -- The game's own calls ------------------------------------------------------------------------
    -- Hooked functions are scarce in the loader, so the calls themselves are led here, as LUO_Relics does.
    local code,start
    do
        local exe=m.base()
        local pe=exe+d(exe+0x3c)
        for k=0,u(pe+6)-1 do
            local at=pe+24+u(pe+20)+40*k
            if d(at+12)==0x1000 then start=exe+0x1000 code=ffi.string(ffi.cast('const char*',start),d(at+8)) end
        end
    end
    local function find(bytes)
        local at=code:find(bytes,1,true)
        assert(at and not code:find(bytes,at+1,true),'Louise clothes: signature')
        return start+at-1
    end
    local function calls(to)
        local t,at={},0
        while true do
            at=code:find('\232',at+1,true)
            if not at or at+4>#code then return t end
            local a,b,c,e=code:byte(at+1,at+4)
            if (start+at+4+a+b*256+c*65536+e*16777216)%4294967296==to then t[#t+1]=start+at-1 end
        end
    end
    local function le(v) v=v%4294967296 return string.char(v%256,floor(v/256)%256,floor(v/65536)%256,floor(v/16777216)) end
    local function address(p) return tonumber(ffi.cast('uint32_t',ffi.cast('uintptr_t',ffi.cast('void*',p)))) end
    local function lead(sites,to) for _,at in ipairs(sites) do assert(m.patch(at,'\232'..le(to-(at+5))),'call') end end
    C.keep={}
    -- When something with a colour table is put on, the game gives the character copies of her sheets out of a pool of
    -- 25. Louise's moves are told by the sheet they are on, and she is dyed above: leave her out.
    local copies=find('\129\236\16\8\0\0\83\85\86\139\241\51\237\87\57\174\164\199\0\0')
    do
        local page=ffi.C.VirtualAlloc(nil,4096,0x3000,0x40)
        assert(page~=nil,'Louise clothes: no memory')
        local at=address(page)
        local t='\129\185'..le(0x1d8)..le(louise)..'\117\12'     -- cmp [ecx+1d8],louise / jne
            ..'\102\139\65\72\102\137\129'..le(0x270)..'\195'       -- mov ax,[ecx+48] / mov [ecx+270],ax / ret
        t=t..'\233'..le(copies-(at+#t+5))
        ffi.copy(page,t,#t)
        local sites=calls(copies)
        assert(#sites>0,'Louise clothes: nothing copies sheets')
        lead(sites,at)
        C.keep[#C.keep+1]=page
        mod.log('Louise clothes: sheet copies',#sites)
    end
    -- Trying things on: the picture in the bag and in the shop.
    local preview=find('\129\236\4\8\0\0\83\139\156\36\12\8\0\0\85')
    assert(preview==clone-0x410 or preview<clone,'Louise clothes: preview')
    do  -- the preview calls it first of all; its own bytes hold offsets that differ between the editions
        assert(m.read_u8(preview+0x87)==0xe8,'Louise clothes: preview call')
        local at=(preview+0x8c+d(preview+0x88))%4294967296
        assert(code:sub(at-start+1,at-start+13)=='\129\236\8\8\0\0\83\139\217\85\86\139\131','Louise clothes: decode')
        decode=ffi.cast('int (__thiscall *)(uint32_t,uint32_t,int)',at)
    end
    do
        local ct=ffi.typeof('int (__thiscall *)(uint32_t,uint32_t,uint32_t,uint32_t,uint32_t,int,uint32_t)')
        local orig=ffi.cast(ct,preview)
        local blank=ffi.new('uint8_t[520]')           -- an empty colour table: "this one is a colour"
        local sign=address(blank)
        local bad=false
        local entry=ffi.cast(ct,function(this,slot,out,w,clip,armed,item)
            local mine=not bad and item~=0 and d(slot+0xa10)==louise
            local own=mine and list[d(item)]
            if own then m.write_u32(item+0x2b4,sign) end
            local r=orig(this,slot,out,w,clip,armed,item)
            if own then m.write_u32(item+0x2b4,0) end
            if mine then
                local ok,err=pcall(function()
                    local bank=u(out)
                    local first=va.en and 0x384 or 0x388
                    if bank<first or bank>first+24 then return end
                    local t=wearing(d(slot+0xa0c))
                    t[d(item+0x78)]=item
                    C.cut(bank,t[5] and list[d(t[5])] and list[d(t[5])].cape)
                    dye(ffi.cast('uint32_t *',d(d(descs+4*bank)+0xc)),sheets[1].base,t)
                    s.reload(bank)
                    decode(sys,bank,0)
                    C.tried=d(item)
                end)
                if not ok then bad=true mod.log('Louise clothes: preview off',err) end
            end
            return r
        end)
        C.keep[#C.keep+1]={entry,blank}
        local sites=calls(preview)
        assert(#sites>0,'Louise clothes: no preview')
        lead(sites,address(entry))
        mod.log('Louise clothes: preview',#sites)
    end
    -- Shops: whoever sells the others' uniforms sells hers in the same colours.
    do
        local ct=ffi.typeof('int (__thiscall *)(uint32_t,const int32_t *,uint32_t,uint32_t,uint32_t)')
        local at=mod.sym.va('shop_run')
        local orig=ffi.cast(ct,at)
        local depth={}
        function C.stock(ids)
            local add,have={},{}
            for _,id in ipairs(ids) do
                local kind=floor(id/10000)
                if kind>=51 and kind<=54 and floor(id/1000)%10==1 then
                    local mine=stock[id%1000]
                    if mine and not have[mine] then have[mine]=true add[#add+1]=mine end
                end
                if kind>=51 and kind<=54 then have.any=true end
            end
            if have.any then
                table.sort(add)
                for _,id in ipairs(special) do add[#add+1]=id end
            end
            return add
        end
        local entry=ffi.cast(ct,function(this,goods,sell,x,mode)
            local ok,new=pcall(function()
                if goods==nil then return goods end
                local ids={}
                while goods[#ids]~=0 and #ids<400 do ids[#ids+1]=goods[#ids] end
                if #ids==400 or not C.member() then return goods end
                local add=C.stock(ids)
                if #add==0 then return goods end
                for _,id in ipairs(add) do ids[#ids+1]=id end
                local t=ffi.new('int32_t[?]',#ids+1,ids)
                t[#ids]=0
                depth[#depth%4+1]=t
                C.sold=#ids
                return t
            end)
            if not ok then mod.log('Louise clothes: shop',new) new=goods end
            return orig(this,new,sell,x,mode)
        end)
        C.keep[#C.keep+1]={entry,depth}
        C.shop=entry
        local sites=calls(at)
        lead(sites,address(entry))
        mod.log('Louise clothes: shops',#sites)
    end
    function C.member()
        local w=mod.game.roster.world()
        if not w or not w.room or w.room==0 then return false end
        for n=0,7 do
            local p=d(w.room+0x4030+4*n)
            if p~=0 and d(p+0xa10)==louise and (d(p+0x9e4)==1 or d(p+0x9e4)==2) then return true end
        end
        return false
    end
    code=nil
    mod.log('Louise clothes ready',#data.outfits,#data.clips)
    return C
end
