-- Louise's spell book. A selected entry is captured at the start of a chant.
-- New rows belong to the live actor only, never the save or AI tables.
return function(mod,louise)
    local ffi=require('ffi')
    local game,m=mod.game,mod.mem
    local u,d=m.read_u16,m.read_u32
    local S,book,records={}, {}, {}
    local selected,showName,refused=1,0,0
    local known,settled,menu
    local active={}
    local floor=math.floor
    local cn=mod.va.zh
    local jp=assert(loadfile(mod.dir..'japanese.lua'))().spells
    local function register(key,s)
        assert(not book[key] and #book<15 and s.rate>0 and s.cost>0)
        s.address=tonumber(ffi.cast('uintptr_t',s.record))
        s.label=cn and s.zh or mod.va.en and s.en or assert(jp[key])
        ffi.copy(ffi.cast('uint8_t*',s.record)+4,s.label,#s.label+1)
        records[s.address]=s
        s.voiceKey=key
        book[key]=s
        book[#book+1]=s
    end
    -- 岩石落 / 岩石落Ⅱ: one boulder, or two on the same spot. See rockfall.lua.
    local rockfall,rockfall2=assert(loadfile(mod.dir..'rockfall.lua'))()(mod)
    register('rockfall',rockfall)
    -- 磐岩加护: shares 岩石落's action id; its own row, cost and HUD id.
    local bedrock,bedrock2=assert(loadfile(mod.dir..'bedrock.lua'))()(mod,book.rockfall)
    register('bedrock',bedrock)
    -- 琉璃桥: temporary one-way floor over a gap. See glassbridge.lua.
    register('glass',assert(loadfile(mod.dir..'glassbridge.lua'))()(mod,book.rockfall))
    local storm=assert(loadfile(mod.dir..'sandstorm.lua'))()(mod,book.rockfall)
    -- 土崩瓦解: rock bursts out of the ground to both sides. See quake.lua.
    register('quake',assert(loadfile(mod.dir..'quake.lua'))()(mod,book.rockfall,storm.sandstorm.terrain))
    -- 叠峰: five leaning columns, one after another, in front of her. See peaks.lua.
    register('peaks',assert(loadfile(mod.dir..'peaks.lua'))()(mod,book.rockfall,storm.sandstorm.terrain,book.quake.quake.camera))
    -- 沙暴: a tornado that wanders for six seconds and leaves 风化 behind. See sandstorm.lua.
    register('sandstorm',storm)
    register('bedrock2',bedrock2)
    -- 障壁 / 障壁Ⅱ: a slab of rock that only foes run into. See barrier.lua.
    local barrier,barrier2=assert(loadfile(mod.dir..'barrier.lua'))()(mod,book.rockfall,book.glass)
    register('barrier',barrier)
    register('rockfall2',rockfall2)
    -- 五光十色: up to seven stones, each takes one blow for her. See gems.lua.
    register('gems',assert(loadfile(mod.dir..'gems.lua'))()(mod,book.rockfall,louise))
    register('barrier2',barrier2)
    register('peaks2',assert(loadfile(mod.dir..'peaks.lua'))()(mod,book.rockfall,storm.sandstorm.terrain,book.quake.quake.camera,2))
    -- 折射: a minute out of sight for the whole party. See refraction.lua.
    register('refraction',assert(loadfile(mod.dir..'refraction.lua'))()(mod,book.rockfall,louise))
    -- The rocks stand in the draw list between these two.
    book.quake.quake.attach(assert(package.loaded.louiseFlush))
    book.peaks.peaks.attach(package.loaded.louiseFlush)
    book.peaks2.peaks.attach(package.loaded.louiseFlush)
    rockfall.rockfall.attach(package.loaded.louiseFlush,storm.sandstorm.terrain,book.quake.quake.camera,book.peaks.peaks)
    register('sandstorm2',assert(loadfile(mod.dir..'sandstorm.lua'))()(mod,book.rockfall,storm.sandstorm))
    -- 有顶天变: thirty seconds of swords under a scarlet sky. See uchoten.lua.
    register('uchoten',assert(loadfile(mod.dir..'uchoten.lua'))()(mod,book.rockfall))
    -- The level each spell is learned at. The book is in the same order, so what she
    -- knows is always its first `known` entries.
    local LEARN={rockfall=1,bedrock=1,glass=4,quake=7,peaks=9,sandstorm=11,bedrock2=12,
        barrier=13,rockfall2=14,gems=15,barrier2=17,peaks2=19,refraction=20,sandstorm2=21,uchoten=23}
    do
        local before,count=0,0
        for key,lv in pairs(LEARN) do assert(book[key],key).level=lv count=count+1 end
        assert(count==#book)
        for _,s in ipairs(book) do assert(s.level>=before) before=s.level end
    end
    known=#book
    -- Called on every frame with her level. Nothing is taken away in mid-chant.
    function S.learn(level,all,chanting)
        local n=0
        for _,s in ipairs(book) do if all or s.level<=level then n=n+1 end end
        if n==known and settled then return end
        if n<known and chanting then return end
        mod.log('Spells known',n,'of',#book,'level',level)
        known,settled=n,true
        menu.refresh()
    end
    function S.known() return known,selected end
    function S.current() return active[selected] or book[1] end
    function S.refuse() refused=30 end
    function S.spell(key) return book[key] end
    function S.isSpell(addr) return records[addr]~=nil end

    -- The game keeps the pre/post combat snapshots until F1 is dismissed.
    -- Render Louise's actual unlocks from those levels, independently of page
    -- assignments. Never lend a skill row or change the member while it saves.
    -- Use the SE list APIs used by the loader's own Options pages.
    local addRow=ffi.cast('int (__thiscall *)(uint32_t,int,int)',assert(mod.sym.va('ui_list_add')))
    local setText=ffi.cast('void (__thiscall *)(uint32_t,int,int,const char*)',assert(mod.sym.va('ui_list_text')))
    local function titleOf(win)
        local controls=d(win+0x48)
        if controls==0 then return end
        local title=d(controls)
        if title==0 or d(title+12)~=32 or d(title+16)~=7 then return end
        local rows=d(title+0x17c)
        local cell=rows~=0 and d(rows+12) or 0
        local text=cell~=0 and d(cell) or 0
        if text==0 or u(text+8)>80 or d(text)==0 then return end
        local str={}
        for j=0,u(text+8)-1 do str[j+1]=m.read_cstr(d(text)+36*j,3) end
        return table.concat(str)
    end
    local pages
    local function showPage(p)
        local start=4*(p.page-1)
        for j=1,4 do
            local item=p.items[start+j]
            setText(p.list,j-1,0,item and item.label or ' ')
        end
        setText(p.heading,0,0,p.caption..'  '..p.page..'/'..p.total)
        p.since=tonumber(ffi.C.GetTickCount())
        mod.log('Learned page',p.page,p.total)
    end
    -- Only unusually long unacknowledged sequences need another page.
    -- The stock list has four rows. Keep the original focus and controls.
    function S.turnLearnedPage()
        local p=pages
        if not p then return end
        -- The entrance animation pushes a temporary window and removes another.
        -- Match the live window by identity before accessing either control.
        if d(p.slot+8)~=1 or d(p.slot+0xa10)~=louise then pages=nil return end
        local count,windows=u(p.mgr+6),d(p.mgr)
        if not count or count<1 or count>u(p.mgr+4) or windows==0 then pages=nil return end
        local live=false
        for i=0,count-1 do
            if d(windows+4*i)==p.panel then live=true break end
        end
        if not live or d(p.panel+72)~=p.controls or d(p.controls+4)~=p.list or d(p.controls)~=p.heading
            or d(p.panel+4)~=1 or u(p.panel+78)~=2 then
            pages=nil
            return
        end
        if (tonumber(ffi.C.GetTickCount())-p.since)%4294967296>=3000 then
            p.page=p.page%p.total+1
            showPage(p)
        end
    end
    function S.learnedPanel(grid,slot,name)
        pages=nil
        local win=d(grid)
        if win==0 or d(win+20)~=480 or d(win+24)~=372 or u(win+78)~=5 then return end
        local title=titleOf(win)
        if not title or not title:find(name,1,true) then return end
        local mgr=d(win)
        if mgr==0 then return end
        local count=u(mgr+6)
        if count<2 or count>u(mgr+4) or d(mgr)==0 then return end
        local top=d(mgr)+4*(count-1)
        if d(top-4)~=win then return end
        local panel=d(top)
        if panel==0 or d(panel+20)~=256 or d(panel+24)~=192 or u(panel+78)~=2 or d(panel+72)==0 then return end
        local list=d(d(panel+72)+4)
        if list==0 or d(list)~=panel or d(list+12)~=40 or d(list+16)~=48 then return end
        local h=d(list+0x174)
        if h==0 or d(h+4)~=4 or d(h+8)~=1 or d(h+16)~=0 then return end
        local function level(p) return d(p+0xdc)+d(p+0xe4) end
        local first,last=level(slot+12),level(slot+0x4f8)
        if first<1 or last>23 or first>=last then return end
        local items={}
        for _,spell in ipairs(book) do
            if spell.level>first and spell.level<=last then
                items[#items+1]=spell
            end
        end
        for j=1,math.min(#items,4) do
            local row=addRow(list,0,0)
            if row~=j-1 then return end
            setText(list,row,0,items[j].label)
        end
        for j,item in ipairs(items) do mod.log('Learned spell',item.voiceKey,first,last,j-1) end
        if #items>4 then
            local caption=titleOf(panel)
            if not caption then return end
            pages={page=1,total=math.ceil(#items/4),items=items,caption=caption,
                slot=slot,mgr=mgr,panel=panel,
                controls=d(panel+72),heading=d(d(panel+72)),list=list}
            showPage(pages)
        end
    end

    -- Three original Stella records and the selected spell in the actor's
    -- runtime array, never the persistent party skill list. The actor can
    -- be rebuilt after a warp, and retail can refresh the usable flags.
    local find=ffi.cast('uint32_t (__thiscall *)(uint32_t,int)',mod.va.char_skill_find)
    local catalog=mod.va.skill_table
    local function slot(a,id,template)
        local p=find(a,id)
        if p==0 then
            local n=u(a+0xc764)
            if n>=64 then return end
            p=a+0x764+n*0x300
            ffi.copy(ffi.cast('void*',p),ffi.cast('void*',template),0x300)
            m.write_u32(p+0x2fc,1)
            m.write_u16(a+0xc764,n+1)
        end
        if d(p+0x2f8)~=1 then m.write_u32(p+0x2f8,1) end
        return p
    end
    -- The command executor searches the live actor by action id. AI choices
    -- never change the human's focus, page, HUD or persistent skill array.
    function S.allowed(key)
        local s=book[key]
        if not settled or not s then return false end
        for k=1,known do if book[k]==s then return menu.automatic(k) end end
        return false
    end
    function S.prepare(a,b,id,spell)
        if u(b+72)~=0 or u(a+0xc764)>64 then return false end
        if spell then
            local p=slot(a,id,spell.address)
            if not p then return false end
            ffi.copy(ffi.cast('void*',p),spell.record,0x2f8)
            return p
        end
        return id>=10301 and id<=10303 and slot(a,id,catalog+(12+id-10301)*768)~=nil
    end
    local combos=ffi.new('uint32_t[8][16]',{
        {1,10301,3,2,10,300,210,0,8,3,0,0,0,2,0,0},
        {1,10301,1,2,10,300,210,0,8,1,0,0,0,2,0,0},
        {1,10301,0,2,10,300,210,0,8,5,0,0,0,2,0,0},
        {1,10302,4,2,10,300,210,0,8,6,0,0,0,2,0,0},
        {1,10302,0,0, 0,400,  0,0,8,0,0,0,0,1,1,0},
        {1,10303,0,1,10,200,200,40,6,3,0,0,0,2,0,0},
        {1,10303,2,1,10,200,200,40,5,3,0,0,0,2,0,0},
        -- The melee host uses type 3 for its selected long-press spell.
        -- This is looked up by 4766c0 before the regular combo scanner.
        {1,0,0,3,0,0,0,0,0,0,0,0,0,1,0,0}
    })
    local saved=ffi.new('uint8_t[?]',4+ffi.sizeof(combos))
    for j=0,2 do assert(d(catalog+(12+j)*768)==10301+j) end
    function S.enterInput(ctx,a)
        local body=d(a+0x40)
        if body~=0 and u(body+72)~=book[1].id then menu.input(a) end
        local spell=S.current()
        if u(a+0xc764)>60 and find(a,spell.id)==0 then return end
        local orb=slot(a,10301,catalog+12*768)
        local smash=slot(a,10302,catalog+13*768)
        local hop=slot(a,10303,catalog+14*768)
        local cast=slot(a,spell.id,spell.address)
        if refused>0 then refused=refused-1 end
        if not (orb and smash and hop and cast) then return end
        -- Both entries share one runtime row. Load the selected spell's
        -- cost, charge rate and label, never while a chant is running.
        local b=d(a+0x40)
        if b~=0 and u(b+72)~=spell.id and m.read_bytes(cast,0x2f8)~=ffi.string(spell.record,0x2f8) then
            ffi.copy(ffi.cast('void*',cast),spell.record,0x2f8)
        end
        -- Conditions point at the same rows the integrator will use.
        -- Their native pose checks govern which edges the combo consumes.
        for j=0,2 do combos[j][15]=orb end
        combos[3][15],combos[4][15]=smash,smash
        combos[5][15],combos[6][15]=hop,hop
        combos[7][1],combos[7][15]=spell.id,cast
        local addr=ffi.cast('uint8_t*',a+0x148bc)
        ffi.copy(saved,addr,ffi.sizeof(saved))
        ffi.copy(addr+4,combos,ffi.sizeof(combos))
        -- After a refusal, held X stops asking for the spell for a moment.
        m.write_u16(a+0x148bc,(refused>0 or #active==0) and 7 or 8)
        ctx.louiseTable=true
    end
    -- The host must remain 50010 for the type-3 held-X lookup. Translate
    -- only its queued draw / sheathe, after retail has resolved the binding,
    -- tap duration and cancel priority. Use the same action request as the
    -- two mages (475330 -> 439aa0), before either weapon form is installed.
    local request=ffi.cast('void (__thiscall *)(uint32_t,uint32_t,int,int,int,uint32_t)',mod.va.beh_479e40)
    function S.leaveInput(a,b)
        ffi.copy(ffi.cast('uint8_t*',a+0x148bc),saved,ffi.sizeof(saved))
        local cmd=a+0x14874
        local act=u(cmd+20)
        if (act~=3 and act~=4) or u(cmd+28)~=210 then return end
        request(a,cmd,0,0,0,0)
        local action=u(b+72)
        if action==S.current().id or action==8 or d(cmd+16)==15 then return end
        if #active==0 then return end
        selected=selected%#active+1
        showName=180
        if action==10 then
            -- An additional tap replays the inner leaves with the book open.
            m.write_u16(b+88,2)
        else
            request(a,cmd,10,100,0,0)
        end
        if book.bedrock.buff.active(a) then book.bedrock.cue('switch')
        else game.sound.play(0) end
    end

    -- Every cast still running, oldest first: a second one never cuts the first short.
    local live={}
    local function drop(k)
        local e=table.remove(live,k)
        if e.spell.over then e.spell.over(e) end
    end
    function S.clear() while live[1] do drop(#live) end showName=0 end
    function S.forget() settled=nil end
    local function matches(q,a,b,w)
        if q.a~=a or q.b~=b or not w or q.room~=w.room or q.grid~=d(w.world+0x1048) then return false end
        local map=game.map.get()
        return map and map.area==q.area
    end
    local REVEAL={}
    for _,key in ipairs({'rockfall','rockfall2','sandstorm','sandstorm2','quake','peaks','peaks2','uchoten'}) do REVEAL[book[key]]=true end
    function S.launch(q)
        if not matches(q,q.a,q.b,game.roster.world()) then return end
        local e={a=q.a,b=q.b,room=q.room,grid=q.grid,area=q.area,spell=q.spell,t=0}
        q.spell.aim(e,q.ai)
        live[#live+1]=e
        q.spell.launch(e)
        mod.voice.launch(q)
        if REVEAL[q.spell] then
            book.refraction.refraction.reveal(louise,'spell')
        end
    end
    function S.step(a,b)
        if showName>0 then showName=showName-1 end
        if not live[1] then return end
        local w=game.roster.world()
        for k=#live,1,-1 do
            local e=live[k]
            if not matches(e,a,b,w) then drop(k)
            else
                e.t=e.t+1
                if e.t>e.spell.duration then drop(k) else e.spell.step(e) end
            end
        end
    end
    function S.draw(a,w,rl)
        if not live[1] then return end
        for k=#live,1,-1 do if not matches(live[k],a,d(a+0x40),w) then drop(k) end end
        if rl==0 or d(rl+20)~=0 or u(rl+44)~=0 or d(w.world+0x3760)~=0 then return end
        local cam=game.camera.get()
        if cam then for _,e in ipairs(live) do e.spell.draw(e,cam) end end
    end

    -- Both ribbons use the JP executable's bank 61, not the party portraits.
    -- Keep the stock atlas intact. Private slots are bound only during the
    -- corresponding native draw. No status is applied to a real character.
    local sprites=game.sprites
    local drawBank=mod.va.icon_bank
    local native=sprites.bank(mod.va.bank.icons)
    assert(native.cell_w==32 and native.cell_h==32 and native.res==21002 and d(drawBank)==native.slot)
    local atlas=assert(sprites.sheet(mod.va.bank.icons))
    assert(atlas.w==512 and atlas.h==256)
    local paint=assert(loadfile(mod.dir..'ward_icons.lua'))()
    local paintRock=assert(loadfile(mod.dir..'rock_icon.lua'))()
    local paintGlass=assert(loadfile(mod.dir..'glass_icon.lua'))()
    local paintBarrier,paintBarrier2=assert(loadfile(mod.dir..'barrier_icon.lua'))()
    local paintUchoten=assert(loadfile(mod.dir..'uchoten_icon.lua'))()
    local paintGlassy,paintHidden=assert(loadfile(mod.dir..'refraction_icon.lua'))()
    local paintGems=assert(loadfile(mod.dir..'gems_icon.lua'))()
    local paintQuake=assert(loadfile(mod.dir..'quake_icon.lua'))()
    local paintPeaks=assert(loadfile(mod.dir..'peaks_icon.lua'))()
    local second=assert(loadfile(mod.dir..'level2_icons.lua'))()
    local paintSand=assert(loadfile(mod.dir..'sandstorm_icon.lua'))()
    -- effects: {frame, painter} pairs that stand in for unused original icons
    local function privateSheet(effects)
        local sheet=sprites.image(512,288,atlas.pal)
        ffi.copy(sheet.px,atlas.px,512*256)
        paint(sheet,0,256,false)
        paintRock(sheet,32,256)
        paintGlass(sheet,64,256)
        paintBarrier(sheet,96,256)
        paintBarrier2(sheet,128,256)
        paintUchoten(sheet,160,256)
        paintSand(sheet,192,256)
        paintGlassy(sheet,224,256)
        paintGems(sheet,256,256)
        paintQuake(sheet,288,256)
        paintPeaks(sheet,320,256)
        second.rock2(sheet,352,256)
        second.ward2(sheet,384,256)
        second.peak2(sheet,416,256)
        second.sand2(sheet,448,256)
        for _,e in ipairs(effects or {}) do
            local x,y=e[1]%16*32,floor(e[1]/16)*32
            sheet:fill(x,y,32,32,0)
            e[2](sheet,x,y,true)
        end
        return sprites.bank(assert(sprites.new_bank{like=mod.va.bank.icons,image=sheet})).slot,sheet
    end
    local sheets={icons=nil}
    local skillBank,iconSheet=privateSheet()
    sheets.icons=iconSheet
    local function restoreBank(ctx)
        if ctx.wardBank and d(drawBank)==ctx.wardBank then m.write_u32(drawBank,native.slot) end
    end
    -- Timed effect rows reference fixed frames. Pick one that is NOT in
    -- this draw list, so original effects and their meters remain untouched.
    local timed={2,3,5,7,8,10,11,12,13,14,15,16,17}
    local effectSlots={}
    local function frameFor(id) return u(mod.va.icon_rows+140*id) end
    local ward=book.bedrock
    local veil=book.refraction.refraction
    -- Louise's own states: painter, full length, ticks left on an actor.
    local states={
        {paint=paint,full=ward.T.duration,left=function(a) return ward.buff.remaining(a,1) end},
        {paint=paintHidden,full=veil.T.duration,left=function(a) return veil.remaining(a) end},
        {paint=second.ward2,full=ward.T.duration,left=function(a) return ward.buff.remaining(a,2) end},
    }
    -- One unused id for every state in `want`, and the sheet that shows them.
    local function choose(list,count,want)
        local ids,effects,key,taken={},{},'',{}
        for _,n in ipairs(want) do
            for _,id in ipairs(timed) do
                local frame=frameFor(id)
                local free=not taken[frame]
                for j=0,count-1 do
                    if frameFor(u(list+0x24+20*j))==frame then free=false break end
                end
                if free then
                    taken[frame]=true
                    ids[#ids+1],effects[#effects+1]=id,{frame,states[n].paint}
                    key=key..n..':'..id..' '
                    break
                end
            end
        end
        if #ids<#want then return end
        if not effectSlots[key] then effectSlots[key]=privateSheet(effects) end
        return ids,effectSlots[key]
    end
    assert(frameFor(2)==92 and d(mod.va.icon_flags+280)==1)
    choose(0,0,{1}) choose(0,0,{2}) choose(0,0,{1,2}) choose(0,0,{3}) choose(0,0,{2,3})
    local status=ffi.new('uint8_t[0x190]')
    local statusPtr=tonumber(ffi.cast('uintptr_t',status))
    assert(mod.hook.typed(mod.va.draw_status,'int __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int,int)',{
        pre=function(ctx)
            local z=ctx.args
            if z[4]==0 or z[5]<1 or z[5]>2 or d(drawBank)~=native.slot then return end
            local want={}
            for n,s in ipairs(states) do if s.left(z[3])>0 then want[#want+1]=n end end
            if #want==0 then return end
            local count=d(z[4]+0x18c)
            if count+#want>13 then return end -- filled column, no visible space
            local ids,slot=choose(z[4],count,want)
            if not ids then return end
            ffi.copy(status,ffi.cast('void*',z[4]),0x190)
            for k,n in ipairs(want) do
                local entry=ffi.cast('uint16_t*',status+0x24+20*(count+k-1))
                ffi.fill(entry,20)
                entry[0],entry[1],entry[2],entry[4]=ids[k],states[n].left(z[3]),states[n].full,1000
            end
            ffi.cast('uint32_t*',status)[0x18c/4]=count+#want
            z[4],ctx.wardBank=statusPtr,slot
            m.write_u32(drawBank,slot)
        end,
        post=restoreBank
    }))
    mod.log('Ward icons ready 32x32')
    mod.log('Rockfall icon ready 32x32')
    mod.log('Glass icon ready 32x32')
    mod.log('Barrier icons ready 32x32')
    mod.log('Uchoten icon ready 32x32')
    mod.log('Sandstorm icon ready 32x32')
    mod.log('Refraction icons ready 32x32')
    mod.log('Gems icon ready 32x32')
    mod.log('Quake icon ready 32x32')
    mod.log('Peaks icon ready 32x32')
    mod.log('Second level icons ready 32x32')

    -- The native ribbon reads a mage view, the selected party slot and a
    -- fixed inlined skill catalog. Use the same order as Z and X. This does not
    -- change the real actor's class or the party member used for saving.
    local view=ffi.new('uint32_t[?]',0x148bc/4)
    local member=ffi.new('uint32_t[?]',0x14c/4+3*#book)
    view[0x1d4/4],view[0x148b8/4]=50011,1
    member[0x144/4],member[0x148/4]=1,#book
    -- The JP renderer walks the catalog inline twice. Borrow only non-menu
    -- rows near its tail for the duration of this draw, in catalog order,
    -- and keep the terminator intact. A row in use by a real skill is skipped.
    assert(d(catalog+81*768)==134 and d(catalog+82*768)==0,'unexpected HUD skill table')
    local rows={}
    for n=81,1,-1 do
        if #rows<#book and d(catalog+n*768+0xa8)==0 then table.insert(rows,1,{n=n,at=catalog+n*768}) end
    end
    assert(#rows==#book,'occupied HUD skill rows')
    for j,s in ipairs(book) do
        local k=0x14c/4+(j-1)*3
        local hud=s.hudId or s.id
        member[k],member[k+1],member[k+2]=hud,1,j-1
        local id=string.char(hud%256,floor(hud/256)%256,floor(hud/65536)%256,floor(hud/16777216))
        local r=rows[j]
        r.label=id..ffi.string(s.record,r.n==81 and 0x2d8 or 768):sub(5)
        r.original=assert(m.read_bytes(r.at,#r.label))
    end
    mod.log('HUD rows',rows[1].n,rows[#rows].n)
    local ribbon=assert(loadfile(mod.dir..'ribbon.lua'))()(mod,rows)
    local function lend(list)
        for _,r in ipairs(list) do if m.read_bytes(r.at,#r.label)~=r.original then return false end end
        for j,r in ipairs(list) do
            if not m.patch(r.at,r.label) then
                for k=1,j-1 do assert(m.patch(list[k].at,list[k].original)) end
                return false
            end
        end
        return true
    end
    -- Keep the progression table and the current, ordered spell bar separate.
    menu=assert(loadfile(mod.dir..'spellbooks.lua'))()(mod,louise,book,rows,lend,cn,
        function() return known,active[selected] end,
        function(list,index,announce)
            active,selected=list,index
            if announce then showName=180 end
            for j,s in ipairs(list) do
                local k=0x14c/4+(j-1)*3
                member[k],member[k+1],member[k+2]=s.hudId or s.id,1,j-1
            end
        end)
    menu.refresh()
    assert(mod.hook.typed(mod.va.draw_ribbon,'int __thiscall(uint32_t,uint32_t,uint32_t,uint32_t,int,int,int,int)',{
        pre=function(ctx)
            local z=ctx.args
            if z[5]==0 or z[3]==0 or d(z[3]+0x1d8)~=louise then return end
            if #active==0 then return end
            local list,left=ribbon.plan(#active,z[6])
            if d(drawBank)==native.slot and lend(list) then
                ctx.lent,ctx.wardBank=list,skillBank
                member[0x148/4]=#active
                m.write_u32(drawBank,skillBank)
                if left then left(z[5],selected,active,sheets) end
                member[0x13c/4]=selected-1
                if showName>0 then z[7]=1 end
                z[3],z[4]=tonumber(ffi.cast('uintptr_t',view)),tonumber(ffi.cast('uintptr_t',member))
            end
        end,
        post=function(ctx)
            restoreBank(ctx)
            if ctx.lent then for _,r in ipairs(ctx.lent) do assert(m.patch(r.at,r.original)) end end
        end
    }))
    return S
end

