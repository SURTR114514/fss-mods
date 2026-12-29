-- JP 2.0002j. The two F1 pages use the same native list, with edit=0/1.
-- Give that list a scratch party member. Never serialize menu IDs into an .sdt.
return function(mod,owner,book,rows,lend,cn,state,apply)
    local ffi=require('ffi')
    local m=mod.mem
    local d,u=m.read_u32,m.read_u16
    local function ptr(x) return tonumber(ffi.cast('uintptr_t',x)) end
    local function word(n) return ffi.string(ffi.new('uint32_t[1]',n),4) end
    local function text(zh,en,jp)
        if mod.va.en then return en end
        if not cn then zh=assert(jp) end
        local w,b=ffi.new('unsigned short[128]'),ffi.new('char[256]')
        local n=ffi.C.MultiByteToWideChar(65001,8,zh,#zh,w,128)
        local len=ffi.C.WideCharToMultiByte(cn and 936 or 932,0,w,n,b,256,nil,nil)
        assert(n>0 and len>0 and len<128)
        return ffi.string(b,len)
    end
    for _,sig in ipairs{
        'int __stdcall MultiByteToWideChar(unsigned,int,const char*,int,unsigned short*,int);',
        'int __stdcall WideCharToMultiByte(unsigned,int,const unsigned short*,int,char*,int,const char*,int*);',
        'unsigned long __stdcall GetTickCount(void);',
        'int __stdcall MoveFileExA(const char*,const char*,unsigned long);'
    } do pcall(ffi.cdef,sig) end
    local notes={
        rockfall={'召来巨岩，砸落并击飞敌人。','Drop a boulder and launch foes.','巨岩を落とし、敵を吹き飛ばす。'},
        bedrock={'以磐岩护身，强化重击和格挡反震。','Strengthen heavy attacks and counters.','強打とガード時の反撃を強化する。'},
        glass={'在前方架起一座临时的琉璃桥。','Create a temporary bridge.','前方に一時的な瑠璃の橋を架ける。'},
        quake={'震裂两侧地面，将附近敌人挑飞。','Raise rocks on both sides.','左右の地面を砕き、敵を打ち上げる。'},
        peaks={'向前升起五座岩柱，依次挑飞敌人。','Raise five pillars ahead.','前方に五本の岩柱を突き上げる。'},
        sandstorm={'卷起沙暴，持续伤害并风化敌人。','Weather foes with a moving sandstorm.','砂嵐で敵を攻撃し、風化させる。'},
        bedrock2={'强化磐岩，提升重击、反震与岩壁防护。','Stronger strikes, counters and protection.','強打、反撃、岩壁の防御を強化する。'},
        barrier={'升起一道阻挡敌人的岩壁。','Raise a wall to block enemies.','敵を通さない岩壁を作る。'},
        rockfall2={'朝同一处连砸两块巨岩，第二击震飞敌人。','Drop two boulders at the same spot.','同じ場所に二つの巨岩を落とす。'},
        gems={'每枚宝石抵挡一次攻击。首枚后每枚另耗1MP。','Block one attack per gem. Extra gems cost 1 MP.','宝石一個につき一回防御。二個目から各１ＭＰ消費。'},
        barrier2={'升起强化岩壁，阻挡敌人。','Raise a stronger wall.','より強固な岩壁で敵を阻む。'},
        peaks2={'向前升起七座岩柱，攻击更远更高。','Raise seven taller pillars ahead.','七本の高い岩柱で遠くの敵を打ち上げる。'},
        refraction={'折射光线，让全队暂时隐身。','Hide the party by bending light.','光を曲げて仲間全員の姿を隠す。'},
        sandstorm2={'卷起更大的沙暴，扩大风化范围。','Weather enemies in a larger sandstorm.','大きな砂嵐で広範囲の敵を風化させる。'},
        uchoten={'染红天空，降下剑雨，最后以巨剑落地。','Rain swords from a scarlet sky.','紅い空から剣の雨と巨大な剣を降らせる。'}
    }
    local M,ids,index,patches={},{},{},{}
    local path='user/LouiseBooks.ini'
    local group,pos,page,focus={},{},1,1
    local scratch=ffi.new('uint8_t[0xf20]')
    local slot=ptr(scratch)
    for key,desc in pairs(notes) do
        local s=assert(book[key])
        s.note=text(unpack(desc))
    end
    for i,s in ipairs(book) do
        local r=rows[i]
        ids[i]=s.hudId or s.id
        assert(not index[ids[i]] and s.note)
        index[ids[i]]=i
        group[i],pos[i]=1,i-1
        local rec=ffi.new('uint32_t[192]')
        ffi.copy(rec,s.record,768)
        rec[0],rec[0xa4/4],rec[0xa8/4]=ids[i],2,1
        ffi.copy(ffi.cast('uint8_t*',rec)+0xc4,s.note,#s.note+1)
        patches[i]={at=r.at,original=r.original,label=ffi.string(rec,#r.original)}
    end
    -- Extend capacity and iteration together. Leave ten rows visible at once.
    local function code(addr,old,new)
        assert(#old==#new)
        patches[#patches+1]={at=addr,original=old,label=new}
    end
    local char=string.char
    code(mod.va.mm_596620+0xe9,char(0x6a,10),char(0x6a,15))
    code(mod.va.mm_596620+0x21d,char(0x6a,10),char(0x6a,15))
    code(mod.va.mm_596620+0x4d5,char(0x66,0x3d,10,0),char(0x66,0x3d,15,0))
    local hint=text('选择魔法书和位置，确认后切换到该技能。F5 换书，Z 轮换。','Set a book and slot to equip a spell. F5 changes books, Z cycles spells.','魔法書と位置を選択。Ｆ５で本を変更、Ｚで魔法を切り替えます。')
    code(mod.va.mm_5956c0+0x304,word(mod.va.book_hint),word(ptr(hint)))
    local info=text('每本最多%d个魔法。左右翻页，选中占用位置可交换。F5换书。队友不会使用C书的魔法。','Up to %d spells. Left/right turns pages. F5 swaps books. Book C is manual only.','一冊に最大%d個。左右で本を選び、登録済みの魔法と交換可能。魔法書Cは手動専用。')
    code(mod.va.mm_596620+0xf0,word(mod.va.book_info),word(ptr(info)))
    local function valid(g,p)
        return (g==1 or g==2 or g==3 or g==255) and p and p>=0 and p<15
    end
    local function load()
        local f=io.open(path,'r')
        if not f then return end
        for line in f:lines() do
            local id,g,p=line:match('^(%d+)=(%d+),(%d+)$')
            local i=index[tonumber(id)]
            if i and valid(tonumber(g),tonumber(p)) then group[i],pos[i]=tonumber(g),tonumber(p) end
            local n=line:match('^selected=(%d+)$')
            if n then focus=index[tonumber(n)] or 1 end
        end
        f:close()
        page=group[focus]==255 and 1 or group[focus]
    end
    local function save()
        local tmp=path..'.tmp'
        local f=io.open(tmp,'w')
        if f then
            local lines={'[Louise]','selected='..ids[focus]}
            for i,id in ipairs(ids) do lines[#lines+1]=id..'='..group[i]..','..pos[i] end
            local ok=f:write(table.concat(lines,'\n'),'\n')
            if f:close() and ok and ffi.C.MoveFileExA(tmp,path,9)~=0 then return end
        end
        mod.log('Spellbook write failed',path)
    end
    -- Only known spells occupy menu slots. Keep locked spells out of the way
    -- when using the same layout with a different level or unlock setting.
    local function normalize()
        local used={{},{},{}}
        for i,g in ipairs(group) do
            if g~=255 then
                local t=used[g]
                if t[pos[i]] then
                    for p=0,14 do if not t[p] then pos[i]=p break end end
                end
                t[pos[i]]=true
            end
        end
    end
    load()
    normalize()
    function M.automatic(k) return group[k]==1 or group[k]==2 end
    local active={}
    function M.refresh(pick,announce)
        local n,old=state()
        if pick then focus=pick page=group[pick]
        elseif old then focus=index[old.hudId or old.id] end
        if page==255 then page=1 end
        active={}
        for step=1,3 do
            for i=1,n do if group[i]==page then active[#active+1]=i end end
            if #active>0 then break end
            page=page%3+1
        end
        table.sort(active,function(i,j) return pos[i]<pos[j] end)
        local list,selected={},1
        for j,i in ipairs(active) do
            list[j]=book[i]
            if i==focus then selected=j end
        end
        focus=active[selected] or 1
        apply(list,selected,announce)
        mod.log('Spellbook',page,#list,'selected',ids[focus])
    end
    local editing,pick
    local at=slot+0xb7c
    local function finish(n)
        for i=1,n do
            local p=at+(i-1)*12
            if d(p)~=ids[i] or not valid(d(p+4),u(p+8)) then
                mod.log('Spellbook invalid row',i)
                return
            end
        end
        local changed=false
        for i=1,n do
            local p=at+(i-1)*12
            local g,k=d(p+4),u(p+8)
            if group[i]~=g or pos[i]~=k then changed=true end
            group[i],pos[i]=g,k
        end
        if pick and group[pick]==255 then pick=nil end
        if changed or pick then
            normalize()
            M.refresh(pick,true)
            save()
        end
    end
    -- Only the confirmed position path calls member_skill_at for this copy.
    -- Even confirming an unchanged slot should equip that spell.
    local confirmed
    assert(mod.hook.typed(mod.va.member_skill_at,'uint32_t __thiscall(uint32_t,uint32_t,int,int)',{
        pre=function(c)
            if editing and c.args[2]==slot+0xa30 then confirmed=true end
        end
    }))
    assert(mod.hook.typed(mod.va.mm_596620,'int __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int)',{
        pre=function(c)
            if c.args[2]==slot then
                confirmed=false
                c.i=index[d(c.args[3])]
                c.was=m.read_bytes(c.args[3],12)
            end
        end,
        post=function(c)
            if c.i and (confirmed or c.was~=m.read_bytes(c.args[3],12)) then pick=c.i end
        end
    }))
    assert(mod.hook.typed(mod.va.mm_5956c0,'int __thiscall(uint32_t,uint32_t,int,int,int)',{
        pre=function(c)
            local src=c.args[2]
            if src==0 or editing or d(src+0xa10)~=owner or d(src+4)~=50010 then return end
            local n=state()
            ffi.copy(scratch,ffi.cast('const void*',src),0xa30+0x4ec)
            m.write_u16(slot+0xb78,n)
            for i=1,n do
                local p=at+(i-1)*12
                m.write_u32(p,ids[i])
                m.write_u32(p+4,group[i])
                m.write_u32(p+8,pos[i])
            end
            if not lend(patches) then
                mod.log('Spellbook incompatible menu')
                c.blocked,c.ret=true,11
                return
            end
            c.args[2],c.n,editing,pick=slot,n,true,nil
            mod.log('Louise menu',c.args[3],n,#hint+#info)
        end,
        post=function(c)
            if not c.n then return end
            for _,r in ipairs(patches) do assert(m.patch(r.at,r.original)) end
            editing=false
            if c.args[3]~=0 then finish(c.n) end
        end
    }))
    local last={}
    function M.input(actor)
        if editing then return end
        local st=d(actor+0x760)
        if st==0 or d(st-0x20)~=owner then return end
        local input=d(st-0xa30)
        if input==0 then return end
        local now=tonumber(ffi.C.GetTickCount())
        local ring=ffi.cast('uint32_t*',input)
        for j=3,66 do
            local e=ffi.cast('uint32_t*',ring[j])
            if e~=nil then
                local id=e[0]
                if (id==10 or (id>=24 and id<=33)) and e[2]==1 and last[id]~=e[1] and (now-e[1])%4294967296<100 then
                    last[id]=e[1]
                    if id==10 then
                        page=page%3+1
                        M.refresh(nil,true)
                    elseif active[id-23] then M.refresh(active[id-23],true)
                    else return end
                    mod.game.sound.play(0)
                    return
                end
            end
        end
    end
    return M
end
