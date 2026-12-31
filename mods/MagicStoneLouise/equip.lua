-- What Louise may wear. The game decides by member id and knows only its own four, so
-- she fits nothing. She borrows Stella's daggers and everything the two mages can wear:
-- weapon, body, hands or cape, accessory. Clothes and hair clips (places 5 and 6) are her own, costume.lua; the others'
-- uniforms and ribbons stay out. Socks and boots are shared by all. Stella's own relic stays out too.
return function(mod,louise,costume)
    local m=mod.mem
    local d,u,b=m.read_u32,m.read_u16,m.read_u8
    local E={}
    local WHO={[1]=true,[3]=true,[6]=true}   -- item +0x7c: all three, both mages, Stella
    function E.fits(item)
        local place,who=d(item+0x78),d(item+0x7c)
        if place>=5 then return place<=6 and who==costume.who or (place==7 or place==8) and who==9 end
        -- 火怜遗物 is the only body piece of Stella's own. Found ones carry other ids (910xxx), so go by kind.
        return place>=1 and place<=4 and WHO[who]==true and not (place==2 and who==6)
    end
    local function find(room)
        for n=0,7 do
            local p=d(room+0x4030+4*n)
            if p~=0 and d(p+0xa10)==louise then return p end
        end
    end
    local function here(slot) local s=slot and d(slot+0x9e4) return s==1 or s==2 end

    -- Room +0x2010: 16 bytes for each thing carried, +0 id, +4 who wears it, +0xc its row.
    local function wear(room,id)
        local n=u(room+0x4010)
        for k=0,n-1 do
            local at=room+0x2010+16*k
            local row=d(at+0xc)
            if d(at)==id and d(at+4)==0 and b(at+10)==0 and row~=0 and E.fits(row) then
                for j=0,n-1 do
                    local o=room+0x2010+16*j
                    if d(o+4)==louise and d(d(o+0xc)+0x78)==d(row+0x78) then m.write_u32(o+4,0) end
                end
                m.write_u32(at+4,louise)
                return true
            end
        end
        return false
    end
    local refresh=require('ffi').cast('void (__thiscall *)(uint32_t,int)',mod.va.room_stats_refresh)
    -- What she wore when she left: slot +0x9e8 the count, +0x9ec the ids.
    function E.list(slot)
        local t={}
        for k=0,math.min(16,u(slot+0x9e8))-1 do t[#t+1]=d(slot+0x9ec+4*k) end
        return t
    end
    -- Put a list back on her. Returns how many are no longer in the bag.
    function E.dress(room,slot,list,hp,mp)
        local lost=0
        for _,id in ipairs(list) do if not wear(room,id) then lost=lost+1 end end
        refresh(room,1)
        -- Without the clothes the greatest HP and MP were lower for a moment.
        local st,i=slot+0xa30,m.read_i32
        local function back(cur,base,was)
            local top=i(st+base[1])+i(st+base[2])+i(st+base[3])
            if was and i(st+cur)<math.min(was,top) then m.write_u32(st+cur,math.min(was,top)) end
        end
        back(0x54,{0x58,0x84,0x9c},hp)
        back(0x5c,{0x60,0x88,0xa0},mp)
        return lost
    end

    local typed=assert(mod.hook and mod.hook.typed,'typed hooks unavailable')
    assert(d(mod.va.item_fits)==0x0a10898b and d(mod.va.menu_item_fits)==0x560c498b,'unexpected fitting check')
    -- Bag and shop.
    assert(typed(mod.va.item_fits,'int __thiscall(uint32_t,uint32_t)',{pre=function(c)
        if d(c.args[1]+0xa10)==louise then c.blocked,c.ret=true,E.fits(c.args[2]) and 1 or 0
        elseif d(c.args[2]+0x7c)==costume.who then c.blocked,c.ret=true,0 end
    end}))
    assert(typed(mod.va.menu_item_fits,'int __thiscall(uint32_t,uint32_t,uint32_t)',{pre=function(c)
        if c.args[2]~=louise then
            if d(c.args[3]+0x7c)==costume.who then c.blocked,c.ret=true,0 end
            return
        end
        c.blocked,c.ret=true,here(find(d(c.args[1]+0xc))) and E.fits(c.args[3]) and 1 or 0
    end}))
    -- Both ways back into the party carry their own copy of the check, and empty the list.
    local function back(at,sig,roomOf)
        assert(typed(at,sig,{
            pre=function(c)
                if c.args[2]~=louise then return end
                local room=roomOf(c.args[1])
                local slot=room~=0 and find(room)
                if here(slot) and u(slot+0x9e8)>0 then
                    c.louise={room,slot,E.list(slot),m.read_i32(slot+0xa84),m.read_i32(slot+0xa8c)}
                end
            end,
            post=function(c)
                local t=c.louise
                if not t or u(t[2]+0x9e8)~=0 or d(t[2]+0x9e4)~=1 then return end
                local lost=E.dress(unpack(t))
                mod.log('dressed again',#t[3]-lost,'lost',lost)
            end
        }))
    end
    back(mod.va.room_member_join,'int __thiscall(uint32_t,uint32_t,uint32_t,uint32_t)',function(this) return this end)
    back(mod.va.si_41d4a0,'int __thiscall(uint32_t,uint32_t,uint32_t)',function(this) return d(this+8) end)
    mod.log('Equipment ready')
    return E
end
