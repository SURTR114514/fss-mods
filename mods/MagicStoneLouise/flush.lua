-- The two places where the game empties its draw list: the live frame, and the
-- picture it takes as the backdrop of a menu. Several of Louise's effects stand
-- in front of it. The one with the highest rank is called and passes it on.
return function(mod)
    if package.loaded.louiseFlush then return package.loaded.louiseFlush end
    local m,floor=mod.mem,math.floor
    local F={flush=mod.va.gfx_pool_flush}
    F.next=F.flush            -- what the highest one hands the list to
    local entries={}
    local sites={}
    for _,at in ipairs({mod.va.field_flush,mod.va.menu_flush}) do
        local own=m.read_bytes(at,5)
        assert(own:byte(1)==0xe8 and (at+5+m.read_i32(at+1))%4294967296==F.flush,'unexpected draw-list call')
        sites[#sites+1]={at=at,own=own,now=own}
    end
    function F.add(name,entry,rank) entries[name]={entry=entry,rank=rank,on=false} end
    -- Returns false, with nothing changed, if another mod owns a call by now.
    function F.route(name,on)
        local e=entries[name]
        if e.on==on then return true end
        e.on=on
        local top
        for _,v in pairs(entries) do if v.on and (not top or v.rank>top.rank) then top=v end end
        for k,s in ipairs(sites) do
            local want=s.own
            if top then
                local rel=(top.entry-s.at-5)%4294967296
                want=string.char(0xe8,rel%256,floor(rel/256)%256,floor(rel/65536)%256,floor(rel/16777216))
            end
            if s.now~=want then
                if m.read_bytes(s.at,5)~=s.now or not m.patch(s.at,want) then
                    mod.log('Draw call refused',name,k,on)
                    for j=1,k-1 do if sites[j].was then m.patch(sites[j].at,sites[j].was) sites[j].now=sites[j].was end end
                    e.on=not on
                    return false
                end
                s.was,s.now=s.now,want
            else s.was=nil end
        end
        return true
    end
    package.loaded.louiseFlush=F
    return F
end
