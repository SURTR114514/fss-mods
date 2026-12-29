-- 琉璃桥 artwork: thin clear glass. One character is one pixel, "." is
-- transparent. No outline: a lit upper rim, slanted reflections and a dark
-- lower rim carry the shape, and the scenery shows through the pane.
return function(mod)
    local floor,min=math.floor,math.min
    local ink={
        W={246,252,250,235}, w={222,238,236,170}, K={34,60,70,150},
        T={224,242,240,226}, t={184,216,218,190}, u={170,208,210,140},
        g={140,188,194,62}, m={104,152,156,120}, n={74,118,126,190}, k={28,52,62,190},
        L={208,234,232,104}, l={208,234,232,76}, s={60,100,108,170}, S={204,230,230,150},
        -- light: five flat steps, as in the stock orbs
        ['1']={112,214,240,24}, ['2']={122,220,242,46}, ['3']={140,228,246,74}, ['4']={172,238,250,104}, ['5']={216,250,252,150},
        G={150,198,202,118}, y={214,198,160,210}, Y={236,226,198,230},
    }
    local function paint(rows)
        local im=mod.image.new(#rows[1],#rows)
        for y,row in ipairs(rows) do
            assert(#row==im.w,row)
            for x=1,im.w do
                local ch=row:sub(x,x)
                if ch~='.' then
                    local c=assert(ink[ch],ch)
                    im:set(x-1,y-1,c[1],c[2],c[3],c[4])
                end
            end
        end
        return im
    end
    local function flip(rows)
        local out={}
        for k,row in ipairs(rows) do out[k]=row:reverse() end
        return out
    end
    local function turn(rows)
        local out={}
        for x=1,#rows[1] do
            local t={}
            for y=#rows,1,-1 do t[#t+1]=rows[y]:sub(x,x) end
            out[x]=table.concat(t)
        end
        return out
    end
    -- Five cells in one strip; the fifth meets the first.
    local deck=paint{
        'TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTtttttttttTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTtttttttTTTTTTTTttttttTTTTTTTTTTTTTTTTTttttttttttttttttttttttTTTTTTTTTTTTTT',
        'uuusSuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuusSuuuuuuuuuuuuuuuuuuuuuuuuuuuusSuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuusSuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu',
        'ggggsSgLLLLLggglgggggggggggggggggggggggsSgggggggggLLgggggggggggggggggggsSgggggggggggggLLLLLLLggglgggggggggggggggggggsSgggggggggggLLLggggggggggggggggllgggggggggg',
        'ggggsSLLLLLggglggggggggggggggSggggggggsSgggggggggLLgggggggggggggggggggggsSgggggggggggLLLLLLLggglggggggggggggSggggggsSgggggggggggLLLggggggggggggggggllggggggggggg',
        'gggggsSLLLggglggggggggggggSggggggggggsSgggggggggLLgggggggggggggggggggggggsSgggggggggLLLLLLLggglggggggggggggggggggggsSggggggggggLLLggggggggggggggSgllgggggggggggg',
        'ggggLsSLLmmmlmmmmmmmmmmmmmmmmmmmmmmmmsSmgggggggLLgggggggmmmmmmmmmmmmmmmmmmmsSSgggggLLLLLLLggglgggggggggggmmmmmmmmmmsSmmmmmmmggLLLggggggggggggggggllggggggggggggg',
        'mmmLnnsSnnnnnnnnnnnnnnnnnnnnnnnnnnnnsSnnmmmmmmLLgggmmmmmnnnnnnnnnnnnnnnnnnnnsSmmmmLLLLLLLmmglgggggggmmmmmnnnnnnnnnsSnnnnnnnnmLLLmmmmmmmmmmmmmmmmllmmmmmmmmmmmmmm',
        'nnnnkkskkkkkkkkkkkkkkkkkkkkkkkkkkkkskkkknnnnnnmmmmmnnnnnkkkkkkkkkkkkkkkkkkkkksnnnnnnnnnnnnnmmmmmmmmmnnnnnkkkkkkkkkskkkkkkkkknnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn',
        'kkkk....................................kkkkkknnnnnkkkkk.....................kskkkkkkkkkkkknnnnnnnnnkkkkk...................kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk',
        '..............................................kkkkk........................................kkkkkkkkk............................................................',
        '................................................................................................................................................................',
    }
    -- Light that hangs around the pane: LIFT rows above it, the rest below.
    local LIFT=7
    local halo=paint{
        '................................................................................................................................................................',
        '............11111111111111111111111111111111111111111111..................................11111111111111111111111111111111111111111111111111111.................',
        '1111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111111112222222222222222222222222222222111111111111111111111111111111111',
        '1111222222222222222222222222222222222222222222222222222222222222222222222222222112222222222222222222222222222222222222222222222222222222222222222222222222221111',
        '2222222222333333333333333333333333333333333333333333333333333333332222222222222222222222233333333333333333333333333333333333333333333333333333333332222222222222',
        '3333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333',
        '4444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444',
        '4444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444',
        '2222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222',
        '2222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222',
        '2222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222',
        '2222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222',
        '2222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222',
        '2222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222',
        '2222333333333333333333333333333333333333222222222222222233333333333333333333322222222222222222222222222223333333333333333333222222222222222222222222222222222222',
        '3333333333333333333333333333333333333333333333222223333333333333333333333333333333333333333222222222333333333333333333333333333333333333333333333333333333333333',
        '3333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333333',
        '3333322222222222222222222222222222222233333333333333333322222222222222222222233333333333333333333333333332233333333332222222333333333333333333333333333333333333',
        '3333222222222111111111111111111122222222333333333332222222222221111111111222222222222222222333333333222222222222222222222222222222222223333333333333333333333332',
        '2222222111111111111111111111111111112222222222332222222211111111111111111111122222222222222222222222222222222222222222211111222222222222222222222222222222222222',
        '222211111111.....................11111112222222222211111...................1111112222222211222222222111111111111111111111111111111111222222222222222222222222222',
        '11111111............................111111111122221111.......................1111111111111111111111111111111111111111111....11.111111111111111111111111111111111',
        '1111...................................111111111111.............................11111111111111111111....1....111111..................111111111111111111111111111',
        '1111....................................1111111111.......................................................................................111111111111111111111..',
        '..............................................1.................................................................................................................',
        '................................................................................................................................................................',
    }
    -- Three growing fractures over the same strip.
    local cracks={
        {
            '.......................WK...............................................................................WK......................................................',
            '.......................WK..............................................................................w........................................................',
            '.......................WK.............................................................................w.........................................................',
            '........................w.......................................................................................................................................',
            '.........................w......................................................................................................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
        },
        {
            '.......................WK....................................WK.........................................WK..................................WK..................',
            '.......................WK...................................WK.........................................WK...................................WK..................',
            '.......................WK...................................WK........................................WK....................................WK..................',
            '........................WK.WK..............................WK........................................WWK....................................WWK.................',
            '.........................WK.WWK...........................WK.........................................WK.......................................w.................',
            '.........................WK...WWK........................ww..........................................WK.......................................w.................',
            '..........................WK....WK......................w..........................................WWWK.........................................................',
            '..........................WK.....WWWK..............................................................w............................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
            '................................................................................................................................................................',
        },
        {
            '........WK.............WK.................WK.................WK...................WK....................WK.................WWWK.............WK..................',
            '........WWK............WK.................WK................WK....................WK...................WK.....................WK............WK..................',
            '..........WK...........WK..................WK...............WK....................WK..................WK.......................WK...........WWWWWK..............',
            '..........WK............WK.WK..............w...............WK.....................WK.................WWK........................w...........WWK..WWWK...........',
            '..........WK.............WK.WWK.............w..........WWKWK......................WK.................WK..........................w............WK....WWK.........',
            '...........WK............WK...WWK....................WWK.WWK.....................WK................WWWK.......................................WK......www.......',
            '...........WWK............WK....WK.................WWK..WK......................WK..............WWWWWWK.......................................WK.........ww.....',
            '.............WWK..........WK.....WWWK...........WWWK..WWK........................WK..........WWWK..w...........................................w................',
            '.............................................WWWK...wWWK.........................w..........WK.................................................w................',
            '..........................................................................................WWK...................................................................',
            '................................................................................................................................................................',
        },
    }
    for k,rows in ipairs(cracks) do cracks[k]=paint(rows) end
    -- Where the glass is fused to the left bank: a wedge that thins out.
    local root={
        '..tTT',
        '.sugu',
        '..sgg',
        '..smL',
        '...sm',
        '...sm',
        '....n',
        '....k',
    }
    -- The raw front while it grows, facing right.
    local front={
        'Tt..',
        'uLt.',
        'gLT.',
        'gLLT',
        'gLt.',
        'mt..',
        'nt..',
        'k...',
    }
    -- Light rounds off where the pane ends.
    local cap={
        '.........',
        '.........',
        '.........',
        '.....1111',
        '....11111',
        '...111222',
        '..1112222',
        '.11122222',
        '.11222223',
        '.11222233',
        '.11222333',
        '.11222333',
        '.11222333',
        '.11222233',
        '.11222223',
        '.11122222',
        '..1112222',
        '...111222',
        '....11111',
        '.....1111',
        '.........',
        '.........',
        '.........',
        '.........',
        '.........',
        '.........',
    }
    local rootL,rootR=paint(root),paint(flip(root))
    local frontR,frontL=paint(front),paint(flip(front))
    local haloL,haloR=paint(cap),paint(flip(cap))
    -- A slow glint that wanders through the glass.
    local pulse=paint{
        '........1111111111......',
        '.......112222222211.....',
        '......11223333332211....',
        '.....1122334444332211...',
        '....112233445544332211..',
        '....11233445554433211...',
        '...11233445554433211....',
        '...1123344554433211.....',
        '..1123344554433211......',
        '..112233444332211.......',
        '...1122333322211........',
        '....11222222111.........',
    }
    local star=paint{'.3.','3W3','.3.'}
    -- Hot glass at the front, stepped like the stock light orbs.
    local function orb(r,steps)
        local im=mod.image.new(r*2+1,r*2+1)
        for y=-r,r do for x=-r,r do
            local far=math.sqrt(x*x+y*y)
            for _,c in ipairs(steps) do
                if far<=c[1] then im:set(x+r,y+r,c[2],c[3],c[4],c[5]) break end
            end
        end end
        return im
    end
    local hot=orb(15,{{1.5,255,252,236,235},{3.2,255,238,190,170},{5.2,255,214,140,112},{7.6,255,184,96,72},{10.2,250,154,74,42},{12.8,240,132,66,22},{15.2,232,120,64,10}})
    -- The cell behind the front cools from amber to clear.
    local warm=mod.image.new(48,8)
    for x=0,47 do for y=0,7 do
        local n=floor(x/6)
        warm:set(x,y,255,176+n*4,84+n*6,6+n*(y==0 and 18 or 12))
    end end
    local coolR=mod.image.new(48,8)
    for x=0,47 do for y=0,7 do
        local n=7-floor(x/6)
        coolR:set(x,y,255,176+n*4,84+n*6,6+n*(y==0 and 18 or 12))
    end end
    local grain,grit,mote=paint{'y'},paint{'Yy','y.'},paint{'W'}
    local gleam=paint{'....LLLL','...LLLL.','...LLLL.','..LLLL..','.LLLL...','.LLLL...'}
    local shapes={
        {'...Tt','.TGGk','TGGk.','tGk..','.k...'},
        {'TTTTt.','.uGGGk','..uGk.','...k..'},
        {'T..','tT.','uGT','.Gk','.k.'},
        {'tTTTTTt','.kGGGk.','...kk..'},
        {'.T','tG','Gk','k.'},
        {'Tt','.k'},
    }
    local chips={}
    for k,rows in ipairs(shapes) do
        local a=turn(rows) local b=turn(a) local c=turn(b)
        chips[k]={paint(rows),paint(a),paint(b),paint(c)}
    end
    local A={deck=deck,cracks=cracks}
    local image=mod.gfx.image
    local crop={}
    function A.cell(col,x,y,dir,first,last,part,stage,alpha)
        local w=floor(32*part+.5)
        local sx=dir<0 and 32-w or 0
        local at=col%5*32
        crop.sx,crop.sy,crop.w,crop.h,crop.alpha=at+sx,0,w,deck.h,alpha
        image(deck,x+sx,y,crop)
        if stage>0 then
            crop.h=cracks[stage].h
            image(cracks[stage],x+sx,y,crop)
        end
        local o=alpha<255 and {alpha=alpha} or nil
        if first then image(dir>0 and rootL or rootR,dir>0 and x-5 or x+32,y,o) end
        if last then image(dir>0 and rootR or rootL,dir>0 and x+32 or x-5,y,o) end
    end
    -- Halo of one cell, drawn before it. power 0..255.
    local none={}
    function A.light(col,x,y,dir,first,last,part,power)
        if power<=0 then return end
        local w=floor(32*part+.5)
        local sx=dir<0 and 32-w or 0
        crop.sx,crop.sy,crop.w,crop.h,crop.alpha=col%5*32+sx,0,w,halo.h,power
        image(halo,x+sx,y-LIFT,crop)
        none.alpha=power
        if dir>0 and first or dir<0 and last then image(haloL,x-haloL.w,y-LIFT,none) end
        if dir<0 and first or dir>0 and last then image(haloR,x+32,y-LIFT,none) end
    end
    -- Specks of light leave the deck here and there and rise.
    function A.rise(col,x,y,t)
        local age=(t+col*47)%150
        local turn=floor((t+col*47)/150)
        local s=(col*13+turn*7)%29
        if s%4==1 or age>=96 then return end
        local a=age<20 and age/20 or (96-age)/76
        none.alpha=floor(230*a)
        image(s%3==0 and star or mote,x+s+floor(((s%5)-2)*age/40),y-2-floor(age*(14+s%9)/96),none)
    end
    function A.pulse(x,y,dir,n,t)
        local long=n*32-24
        if long<=0 then return end
        local at=floor(t*2.5)%(long+420)
        if at>=long then return end
        none.alpha=min(255,at*8,(long-at)*8)
        image(pulse,dir>0 and x+at or x+8-at,y-2,none)
    end
    -- Sand drifts in and melts onto the raw front.
    function A.spark(x,y,t,dir)
        local right=dir>0
        local long=min(48,floor(t*32/6))
        none.alpha=nil
        if right then
            crop.sx,crop.sy,crop.w,crop.h,crop.alpha=48-long,0,long,8,255
            image(warm,x-long,y,crop)
        else
            crop.sx,crop.sy,crop.w,crop.h,crop.alpha=0,0,long,8,255
            image(coolR,x,y,crop)
        end
        none.alpha=floor(225+(t%4<2 and 0 or 30))
        image(hot,x-15,y-12,none)
        image(right and frontR or frontL,right and x or x-4,y)
        for k=0,6 do
            local a=(t+k*5)%18
            local far=18-a
            local sx=(k*5)%9-4
            local px=x+(right and 1 or -1)*(2+floor(far*(5+k%3)/7))
            local py=y+3+floor(sx*far/9)
            image(a>14 and mote or k%3==0 and grit or grain,px,py,{alpha=110+a*8})
        end
    end
    function A.sweep(x,y,dir,n,t)
        local at=floor(n*32*t)
        local px=dir>0 and x+at or x+32-at
        if at>4 and at<n*32-8 then image(gleam,px-4,y+1) end
    end
    -- Slivers fall at uneven rates and turn over by quarter turns.
    function A.burst(col,x,y,t)
        local fade=t>30 and floor(255*(44-t)/14) or 255
        if fade<=0 then return end
        -- One breath of light as the pane lets go.
        if t<16 then
            crop.sx,crop.sy,crop.w,crop.h,crop.alpha=col%5*32,0,32,halo.h,floor(255*(16-t)/16)
            image(halo,x,y-LIFT,crop)
        end
        for k=0,6 do
            local s=(col*13+k*29)%31
            local age=t-(s%6)
            local set=chips[(s+k)%6+1]
            if age<0 then age=0 end
            local dx=floor(((s%7)-3)*age*.12+.5)
            local dy=floor(-(s%3)*.35*age+.17*age*age+.5)
            local px,py=x+k*5+dx,y+(k*3)%7+dy
            image(set[(s+floor(age/(5+s%4)))%4+1],px,py,{alpha=fade})
            if (s+floor(age/4))%5==0 then image(star,px,py,{alpha=fade}) end
        end
    end
    return A
end
