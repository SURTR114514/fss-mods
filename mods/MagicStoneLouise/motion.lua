-- Compose in memory from the player's school sprite. No game artwork on disk.
return function(s,ids,dance)
    local base = assert(s.sheet(ids.npc))
    assert(base.w == 640 and base.h == 320 and base:get(36,17)==46, 'unexpected student sheet')
    -- After the original range, each group of 16 poses has 16 mirrored cells.
    -- Rows 62..77 hold the Ward poses and their mirrors.
    local sheet = s.image(640, 202*80, base.pal)
    local floor,abs = math.floor,math.abs
    local function round(n) return floor(n+.5) end
    -- Six unique poses. Both party clips advance 16,16,17,18,19,19,20,21.
    -- Use the original caster foot contacts, socks, shoe highlights and hem.
    local sana=assert(s.sheet(ids.caster))
    assert(sana.w==640 and sana.h==2720,'unexpected caster sheet')
    local dye={[80]=68,[81]=69,[82]=70,[83]=71,[84]=49,[85]=49,[86]=50,
               [88]=48,[89]=48,[90]=49,[91]=50}
    for k=0,3 do dye[96+k]=56+k; dye[108+k]=72+k; dye[32+k]=32+k end
    -- Narrow leather spine, parchment and gilt, held to the ribs by the far arm.
    local ink={a=60,b=61,c=62,d=63,s=32,t=33,u=34,v=35,
               K=52,L=53,M=54,
               r=120,h=121,g=122,p=123,w=124,e=125}
    sheet.pal[120]={118,61,40}
    sheet.pal[121]={163,86,47}
    sheet.pal[122]={232,179,90}
    sheet.pal[123]={247,215,164}
    sheet.pal[124]={255,237,190}
    sheet.pal[125]={81,44,36}
    local bookEdge={
        '  errrrre',' ehwwwwpe',' ehppppre',' egrrrhhe',' ergghrhe',
        ' erhhrghe',' erhhhrhe',' erhhrghe',' erghhrhe',' erhhrghe',
        ' erghhrhe',' erhhrghe',' egrrrhhe',' erggggre',' eeeeeee ',
    }
    local grip={
        '       ut','     vtsst','     tssst','      tstt','    vutuu',
        '  vuttuv',' vttuvv','  uu',
    }
    -- Short white sleeves with a folded cuff. Forearm, wrist, knuckles and thumb
    -- have separate silhouettes for reach, passing the waist and the high beat.
    local reach={
        '             cbbb','            baaaab','   tt      baaaaaa',
        '  tsst   bbaaaaaab',' tsssstucaaaaaaabb','  tsstttdaaaaaabbc',
        '   tuttudbaaabbbc','     vudcbbbbbcc','        dccccd',
    }
    local low={
        '     bbbc','    baaaab','   baaaaaa','  caaaaabb',
        '  baaaabbc',' baaaabbc',' baaabbc    tt',' cbbccd    tsst',
        '  cddt  uttsssst','  utttssssttsst','   ttssssttutt',
        '    uttttuv','     vuuv',
    }
    local back={
        '        bbbc','       baaaab','      baaaaab','    cbaaaaabb',
        '   cbaaaaabbc','  cbaaaabbc','  cbaaabbc','  cbbbccd',
        '   ccdttu','    utttstt','     uttssst','      uttsstt',
        '       vuttu','         uv',
    }
    local middle={
        '    bbb','   baaaab','  baaaaab','  baaaaabb',
        ' baaaaabbc      tt',' baaaabbc      tsst',' caaabbd     utsssst',
        ' cbbbcdu  utttsssst','  ccdttsssstttttuu','   uttssstttuu',
        '    ututtuv',
    }
    local high={
        '                tt','               tsst','    bbbc      tsssst',
        '   baaaab     tssst','  baaaaab    utsstu','  baaaaabb   tssuv',
        ' baaaaabbc  tssu',' baaaabbc  tssuv',' caabbbd  tssuv',
        ' cbbbcdtutssuv','  ccdttssstuv','   uttssstuv','     uttuu',
    }
    local phases={
        -- head shift, rise, body sway, sleeve mask and position, book pitch
        {4, 0, 0,reach,22,41, 1},
        {3, 3, 0,back, 28,44, 0},
        {3,-1, 1,middle,34,41,0},
        {4, 0, 0,high, 35,39, 1},
        {3, 3,-1,low,  32,44, 0},
        {3,-1, 0,back, 28,41, 1},
    }
    local function stamp(dot,rows,x,y,tilt)
        for j,row in ipairs(rows) do
            local shift=tilt and floor((15-j)*tilt/9) or 0
            for i=1,#row do
                local col=ink[row:sub(i,i)]
                if col then dot(x+i-1+shift,y+j-1,col) end
            end
        end
    end
    -- The near hand closes around the lower spine. Rotate the cover about that
    -- grip so the wrist and book travel together from guard to impact.
    local cover={
        ' eeeeeeeeeee',' ehgggggggre',' ehhhhhhhhre',' ehrhhhhgrre',
        ' ehrghhhrhre',' ehrhghgrhre',' ehrhhgrhhre',' ehrhgrhghre',
        ' ehrgrhhhgre',' ehgrhhhhhre',' ehhhhhhhhre',' errrrrrrrre',
        ' ehpppppppre',' ehwwwwwwwpe',' eeeeeeeeeee',
    }
    local function swingBook(dot,x,y,angle)
        local c,s=math.cos(angle),math.sin(angle)
        for v=-19,19 do
            for u=-19,19 do
                local row=cover[round(v*c-u*s)+12]
                local col=round(u*c+v*s)+3
                local k=row and col>0 and ink[row:sub(col,col)]
                if k then dot(x+u,y+v,k) end
            end
        end
    end
    local gripBook={' ut','tsst','tstu',' uu'}
    local farGripBook={' uv','tstu','ttuv',' uu'}
    -- Face the cover down during the lift. From the high hold to contact
    -- both hands and the two corners stay in the same columns.
    local flatBook={
        ' eeeeeeeeeeeee ','ehgggggggggggre','ehrrrrrgrrrrrre',
        'ehrhhgghgghhhre','ehrhghhghhghhre','ehrhhgghgghhhre',
        'ehrhhhhghhhhhre','errrrrrrrrrrrre','epwwwwwwwwwwwpe',
        'ehpppppppppppre','eeeeeeeeeeeeeee',
    }
    -- Brace like Stella: step back with the near boot, sink at the hips,
    -- then tuck the chin behind the cover. Keep the forward sole planted.
    local guards={
        -- drop, hip, head, rear boot, near/far elbows, spine grip, pitch
        [34] ={2, -2, -3, -4, {33,51},{48,51},42,47,-.09},
        [150]={3, -4, -6, -9, {30,49},{47,50},40,44,-.18},
        [151]={5, -6, -9,-13, {29,46},{45,48},38,42,-.27},
        [35] ={6, -7,-12,-15, {28,42},{43,46},36,40,-.34},
        [36] ={8, -9,-15,-15, {25,44},{40,48},33,42,-.41},
        [37] ={7, -8,-13,-15, {27,43},{42,47},35,41,-.37},
    }
    -- The inner sleeve meets the vest here on raised poses. Paint the cloth
    -- under the arm explicitly, where the idle arm was removed from the torso.
    local guardShoulder={
        '  bbbc',' baabccL',' bbbccLL',' cccdLLL','  ddKLLL',
        '  KKLLLM','  KLLLMM','   KLLMM','   KLLM',
    }
    local function taperedLimb(dot,x,y,u,v,radius,tip,light,middle,shade)
        local dx,dy=u-x,v-y
        local length=math.sqrt(dx*dx+dy*dy)
        for j=math.min(y,v)-3,math.max(y,v)+3 do
            for i=math.min(x,u)-3,math.max(x,u)+3 do
                local along=((i-x)*dx+(j-y)*dy)/length
                local side=((i-x)*dy-(j-y)*dx)/length
                local width=radius+(tip-radius)*math.max(0,math.min(1,along/length))
                if along>=-1 and along<=length+.8 and abs(side)<=width then
                    local color=side>width-.8 and shade or side<-.4 and light or middle
                    dot(i,j,color)
                end
            end
        end
    end
    local raisedCuff={
        '    uttu','  bbbctt',' baaabccd',' baaabbcd','baaaabbc',
        'baaaabbc','cbaabbc','cbabbbc',' cbbcc','  ccd',
    }
    -- Short bob, sheet 169. Paint the loose ends from the ear out, so the
    -- parting, eye line and jaw never have to move to make the hair bounce.
    -- Each row ends at the last hair pixel before the cheek, from y=29.
    local nearEdge={35,35,33,33,33,34,35,36,38,39,36}
    local nape={
        rest={'bbbbbc','cbccdd','cbbd','cbbd','cbbd','bbdd','cbccd','cbbccd','bbccddd','cbccdddd','b   '},
        swing={'bbbbbc','cbcbcd','cbbd','cbbcd','cbbcd','cbbccd','cbbccdd','bbbccddd','bbcccdddd','bcc  ddddd','c      '},
        tuck={'bbbbbc','cbcbcd','cbcd','bcd','ccd','cbdd','cbddd','bdddd','ccddddd','cdddddd','c   '},
        trail={'bbbbbc','bbcbcd','cbbcd','cbbcd','cbbbcd','cbbbccd','cbbbccdd','abbbccddd','bbcccdddddd','cc  cdddddd',''},
        stream={'bbbbbbc','cbbcbcd','cbbbc','cbbbbc','cbbbbcc','cbbbbccd','abbbbccdd','bbbcccdddd','cc  ccddddd','dddddd',''},
        lift={'cbbbbbbc','cbbbcbcd','cbbbbc','cbbbbbc','cbaabbbc','abbbbbccd','bbbcccdddd','c  ccddddd','ddddd','dddd',''},
        crest={'cbbbbbbc','cbbbcbcd','cbbbbbc','bbaabbcc','abbbbbccc','bbbbbcccdd','cc  cccdddd','cdddd','dddd','dddd',''},
        flare={'cbbbbbbc','cbbbcbcd','cbbbbbc','cbaabbbc','baabbbbcc','abbbbbcccdd','bbc  ccdddd','ccdddd','ddddd','dddd',''},
        fall={'cbbbbbbc','cbbbcbcd','cbbbbbc','bbbbbbcc','abbbbccc','bbbcccddd','c  ccdddd','dddd','dddd','dddd',''},
        drop={'bbbbbc','cbccdd','cbbd','cbbd','cbbd','cbbdd','cbbccd','cbbccdd','cbbccddd','bbccdddd','bcc  ','c'},
    }
    -- The second lock passes behind the far cheek. Its end is shorter
    -- in profile and can fan forward as the runner stops or steps back.
    local farEdge={50,50,50,50,50,50,50,49,48,48,47}
    local temple={
        rest={'dcc','dcc','dcc','cc','cb','cc','c','cb','cbb','cb','dc'},
        close={'dcc','dcc','dcc','cc','cc','cc','c','cc','cc','c','d'},
        up={'dcc','dcc','dcc','cc','cb','cb','cc','cc','c','cd'},
        out={'dcc','dcc','dcc','cc','cb','cbb','cbb','ccbb','ccbc','dccb'},
        float={'dcc','dcc','dcc','ccb','cbbc','cbbbc','ccbb','cc','dc','d'},
    }
    -- The two purple clips pivot at the temples. Keep their original
    -- 7 + 5 pixels, including the one-pixel glint on the near clip.
    local pins={
        level={{'','  yxwx','   yyy'}, {'',' yy','zzz'}},
        high ={{'  yxw','   yyx','     y'}, {'  y',' yz','zz'}},
        low  ={{'','    wx','  yxyy','   y'}, {'',' y','zzy','  z'}},
        swept={{'',' yxwx','  yyy'}, {'',' yy','zzz'}},
    }
    local colors={a=44,b=45,c=46,d=47,w=64,x=65,y=66,z=67}
    local function strand(dot,x,y,row)
        for u=1,#row do
            local k=colors[row:sub(u,u)]
            if k then dot(x+u-1,y,k) end
        end
    end
    -- Crown highlight from Louise's own walking cells, near and far
    -- silhouettes, clip pitch. The run holds 16 and 19 for two beats.
    local hair={
        [8]={0,'swing','rest','low'},    [9]={1,'trail','close','level'},
        [10]={2,'stream','up','high'},   [11]={1,'swing','rest','swept'},
        [12]={0,'tuck','out','low'},     [13]={1,'rest','rest','level'},
        [14]={2,'trail','up','high'},    [15]={1,'swing','close','level'},
        [16]={1,'stream','close','swept'}, [17]={2,'crest','up','high'},
        [18]={0,'swing','rest','low'},     [19]={1,'lift','close','swept'},
        [20]={2,'flare','up','high'},      [21]={0,'trail','rest','low'},
        [24]={2,'swing','out','high'},   [25]={0,'drop','rest','low'},
        [26]={0,'rest','close','level'}, [27]={1,'stream','up','swept'},
        [28]={2,'lift','float','high'},  [29]={2,'fall','out','swept'},
        [30]={1,'trail','out','level'},
        [46]={1,'swing','out','low'},    [47]={2,'tuck','float','level'},
        [56]={0,'rest','out','level'},
        [317]={1,'lift','rest','swept'}, [318]={2,'stream','up','high'},
        [319]={1,'swing','out','level'},
        [340]={1,'tuck','out','level'},  [341]={0,'rest','out','low'},
        [342]={2,'tuck','float','high'},
        brake={1,'swing','out','level'}, pitch={2,'tuck','float','high'},
        recoil={1,'rest','out','low'}, settle={0,'rest','rest','level'},
    }
    local function movingHead(dot,dx,dy,index,collar)
        local crown,near,far,clip=unpack(hair[index])
        local function put(x,y,k) dot(x+dx,y+dy,k) end
        for y=17,28 do for x=28,54 do
            local k=base:get(crown*80+x,y+crown)
            if k~=0 then put(x,y,k) end
        end end
        for j=1,11 do
            local y=j+28
            if j<11 or collar then
                for x=nearEdge[j]+1,farEdge[j]-1 do
                    local k=base:get(x,y)
                    if k~=0 then put(x,y,k) end
                end
            end
            local row=nape[near][j]
            strand(put,nearEdge[j]-#row+1,y,row)
            strand(put,farEdge[j],y,temple[far][j] or '')
        end
        if nape[near][12] then strand(put,32,40,nape[near][12]) end
        local p=pins[clip]
        for j,row in ipairs(p[1]) do strand(put,30,27+j,row) end
        for j,row in ipairs(p[2]) do strand(put,50,28+j,row) end
    end
    local function upperBody(dot,dx,dy,sway,lean,index)
        -- Keep Louise's own collar, belt and tunic. The back hem lifts slightly.
        for y=39,55 do
            local h=round((54-y)*lean)+sway
            for x=32,50 do
                local k=base:get(x,y)
                if y>=48 and k>=32 and k<=36 then k=x<38 and 54 or 0 end
                if y>42 and k>=60 and k<=63 then k=0 end
                if k~=0 and not (y==39 and k>=44 and k<=47) then dot(x+h,y+dy,k) end
            end
        end
        movingHead(dot,dx,dy,index,true)
    end
    local function run(f,dot,bare)
        local p=phases[f+1]
        local dx,dy,sway=p[1],p[2],p[3]
        for y=53,79 do for x=18,58 do
            local k=sana:get(f*80+x,160+y)
            local c=dye[k]
            if c then
                if y<57 and k>=80 and k<=83 then c=50 end
                if y<58 and k>=88 and k<=91 then c=k>=90 and 50 or 49 end
                dot(x,y,c)
            end
        end end
        upperBody(dot,dx,dy,sway,dx/18,16+f)
        if bare then return end
        local bx,by=45+sway,40+dy
        stamp(dot,bookEdge,bx,by,p[7])
        stamp(dot,grip,bx+1,by+9)
        stamp(dot,p[4],p[5],p[6])
    end
    -- Jump: the rise and fall each alternate between two tiles. Keep the hands
    -- within a pixel or two on each loop, with larger changes only at the apex.
    local tuck={
        '          ttt', '         tsstu', '        utssst',
        '    bbb  usttu', '   baaab ustu', '  baaaabusttu',
        '  baaaabuttu', ' baaaaabtstu', ' baaaabtttu',
        ' caabbcttu', ' cbbcctuu', '  cddtuv', '   uuv',
    }
    local lift={
        '         tt', '        tsst', '       tssst',
        '       tsssu', '       utttu', '      ttttu',
        '  bbb tstu', ' baaabtstu', 'baaaabttu',
        'baaaabttu', 'baaaabtu', 'caaabcuv', 'cbbbccu',
        ' cccdu', '  ddu',
    }
    local float={
        '      tt', '     tsst', '    tssstu', '   utstttu',
        '    utttu', '    tttu', '   tstu', '  tstu',
        '  tstu  bbb', ' uttubbaaaab', ' utubbaaaaab',
        ' vudbaaaaaab', '  dcbaaaabbc', '   cbbbbbcc',
        '    ccccc',
    }
    local settle={
        '    ttt','   tsstu','  tsstu',' uttsstu',
        '  utttu','  tttu',' tstu',' tstu',
        ' tstu   bbb',' uttubbaaaab',' utubbaaaaab',
        ' vudbaaaaaab','  dcbaaaabbc','   cbbbbbcc','    ccccc',
    }
    local brace={
        '       bbb','     bbaaab','    baaaaab','   baaaaaab',
        '  baaaaaabb',' cbaaabbcc',' cbbbccdt','  dccdtstu',
        '   vtttsstu','    vuttssst','      utssstu','       utstu','        uuu',
    }
    local farLow={
        '  ccc', ' bbbbc',' bbbbbb',' ccbbbbc','  cccbbcc',
        '   dcccuu  uu','     duttttttu','      uttttttu',
        '       vuuutuu','          vuv',
    }
    local farUp={
        '          uu','         utttu','        utsstu',
        '        vuttuv','        vuutu','        uttuv',
        ' cccc   uttuv',' bbbcc  utu',' bbbbccvttu',
        ' cbbbbcutu','  cbbcdtu','   ccdvu','    duu',
    }
    local farOut={
        '            tt','           tsst','          utsstt',
        '          vuttuv','           utu','  bbb     ttuv',
        ' bbbbcc   ttuv',' bbbbbbc tttu',' cbbbbbccttu',
        '  ccbbccttuv','    ccdduuv','      duuv',
    }
    -- head offset, torso height, waist shift, near sleeve, far sleeve, hem cutoff
    local jumpPose={
        [24]={4,5,0,back,29,46, farLow,46,47,55},
        [25]={3,-4,2,tuck,34,34, farUp,46,33,49},
        [26]={3,-4,2,tuck,34,33, farUp,46,32,49},
        [27]={1,-4,0,lift,29,31, farUp,44,32,49},
        [28]={1,-2,0,float,26,31, farOut,44,34,50},
        [29]={1,-2,0,settle,26,30, farOut,44,33,50},
        [30]={4,5,-1,brace,29,46, farLow,45,46,55},
    }
    local function jump(i,dot,bare)
        local p=jumpPose[i]
        local dx,dy,sway=p[1],p[2],p[3]
        local x0,y0=i%8*80,floor(i/8)*80
        for y=p[10],79 do for x=18,59 do
            local k=sana:get(x0+x,y0+y)
            local c=dye[k]
            -- Exclude the staff edge and keep the near leg under the raised hem.
            if i==28 and y>=54 and x>=52 then c=nil end
            if i==29 and x>=51 then c=nil end
            if i==25 and x==52 and y==53 then c=nil end
            if i==29 and y>=50 and y<55 and x>=46 and x<51 and (k==48 or k==50 or k==52) then c=69 end
            if c and not (k>=32 and k<=35 and y<p[10]+3) then
                if y<p[10]+3 and k>=80 and k<=83 then c=50 end
                dot(x,y,c)
            end
        end end
        if not bare then stamp(dot,p[7],p[8],p[9]) end
        upperBody(dot,dx,dy,sway,(dx-sway)/16,i)
        if not bare then stamp(dot,p[4],p[5],p[6]) end
    end
    -- Feet stay planted in the reverse-input slide. At walking speed
    -- the native track restarts at 8, even when braking mid-stride.
    local function skid(dot,pose,key)
        pose(function(x,y,k)
            if (y<43 and x<50) or y>59 or (x>=34 and x<46) then dot(x,y,k) end
        end,3,-5,{49,66,55,75},{34,69,32,75},key)
        stamp(dot,bookEdge,41,43,-1)
        stamp(dot,grip,42,52)
        stamp(dot,middle,29,44)
    end
    -- Louise's hands are painted with the sleeve and the folded elbow.
    -- Colours a-d are cloth, s-v are skin. The far hand sits under the edge.
    local cradle={
        '    bbbc','   baaaab','  baaaaabc','  baaaabbc',
        ' baaaaabbc',' baaabbccd',' cbccdddu       tt',
        '  ddtttu      utssu','   utssttuuuttssstu','   utsssssssssttuv',
        '    vttttttttuuv','      vuuvvv',
    }
    local support={
        ' bbbc',' baabbc',' caabbc',' cbabbbc','  cbbccd','   dddu',
        '    uttuv','     utuv','      utuv','     vttuv','  uutttuv','  vuuvvv',
    }
    local hugged={
        '    bbbc','   baaaab','  baaaaabb','  baaaaabc','  baabbccd',
        ' cbccdddu     tt','  ddtttu    utssu','   utssttuttssstu',
        '   utsssssssttuv','    vttttttuuv','      vuuuv',
    }
    local liftPalm={
        '    bbbb           tt','   baaaab         tsst',
        '  baaaaabb       utsst',' baaaaabbc       tssuv',
        ' baaaabbcd      tssuv',' cbbccdddu     tssuv',
        '  ddutttu    uttsuv','    tssstttttssuv','    uttssssstuv','      vuuttuuv',
    }
    local highPalm={
        '             tt','            tsst','            tssu','           tssuv',
        '           tssu','           tssu','          tssuv','          tssu',
        '         utssu','        uttsuv','      bbtssuv','    bbaacduv',
        '  bbaaaabdc',' baaaaaabc',' baaaaabbc',' cbbbbccd','  cccdd',
    }
    local midPalm={
        '             tt','            tsst','            tssu','           utsuv',
        '          utssu','   bbb   uttsuv','  baaabbutssuv',
        ' baaaaabcduuv',' baaaaabbcd',' cbbbcccd','  cdd',
    }
    local bentPalm={
        '   bbbc','  baaaab',' baaaaabb',' baaaaabc',' baaaabbc   tt',
        ' cbbbccd   tsst','  cddttu  utsst','   uttssttssuv','    utsssttuv','     vttuuv',
    }
    local lowPalm={
        '  bbbc',' baaaab',' baaaaab',' baaaaabc',' cbaaabbc',' cbbcccd',
        '  cdddu','  utsstu','  utsstu      tt','   utssu    utssu',
        '   utsssttttssstu','    uttsssssttuv','      vuuttuuv',
    }
    local farRaised={
        '            uu','           tttu','           uttv','          uttuv',
        '          uttuv','          ttuv','         uttuv','         ttuv',
        '        uttuv','       uttuv','    bbcuttuv','  bbbbcduuv',
        ' bbbbbccd',' bbbbccd','  cccdd',
    }
    local farMiddle={
        '           uu','          tttu','          uttv','         uttuv',
        '         uttuv','        uttuv','  bbbbutttuv',' bbbbbcdduv',
        ' bbbbccdd','  cccdd',
    }
    local farPress={
        ' bbbc',' bbbbc',' cbbbbc','  cbbbcc','   ccbbcd',
        '    ddddu','      utuv','       uttv','        uttv',
        '        uttv','        uttv','         uv',
    }
    local farBend={
        ' bbbc',' bbbbcc',' cbbbbbc   uuv','  cbbbccduttuv',
        '   ccbbddttuv','    dddduuv',
    }
    local frontGrip={
        '  bbc',' baabb',' baaabc',' bbbccd','  cddu','   ttu  tt',
        '   tstutsst','   uttssttu','    vuttu',
    }
    local function reverse(dot)
        return function(x,y,k) dot(79-x,y,k) end
    end
    local function tunic(dot,dy,lean,knee,hem)
        for y=39,hem do
            local dx=round(lean*math.max(0,60-y)/24)
            local flare=round(knee*math.max(0,y-52)/12)
            for x=29,52 do
                local k=base:get(x,y)
                if y==39 and k>=44 and k<=47 then k=0 end
                if y>=48 and y<=57 and k>=32 and k<=36 then
                    k=x<38 and (y<54 and 54 or 50) or 0
                end
                if y>=42 and y<=48 and k>=60 and k<=63 and (x<39 or x>=47) then k=0 end
                if k~=0 then
                    for d=0,(x<40 and flare or 0) do dot(x+dx-d,y+dy,k) end
                end
            end
        end
        stamp(dot,guardShoulder,32+round(lean*.7),41+dy)
    end
    -- Keep the original shoes, socks, pleats and waist. At contact the
    -- knees fold over the shins, the hem flares behind the planted heels.
    local function uniform(dot,dy,lean,knee,walk)
        local f=walk or 0
        local function source(x,y)
            return base:get(f%8*80+x,floor(f/8)*80+y)
        end
        for y=61,79 do for x=24,58 do
            local k=source(x,y)
            if y<65 and not walk then
                if x>=37 and x<=39 then dot(x,y,34)
                elseif x>=42 and x<=44 then dot(x,y,35) end
            elseif y>=63 and k~=0 then
                local bend=round(knee*math.max(0,1-abs(67-y)/5))
                dot(x+bend,y,k)
            end
        end end
        local hem=64
        if walk then
            for y=55,62 do for x=24,58 do
                local k=source(x,y)
                if k>=32 and k<=36 then k=x<36 and 50 or x<46 and 49 or 0 end
                if k~=0 then dot(x,y,k) end
            end end
            hem=55-dy
        end
        tunic(dot,dy,lean,knee,hem)
    end
    -- Sheet 169: the chin drops with the expression. Stop just before
    -- each pose's collar, which is already drawn with the torso.
    local chinRow={[0]=38, [1]=39, [2]=40, [3]=39}
    local function head(dot,dx,dy,eyes,nod)
        for y=17,chinRow[eyes] do
            local column=round((38-y)*nod/12)
            for x=28,54 do
                local k=base:get(eyes*80+x,y)
                if k~=0 then
                    -- Shear rows first, then columns in their new positions.
                    -- Using the original x for both leaves holes during a nod.
                    local u=x+column
                    dot(u+dx,y+dy+round((u-42)*nod/11),k)
                end
            end
        end
    end
    local function guard(dot,p,bare)
        local dy,hip,dx,rear,nearElbow,farElbow,x,y,angle=unpack(p)
        -- Bend both knees under the descending hem. Keep Louise's two
        -- original shoe silhouettes and the darker stocking on the far leg.
        for row=64,79 do
            local bend=math.max(0,74-row)/9
            for col=34,48 do
                local k=base:get(col,row)
                if k~=0 and (row>64 or k<=35) then
                    local near=col<42
                    local foot=near and rear or 0
                    local knee=round(math.max(0,4-abs(67-row))*dy/20)
                    local shift=foot+round((hip-foot)*bend)+knee
                    if row<73 and dy>=3 and (col==42 or base:get(col-1,row)==0) then
                        dot(col+shift-1,row,k)
                    end
                    dot(col+shift,row,k)
                end
            end
        end
        local lean=dx-hip
        -- Shorten the visible pleats as the knees bend. Stop at the lace,
        -- before the two small leg pixels belonging to the standing pose.
        local function folded(u,v,k)
            local row=v-dy
            local fold=round(math.max(0,row-51)*dy/21)
            dot(u+hip,v-fold,k)
        end
        tunic(folded,dy,lean,1,63)
        head(dot,dx,dy,dy>=5 and 3 or 0,0)
        if bare then return end
        local shoulder=hip+round(lean*.7)
        local fx=x+round(7*math.cos(angle))
        local fy=y+round(7*math.sin(angle))
        local ex,ey=farElbow[1],farElbow[2]
        taperedLimb(dot,ex,ey,fx,fy,2.1,1.3,33,34,35)
        taperedLimb(dot,46+shoulder,43+dy,ex,ey,3.1,2.3,61,62,63)
        ex,ey=nearElbow[1],nearElbow[2]
        taperedLimb(dot,ex,ey,x,y,1.9,1.2,32,33,35)
        if dy>=6 then
            stamp(dot,raisedCuff,ex-5,ey)
        else
            taperedLimb(dot,36+shoulder,43+dy,ex,ey,2.9,2.1,60,61,63)
        end
        swingBook(dot,x,y,angle)
        stamp(dot,farGripBook,fx-1,fy-1)
        stamp(dot,gripBook,x-2,y-1)
    end
    local function hold(dot,bx,by,tight,chin)
        -- The top edge is 11 pixels above the spine grip. Let the closed
        -- book settle in the hands instead of clipping the jaw. Raised
        -- attacks and guards still pass in front of the face.
        local bookY=math.max(by,chin+12)
        by=round((by+bookY)/2)
        stamp(dot,support,bx+1,by-7)
        swingBook(dot,bx,bookY,-.08)
        stamp(dot,farGripBook,bx+7,by-1)
        stamp(dot,tight and hugged or cradle,bx-(tight and 11 or 13),by-7)
    end
    -- Crouching folds the skirt over the shins. Keep both soles on the floor
    -- and extend only the leading boot when braking. The white cuff and
    -- fingertips travel with the cover, including on the deepest pose.
    local stops={
        -- drop, lean, back/front boot offsets, grip x/y, eyes, nod
        [316]={ 3, 1, 0, 0,45,52,0,0},
        [31] ={ 9, 3, 0, 0,46,57,0,1},
        [32] ={16, 5, 0, 0,47,63,2,1},
        [33] ={16, 5, 0, 0,47,63,3,1},
        [317]={ 4, 2,-4, 4,46,53,0,0},
        [318]={ 8,-1,-6, 8,44,56,0,0},
        [319]={11,-4,-6,12,41,59,0,0},
        [336]={14,-6,-5,14,39,61,3,1},
        [337]={14,-4,-4,12,41,61,2,1},
        [338]={15,-1,-3, 8,43,62,0,1},
        [339]={16, 2,-1, 4,46,63,2,1},
        [46] ={ 6,-3,-4, 8,42,55,0,0},
        [47] ={ 5,-2,-4, 7,43,54,0,0},
        [56] ={ 3, 0,-2, 3,44,52,0,0},
    }
    local function stop(dot,p,i,bare)
        local dy,lean,rear,front,bx,by,eyes,nod=unpack(p)
        -- Socks and boots retain the two original colour ramps.
        for y=65,79 do for x=33,50 do
            local k=base:get(x,y)
            if k~=0 then
                local spread=x<42 and rear or front
                local offset=round(spread*math.min(1,(y-62)/10))
                if x>=42 and dy>=8 and y<72 then k=0 end
                dot(x+offset,y,k)
            end
        end end
        -- Fold the pleats up as the knees rise. The shoulders still follow
        -- the head, but the hips stay over the back foot.
        for y=39,64 do
            local h=round(lean*math.min(1,(60-y)/19)+rear*math.max(0,y-47)/34)
            local fold=round(math.max(0,y-46)*dy/42)
            for x=29,52 do
                local k=base:get(x,y)
                if y==39 and k>=44 and k<=47 then k=0 end
                if y>=48 and y<=57 and k>=32 and k<=36 then
                    k=x<38 and (y<54 and 54 or 50) or 0
                end
                if y>=42 and y<=48 and k>=60 and k<=63 and (x<39 or x>=47) then k=0 end
                if y==64 and k>=32 and k<=35 then k=0 end
                if k~=0 then
                    for dx=0,(x<40 and round(fold*.55) or 0) do dot(x+h-dx,y+dy-fold,k) end
                end
            end
        end
        if dy>=8 then
            -- The forward knee sits in front of the hem, below the book.
            local knee=46+round(front*.44)
            local top=65+round(dy/6)
            for y=top+2,72 do
                local x=round(knee+(43+front-knee)*(y-top-2)/(70-top))
                for j=-2,2 do dot(x+j,y,j==-2 and 75 or j==2 and 73 or 74) end
            end
            stamp(dot,{'    utttu','  uttssstu',' vttsssstu','  utttttu','    vuuv'},knee-6,top-2)
        end
        stamp(dot,guardShoulder,32+round(lean*.8),41+dy)
        if hair[i] then movingHead(dot,lean,dy,i)
        else head(dot,lean,dy,eyes,nod) end
        -- At full crouch the eyes alternate without moving the book.
        if not bare then hold(dot,bx,by,true,dy+(dy==16 and chinRow[2] or chinRow[eyes])) end
    end
    -- Follow Sana's crossed feet, keeping Louise's book close to the
    -- shoulder. The skirt lifts toward the front as she springs backward.
    local hop={
        -- feet, shift, drop, lean, grip x/y, hem lift
        [340]={104, 2, 6,-5,41,54,2},
        [341]={105, 0, 1,-7,39,48,4},
        [342]={106, 0, 0,-8,38,46,5},
        [343]={107,-5, 5, 1,45,54,1},
    }
    local function evade(dot,p,i,bare)
        local feet,shift,dy,lean,bx,by,lift=unpack(p)
        local x0=feet%8*80
        for y=58,79 do for x=22,58 do
            local k=sana:get(x0+x,13*80+y)
            if (k>=32 and k<=35) or (k>=96 and k<=99) or (k>=108 and k<=111) then
                dot(x+shift,y,dye[k])
            end
        end end
        tunic(function(x,y,k)
            local hem=math.max(0,y-dy-51)/12
            local flare=round(hem*lift)
            local v=y-round(hem*lift*(x-38)/14)
            if hem>0 then dot(x+flare,v-1,k) end
            dot(x+flare,v,k)
        end,dy,lean,1,63)
        local eyes=feet==107 and 2 or 0
        if hair[i] then movingHead(dot,lean,dy,i)
        else head(dot,lean,dy,eyes,0) end
        if not bare then hold(dot,bx,by,true,dy+chinRow[eyes]) end
    end
    local function idle(dot,i,walk,bare)
        local dy=walk and (2-abs(i%4-2)) or (i==2 and 1 or 0)
        local gaze=i==315
        local lift=i==1 and -1 or gaze and 2 or 0
        uniform(dot,dy,0,0,walk and i)
        if lift<0 then
            -- The resting up-beat lifts the head one row above the uniform.
            -- Keep the original neck and collar in that row.
            for x=37,45 do dot(x,39+dy+lift,base:get(x,39)) end
        end
        if walk then movingHead(dot,0,dy,i)
        else head(dot,gaze and 1 or 0,dy+(gaze and 0 or lift),gaze and 2 or i==3 and 3 or 0,gaze and 1 or 0) end
        -- Allow for the blink even between blinks, avoiding a one-frame jerk.
        if not bare then hold(dot,gaze and 45 or 44,49+dy+lift,false,dy+lift+chinRow[3]) end
    end
    local function pivot(dot,i,bare)
        -- Draw the centre pose symmetrically so it survives the facing flip.
        if i==314 then
            local other=reverse(dot)
            for _,side in ipairs({dot,other}) do
                for y=39,79 do for x=29,40 do
                    local k=base:get(x,y)
                    if y>=48 and y<=56 and k>=32 and k<=36 then k=y<54 and 54 or 50 end
                    if k~=0 and x<40 then side(y>=65 and x-1 or x,y+(y<64 and 1 or 0),k) end
                end end
                for y=17,38 do for x=30,42 do
                    local k=base:get(x,y)
                    if k~=0 then side(x-3,y+1,k) end
                end end
                if not bare then stamp(side,frontGrip,28,45) end
            end
            if bare then return end
            swingBook(dot,36,51,0)
            stamp(dot,gripBook,33,49)
            stamp(other,gripBook,33,49)
        else
            local before=i==6
            uniform(dot,1,before and -1 or 0,0)
            head(dot,before and -3 or 0,1,0,before and -1 or 0)
            if not bare then hold(dot,before and 40 or 42,49,true,1+chinRow[0]) end
        end
    end
    -- Vertical track. y is the centre of the book, not the character.
    -- Separate shoulder, wrist and grip silhouettes for each part of the drop.
    local function press(dot,y,dy,lean)
        local x=54
        if y<=27 then
            stamp(dot,farRaised,47,y+2)
            stamp(dot,highPalm,34,y+2)
        elseif y<=35 then
            stamp(dot,farMiddle,48,y+2)
            stamp(dot,midPalm,34,y+2)
        elseif y<=45 then
            stamp(dot,farBend,47+round(lean*.7),42+dy)
            stamp(dot,bentPalm,35+round(lean*.5),41+dy)
        else
            stamp(dot,farPress,48+round(lean*.5),42+dy)
            stamp(dot,lowPalm,34+round(lean*.7),y-9)
        end
        stamp(dot,flatBook,x-7,y-5)
        stamp(dot,farGripBook,x+5,y)
        stamp(dot,gripBook,x-8,y)
    end
    local strikes={
        -- torso drop, lean, knees, gaze, nod, book height (flat) or hold mode
        [104]={ 0, 0,0,0, 0,'ready'},
        [304]={ 1,-1,1,0, 0,'tuck'},
        [305]={ 3,-2,2,2, 0,'tuck'},
        [105]={ 1,-2,1,0,-1,'lift'},
        [306]={-1,-1,0,0,-1,33},
        [307]={-2, 0,0,0,-1,26},
        [106]={-3, 0,0,0,-1,21},
        [308]={-2, 1,0,0, 0,26},
        [309]={ 0, 2,1,2, 0,34},
        [310]={ 3, 4,2,3, 1,45},
        [107]={ 6, 6,3,3, 2,58},
        [311]={ 7, 6,3,3, 2,60},
        [108]={ 4, 4,2,2, 1,54},
        [312]={ 3, 3,2,0, 1,52},
        [313]={ 2, 1,1,0, 0,'pull'},
        [109]={ 1, 0,0,0, 0,'ready'},
    }
    local function strike(dot,p)
        local dy,lean,knee,eyes,nod,book=unpack(p)
        uniform(dot,dy,lean,knee)
        head(dot,lean,dy,eyes,nod)
        if type(book)=='number' then
            press(dot,book,dy,lean)
        elseif book=='lift' then
            stamp(dot,support,45,42)
            swingBook(dot,45,43,.7)
            stamp(dot,farGripBook,50,46)
            stamp(dot,liftPalm,31,42)
        elseif book=='pull' then
            stamp(dot,support,46,44)
            swingBook(dot,46,50,.65)
            stamp(dot,farGripBook,51,53)
            stamp(dot,cradle,33,43)
        else
            hold(dot,44+lean,49+dy,book=='tuck',dy+math.max(chinRow[3],chinRow[eyes]))
        end
    end
    local brakes={}
    -- Open the cover about the spine. The opposing leaf follows an arc,
    -- then a single loose page lifts and folds back under the thumb.
    local function pages(dot,x,y,spread,pitch,leaf,glint)
        for _,side in ipairs({-1,1}) do
            for n=0,spread do
                local r=n/spread
                local v=y-round(r*(13-spread+side*pitch)+math.sin(r*math.pi)*1.45)
                local u=x+n*side
                dot(u,v+2,125)
                dot(u,v+1,n==spread-1 and 122 or 120)
                dot(u,v,121)
                dot(u,v-1,123)
                dot(u,v-2,n==spread and 122 or 124)
                if n>0 and n<spread then
                    dot(u,v-3,n%3==0 and 123 or 124)
                    if glint and side==1 and n<=glint then dot(u,v-3,122) end
                end
            end
        end
        for k=0,3 do dot(x-1,y+k,125) dot(x,y+k,k==2 and 122 or 121) end
        if leaf then
            for k=0,11 do
                local u=x+round(k*math.cos(leaf))
                local v=y-3-round(k*math.sin(leaf)+math.sin(k*.3)*1.4)
                dot(u,v,123) dot(u,v-1,124)
            end
        end
    end
    -- drop, lean, gaze, spine, opening, tilt, casting elbow and palm,
    -- finger direction, page arc, text glint. Both feet stay anchored.
    local magic={
        [368]={1, 0, 1,48,55, 3,0,35,50,48,43, 0},
        [369]={2, 1, 1,49,56, 6,0,35,51,50,45, 0},
        [370]={2, 1, 1,50,56, 9,0,36,52,49,49, 0,1.1,2},
        [371]={2, 1, 1,51,56,10,0,37,52,52,49, 0,.5,5},
        [372]={1, 1, 1,51,56,10,0,39,52,56,49, 0,nil,8},
        [373]={1, 0, 0,51,56,10,0,39,51,55,45, 0,nil,9},
        [374]={1,-1, 0,50,56,10,0,36,50,51,44, 0},
        [375]={2, 2, 0,50,58,10,0,46,47,58,47, 0},
        [376]={2, 4, 0,50,59,10,0,49,46,61,48, 0},
        [377]={1, 3, 0,50,58,10,0,48,46,60,47, 0,.65},
        [378]={1, 2, 0,50,58,10,0,45,47,57,46, 0,1.2},
        [379]={1, 0, 0,50,56,10,0,41,49,53,46, 0,1.72},
        [380]={1, 0, 0,50,56,10,0,38,51,49,47, 0,2.3},
        [381]={1, 1, 1,50,56,10,0,36,52,46,49, 0,2.82},
        [382]={1, 1, 1,49,55, 8,0,35,52,48,47, 0},
        [383]={1, 0, 0,47,54, 5,0,35,51,46,45, 0},
        [400]={3, 2, 1,50,58,10,1,39,54,56,51, 0,nil,8},
        [401]={4, 3, 1,51,59,10,0,39,55,54,49, 0,nil,9},
        [402]={5, 2, 1,51,60,10,0,38,55,51,48, 1},
        [403]={6, 4, 1,48,62,10,0,46,52,57,53, 1},
        [404]={7, 6, 1,46,64,10,0,50,52,61,58, 1},
        [405]={6, 5, 1,46,63,10,0,49,51,60,56, 1,.65},
        [406]={5, 4, 1,48,61,10,0,46,51,58,52, 1,1.2},
        [407]={3, 2, 1,50,58,10,0,41,51,53,48, 0,1.72},
        [408]={1, 0, 0,51,55,10,1,39,51,56,47, 0,nil,8},
        [409]={0,-1,-1,51,54,10,2,38,49,54,42,-1,nil,9},
        [410]={0,-2,-1,50,53,10,2,36,48,50,41,-1},
        [411]={1,-1,-1,50,53,10,2,43,45,55,40,-1},
        [412]={0, 0,-1,50,52,10,2,47,43,58,36,-1},
        [413]={0,-1,-1,50,53,10,2,46,43,57,37,-1,.65},
        [414]={1,-1,-1,50,54,10,1,43,45,55,40,-1,1.2},
        [415]={1, 0, 0,50,55,10,1,40,48,52,43, 0,1.72},
    }
    local castingHand={
        [-1]={'   ts','  tst','tsst ',' ttu ','  u  '},
        [0] ={'  t  ',' tsts','tssst',' tuu ','  u  '},
        [1] ={' st  ',' tsst',' utsst','  uut'},
    }
    local function cast(dot,p)
        local drop,lean,gaze,x,y,span,pitch,ex,ey,px,py,dir,page,line=unpack(p,1,14)
        uniform(dot,drop,lean,round(drop*.53))
        head(dot,lean,drop,gaze==1 and 2 or 0,gaze)
        local shoulder=round(lean*.7)
        -- Supporting elbow, palm beneath spine, thumb over the near cover.
        taperedLimb(dot,46+shoulder,43+drop,46+shoulder,51+drop,3,2,61,62,63)
        taperedLimb(dot,46+shoulder,51+drop,x+1,y+1,2.3,1.6,33,34,35)
        pages(dot,x,y,span,pitch,page,line)
        stamp(dot,{'  t  s','ttssst',' tttu ','  uu  '},x-1,y)
        taperedLimb(dot,36+shoulder,43+drop,ex,ey,3.4,2.6,60,61,63)
        stamp(dot,{' bbc ','baabc','babcc',' bbcd'},ex-2,ey-3)
        taperedLimb(dot,ex,ey,px,py,2.1,1.35,32,33,35)
        stamp(dot,castingHand[dir],px-1,py-2)
    end
    -- The sleeve, inside of the elbow, wrist and fingers form one silhouette.
    -- Position each drawing relative to the shoulder, with the light on top.
    local turnPage={
        '    bbbc',
        '   baaaab',
        '  baaaaabc',
        '  baaaaabc',
        '  baaabbcd    tu',
        '  cbbccdd    tssstu',
        '   ddtttu  utsssttu',
        '    utsstttsstuuuv',
        '    utssssttuv',
        '     vtttuuv',
        '      vuuv',
    }
    local tracePage={
        '    bbbc',
        '   baaaab',
        '  baaaaabc',
        '  baaaaabc      tu',
        '  baaabbcd    utssstu',
        '  cbbccdd    utsssttu',
        '   ddtttu   utstuvvu',
        '    utsstttssstuv',
        '    utsssssttuv',
        '     vttttuuv',
        '       vuuv',
    }
    local raisePalm={
        '    bbbc           tu',
        '   baaaab       t tsu',
        '  baaaaabc      tssttu',
        '  baaaaabc     utssuv',
        '  baaabbcd    utsstuv',
        '  cbbccdd    utstuv',
        '   ddtttu  uttstuv',
        '    utsstttssstuv',
        '    utsssssstuv',
        '     vttttuuv',
        '       vuuv',
    }
    local openPalm={
        '                   t u',
        '                u tstt',
        '    bbbc        tssstu',
        '   baaaab      utssstu',
        '  baaaaabc    uttttuv',
        '  baaaaabc   utttuv',
        '  baaabbcd  utssu',
        '  cbbccdd  utssuv',
        '   ddtttu utsstu',
        '    utssttssstu',
        '     utsssstuv',
        '      vtttuv',
        '       vuuv',
    }
    local cupPalm={
        '                    t',
        '                u  tsu',
        '    bbbc        tssstu',
        '   baaaab       tssstu',
        '  baaaaabc     utttuv',
        '  baaaaabc    uttuv',
        '  baaabbcd   utssu',
        '  cbbccdd   utssuv',
        '   ddtttu  utssuv',
        '    utsstttsstuv',
        '     utssssstuv',
        '      vttttuv',
        '       vuuuv',
    }
    local liftSpell={
        '                   tu',
        '                 t tsu',
        '                utsssu',
        '                utssuv',
        '                tttuv',
        '    bbbc       utstu',
        '   baaaab     utssu',
        '  baaaaabc   utssuv',
        '  baaaaabc  utssuv',
        '  cbaaabbcdutssuv',
        '   cbbccddtsssuv',
        '    ddttttsstuv',
        '     uttssttuv',
        '      vuuuuv',
    }
    local peakSpell={
        '                      t',
        '                     tst',
        '                   t tst',
        '                   tsstu',
        '                  utssuv',
        '                 utttuv',
        '                utsstu',
        '    bbbbc      utssuv',
        '   baaaaab    utssuv',
        '  baaaaaabc  utssuv',
        '  cbaaaaabcuttssuv',
        '   cbbabbcdtssstuv',
        '    cccdddutttuv',
        '           vuuv',
    }
    local foldWrist={
        '                  tttu',
        '                utssstu',
        '    bbbc       tssstutu',
        '   baaaab     utttuv v',
        '  baaaaabc   utssu',
        '  baaaaabc  utssuv',
        '  baaabbcd utssuv',
        '  cbbccddutsssuv',
        '   ddttttssstuv',
        '    uttssstuv',
        '     vuuuuv',
    }
    local pressPage={
        '    bbbc',
        '   baaaab',
        '  baaaaabb',
        '  baaaaaabc',
        '  cbaaabbcd',
        '   cbbccdduttuu',
        '    ddttttssssttuuu',
        '     utssssssstsssstu',
        '      utttttuutsttttu',
        '       vuuuv   vuuvv',
    }
    local settlePage={
        '    bbbc',
        '   baaaab',
        '  baaaaabc',
        '  baaaaabc',
        '  baaabbcd     tt',
        '  cbbccdd    utsssttu',
        '   ddtttu  uttsssttuv',
        '    utsssttssstuuuv',
        '     utssssstuv',
        '      vtttuuv',
        '       vuuv',
    }
    -- Opening and closing use dedicated cells so that the orb attack keeps
    -- its own reach. The last column reduces the spread of the covers.
    -- drop, lean, eyes, nod, spine x/y, pitch, arm, arm rise, leaf, wind, mouth, step, spread
    local chantKeys={
        [465]={ 1, 0,2, 1,49,54,0,hugged,    0,nil, 0,0,0,3},
        [466]={ 2, 1,2, 1,49,55,0,turnPage,  0,nil, 0,0,0,6},
        [432]={ 2, 1,2, 1,51,55,0,turnPage,  0,1.15,0,0,1},
        [433]={ 2, 1,2, 1,51,54,1,tracePage, 0, .35,1,1,3},
        [434]={ 1, 1,2, 1,51,53,1,tracePage, 1,nil, 1,1,4},
        [435]={ 0, 0,3, 0,52,52,2,raisePalm, 0, .45,2,1,5},
        [436]={ 0,-1,3, 0,52,52,2,openPalm,  2, .82,1,1,5},
        [437]={-1,-1,3, 0,52,51,2,openPalm,  2,1.04,2,2,5},
        [438]={ 0,-1,3, 0,52,52,2,cupPalm,   2, .63,3,0,5},
        [439]={-1,-1,0, 0,52,51,2,cupPalm,   2, .70,3,0,5},
        [440]={-2,-2,0,-1,51,51,1,liftSpell, 5,1.12,3,1,5},
        [441]={-2,-2,0,-1,51,51,1,peakSpell, 7,1.12,3,1,5},
        [442]={-1, 0,0, 0,51,52,1,foldWrist, 2,2.19,3,1,5},
        [443]={ 4, 5,2, 1,53,59,0,pressPage, 0,2.93,4,0,5},
        [444]={ 5, 5,2, 1,53,60,0,pressPage, 0,nil, 3,0,5},
        [445]={ 3, 3,0, 0,52,57,0,settlePage,0, .27,2,0,5},
        [446]={ 2, 2,0, 0,52,56,1,settlePage,0, .42,1,0,4},
        [447]={ 1, 1,2, 1,51,55,0,turnPage,  0, .22,1,0,2},
        [464]={ 1, 0,2, 1,51,54,1,raisePalm, 0,nil, 1,0,4},
        [467]={ 1, 1,2, 1,49,55,0,turnPage,  0,nil, 0,0,0,8},
        [468]={ 1, 0,2, 1,48,54,0,hugged,    0,nil, 0,0,0,5},
    }
    local bookSleeve={
        ' bbbc',' bbbbc',' cbbbc',' cbbbcc','  cbccd','  cdddu',
        '   uttuv','   uttuv','   uttuv','   utuv','   vuv',
    }
    local bookWrist={
        ' utuv',' utuv',' uttuv','  uttuv','  vtttuv','   vuuv',
    }
    local bookPalm={
        '     tu',
        '    tstu',
        'uut ttuv',
        ' vuttuv',
        '  vuv',
    }
    local function chant(dot,p,bare)
        local y,l,e,n,bx,by,pitch,arm,rise,leaf,wind,mouth,step,spread=unpack(p,1,14)
        local function cloth(x,v,k)
            if v>=65 and (k<=35 or k>=56 and k<=59 or k>=72 and k<=75) then
                local d=round(step*math.min(1,(v-64)/10))
                x=x+(x<42 and -d or 0)
            elseif v>=53+y and v<=64+y and (k>=48 and k<=50 or k>=68 and k<=71) then
                local t=(v-53-y)/11
                if x<39 then
                    for j=0,round(wind*t) do dot(x-j,v-round(j*t*.68),k) end
                    return
                end
            end
            dot(x,v,k)
        end
        uniform(cloth,y,l,round(math.max(0,y)*.45))
        local function curls(x,v,k)
            if x<35+l and v>=29+y and k>=44 and k<=47 then
                local j=round((v-29-y)*wind/11)
                for h=0,j do dot(x-h,v-round(h*.6),k) end
            else dot(x,v,k) end
        end
        head(curls,l,y,e,n)
        if mouth>0 then
            local mx,my=44+l,37+y
            dot(mx,my,36) dot(mx+1,my,36)
            if mouth==2 then dot(mx,my+1,39) dot(mx+1,my+1,39) end
        end
        if bare then return end
        local shoulder=round(l*.7)
        stamp(dot,bookSleeve,43+shoulder,41+y)
        stamp(dot,bookWrist,bx-7,by-4)
        -- Fill the centre crease visible between the pressing fingers.
        dot(bx,by-4,123)
        dot(bx,by-3,123)
        pages(dot,bx,by,spread or 11,pitch,leaf,not spread and 8)
        stamp(dot,bookPalm,bx-4,by-1)
        stamp(dot,arm,32+shoulder,41+y-rise)
    end
    -- Z follows the native caster's spine, grip and turning leaf. Read
    -- only the book colours from the installed sheet, tinting the cover
    -- with Louise's leather and gilt. Keep her head, cuffs and uniform.
    local leather={
        [112]=124,[113]=124,[114]=123,[115]=122,[117]=123,[118]=122,
        [120]=121,[121]=120,[122]=125,[123]=125,[171]=121
    }
    local function flip(dot,step)
        local low=step==0
        local dx=low and -1 or 2
        local gy=({52,46,47,48,47})[step+1]
        uniform(dot,0,0,0)
        head(dot,step==1 and 1 or 0,0,step==3 and 3 or 0,0)
        stamp(dot,bookSleeve,43,41)
        taperedLimb(dot,47,48,52,gy+2,2.1,1.6,33,34,35)
        stamp(dot,raisedCuff,32,40)
        stamp(dot,bookSleeve,32,41)
        stamp(dot,gripBook,34,48)
        taperedLimb(dot,36,49,low and 45 or 46,low and 47 or 42,2.3,1.7,32,33,35)
        stamp(dot,gripBook,low and 43 or 44,low and 44 or 40)
        for y=29,56 do for x=37,61 do
            local k=leather[sana:get(step*80+x,800+y)]
            if k then dot(x+dx,y,k) end
        end end
        stamp(dot,farGripBook,low and 51 or 50,gy-1)
    end
    local function frame(i)
        local x0,y0 = i%8*80, floor(i/8)*80
        local function dot(x,y,k)
            if x>=0 and x<80 and y>=0 and y<80 then sheet:set(x0+x,y0+y,k) end
        end
        -- A tapered stroke with its own light and shadow ramps.
        local function stroke(draw,x,y,X,Y,r,a,b,c)
            local dx,dy=X-x,Y-y
            local d=math.max(abs(dx),abs(dy),1)
            for j=0,d do
                local u,v=round(x+dx*j/d),round(y+dy*j/d)
                for h=-r,r do for w=-r,r do
                    if w*w+h*h<=r*r+1 then
                        draw(u+w,v+h, (w==r or h==r) and c or (w<0 and h<r-1) and a or b)
                    end
                end end
            end
        end
        local function leg(draw,x,y,k,l,u,v,far)
            local f=far and 2 or 0
            stroke(draw,x,y,k,l,2,32+f,33+f,35)
            stroke(draw,k,l,u,v,2,72+f,73+f,75)
            stroke(draw,u,v-1,u,v+2,2,56+f,57+f,59)
            stroke(draw,u-1,v+2,u+4,v+2,2,56+f,57+f,59)
            stroke(draw,u-2,v+4,u+5,v+4,0,59,59,59)
        end
        local function pose(draw,dy,lean,back,front,key)
            local function offset(y) return round(lean * math.min(1,(60-y)/26)) end
            leg(draw,44,60+dy,back[1],back[2],back[3],back[4],true)
            leg(draw,38,60+dy,front[1],front[2],front[3],front[4],false)
            -- Keep the collar, belt and pleats. Remove the idle sleeves under the new arms.
            for y=39,64 do
                for x=29,53 do
                    local k=base:get(x,y)
                    if y>=48 and k>=32 and k<=36 then k=x<38 and (y<54 and 54 or 50) or 0 end
                    if y>42 and y<=48 and k>=60 and k<=63 and (x<39 or x>=47) then k=0 end
                    if k~=0 and not (y==39 and k>=44 and k<=47) then
                        local flare=round(math.max(0,y-51)*abs(lean)/38)
                        local xx=x+offset(y)
                        if x<40 then
                            for j=0,flare do draw(xx-j,y+dy,k) end
                        else draw(xx,y+dy,k) end
                    end
                end
            end
            movingHead(draw,lean,dy,key,true)
        end
        if i>=16 and i<=21 then
            run(i-16,dot)
        elseif i>=344 and i<=348 then
            flip(dot,i-344)
        elseif chantKeys[i] then
            chant(dot,chantKeys[i])
        elseif magic[i] then
            cast(dot,magic[i])
        elseif jumpPose[i] then
            jump(i,dot)
        elseif hop[i] then
            evade(dot,hop[i],i)
        elseif strikes[i] then
            strike(dot,strikes[i])
        elseif i<=3 or i==315 or (i>=128 and i<=131) then
            idle(dot,i)
        elseif i>=8 and i<=15 then
            idle(dot,i,true)
        elseif i==6 or i==7 or i==314 then
            pivot(dot,i)
        elseif stops[i] then
            if i==46 then
                for _,key in ipairs({'brake','pitch','recoil','settle'}) do
                    local tile=s.image(80,80,base.pal)
                    skid(function(x,y,k) tile:set(x,y,k) end,pose,key)
                    brakes[key]=tile
                end
            end
            stop(dot,stops[i],i)
        elseif guards[i] then
            guard(dot,guards[i])
        else
            sheet:blit(base,0,0,80,80,x0,y0)
        end
        local j=i+(i>=304 and 16 or 152)
        for y=0,79 do for x=0,79 do
            sheet:set(j%8*80+79-x,floor(j/8)*80+y,sheet:get(x0+x,y0+y))
        end end
    end
    for i=0,151 do frame(i) end
    for i=304,319 do frame(i) end
    for i=336,348 do frame(i) end
    for i=368,383 do frame(i) end
    for i=400,415 do frame(i) end
    for i in pairs(chantKeys) do frame(i) end
    local sliding=sheet:clone()
    for _,side in ipairs({0,152}) do
        for i=side+8,side+21 do
            local x0,y0=i%8*80,floor(i/8)*80
            local f=i-side
            local brakeTile=f>=16 and brakes.brake or f==8 and brakes.pitch
                or f==9 and brakes.recoil or brakes.settle
            for y=0,79 do for x=0,79 do
                sliding:set(x0+(side==0 and x or 79-x),y0+y,brakeTile:get(x,y))
            end end
        end
    end
    -- Keep the boot contacts, hair and cloth from each locomotion cell.
    -- The far arm passes behind the vest, the leading palm above the belt.
    -- Each pose uses two short vectors per arm, measured from the moving
    -- shoulder, plus a wrist sprite. The forearm never follows the rocks.
    local cuffs={
        ['-2 8 6 4 fist 0']={-4,-2,{'  bbbb',' baaaab','baaaaaab','baaaaabb','baaabbbb','cabbbbcc',' cccccc','dddddcc',' sttdd',' sttt','  tttt','  tttts','   tttts','    ttttttt','      ttsstu','       tsttu','        uuu',}},
        ['-3 8 7 1 fist 0']={-4,-2,{'  bbbb',' baaaab','baaaaaab','baaaaabb','aaaabbbb','ccbbbbcc','dcccccc',' dddcc',' tttd',' tttss  ttt',' tttttstsstu','  utttttsttu','    uuuuuuu',}},
        ['-3 8 7 3 fist 0']={-4,-2,{'  bbbb',' baaaab','baaaaaab','baaaaabb','aaaabbbb','ccbbbbcc','dcccccc',' dddcc','sttud',' ttt',' tttss',' tttttss','  ttttttttt','    uuttsstu','       tsttu','        uuu',}},
        ['-4 7 5 5 loose 0']={-5,-2,{'   baab',' baaaaab',' baaaaaab',' aaaaabbb','caaabbbbc',' ccbbbbc',' ddccccc',' sddccc',' tttd',' ttt',' tttt',' ttttt','  ttttt','   tttttt','    tttsst','      tttu','       uuu',}},
        ['-4 7 6 5 fist 0']={-5,-2,{'   baab',' baaaaab',' baaaaaab',' aaaaabbb','caaabbbbc',' ccbbbbc',' ddccccc',' sddccc',' tttd',' tttt',' tttt','  tttt','  ttttt','    tttttt','     ttsstu','      tsttu','       uuu',}},
        ['-4 7 6 5 loose 0']={-5,-2,{'   baab',' baaaaab',' baaaaaab',' aaaaabbb','caaabbbbc',' ccbbbbc',' ddccccc',' sddccc',' tttd',' tttt',' tttt','  tttt','  ttttt','    tttttt','     tttsst','       tttu','        uuu',}},
        ['-4 7 7 2 fist 0']={-5,-2,{'   baab',' baaaaab',' baaaaaab',' aaaaabbb','caaabbbbc',' ccbbbbc',' ddccccc',' sddccc',' tttd',' tttsss ttt','  ttttttsstu','   uuuttsttu','       uuuu',}},
        ['-5 6 7 3 fist 0']={-5,-2,{'  bbaab',' baaaaab',' aaaaaab','caaaaabbb','ccaabbbb','ddcbbbcc','sddcccc','stddcc','tttds','tttttss',' ttttttttt','   uuttsstu','      tsttu','       uuu',}},
        ['-5 7 5 6 loose 0']={-5,-2,{'  bbaab',' baaaaab',' aaaaaaab','baaaaabbb',' caabbbbc','dccbbbcc','sddcbccc','stddccc','sttud','ttt','tttt','tttt',' tttt','  tttt','   ttttt','    ttsst','     tttu','      uuu',}},
        ['-5 7 6 5 fist 0']={-5,-2,{'  bbaab',' baaaaab',' aaaaaaab','baaaaabbb',' caabbbbc','dccbbbcc','sddcbccc','stddccc','sttud','tttt','tttt',' tttt',' ttttt','   tttttt','    ttsstu','     tsttu','      uuu',}},
        ['-5 7 6 5 loose 0']={-5,-2,{'  bbaab',' baaaaab',' aaaaaaab','baaaaabbb',' caabbbbc','dccbbbcc','sddcbccc','stddccc','sttud','tttt','tttt',' tttt',' ttttt','   tttttt','    tttsst','      tttu','       uuu',}},
        ['-6 5 5 6 fist 0']={-6,-3,{'     b','   baaab','  baaaaab',' baaaaaab',' caaaabbb','ddcabbbbc','sddcbbbcc','stddcccc','sttdcc','sttt','tttt',' tttt','  tttt','   ttttt','    tsstu','    tsttu','     uuu',}},
        ['-6 5 6 4 fist 0']={-6,-3,{'     b','   baaab','  baaaaab',' baaaaaab',' caaaabbb','ddcabbbbc',' ddcbbbcc','stddcccc','sttdcc','tttts',' tttts','  ttttttt','    ttsstu','     tsttu','      uuu',}},
        ['-6 6 3 7 loose 0']={-6,-2,{'   baaab','  baaaaab',' baaaaaab',' caaaabbb',' dcaabbbb',' ddcbbbcc','ssddcccc','sttddcc','stu','ttt','ttt','tttt','tttt',' ttt',' ttttt','  ttsst','   tttu','    uuu',}},
        ['-6 6 4 6 loose 0']={-6,-2,{'   baaab','  baaaaab',' baaaaaab',' caaaabbb',' dcaabbbb',' ddcbbbcc','ssddcccc','sttddcc','sttu','ttt','tttt','tttt',' tttt','  ttttt','   ttsst','    tttu','     uuu',}},
        ['-6 6 5 5 fist 0']={-6,-2,{'   baaab','  baaaaab',' baaaaaab',' caaaabbb',' dcaabbbb',' ddcbbbcc','ssddcccc','sttddcc','sttu','tttt','ttttt',' ttttt','  tttttt','   ttsstu','    tsttu','     uuu',}},
        ['-6 6 5 6 fist 0']={-6,-2,{'   baaab','  baaaaab',' baaaaaab',' caaaabbb',' dcaabbbb',' ddcbbbcc','ssddcccc','sttddcc','sttu','tttt','tttt',' tttt','  tttt','   ttttt','    tsstu','    tsttu','     uuu',}},
        ['-6 6 5 6 loose 0']={-6,-2,{'   baaab','  baaaaab',' baaaaaab',' caaaabbb',' dcaabbbb',' ddcbbbcc','ssddcccc','sttddcc','sttu','tttt','tttt',' tttt','  tttt','   ttttt','    ttsst','     tttu','      uuu',}},
        ['-6 6 6 5 fist 0']={-6,-2,{'   baaab','  baaaaab',' baaaaaab',' caaaabbb',' dcaabbbb',' ddcbbbcc','ssddcccc','sttddcc','sttt','tttt',' tttt',' ttttt','   tttttt','    ttsstu','     tsttu','      uuu',}},
        ['-6 7 5 5 loose 0']={-6,-2,{'   bbaab','  baaaaab',' baaaaaab',' caaaaabbb',' ccaabbbb',' ddcbbbcc',' sddcccc','sttddcc','sttud','tttt','tttt','ttttt',' ttttt','  tttttt','   tttsst','     tttu','      uuu',}},
        ['-7 -3 -4 6 hook 0']={-14,-4,{'          dcabb','      sssddcaaab','     ssttdcaaaaab','    sstuudcaaaabb','    stuudcaaabbbb','   sttu  cabbbbcc',' ttstu    bbbccc','tsstu      bccc','uttt','uuu',}},
        ['-7 -4 -5 6 hook 0']={-15,-5,{'             c','       ssssdcaabb','     sstttddcaaaa','     sttuudcaaaaab','    sttuudccaaabbb','   sstu   caaabbbb',' ttstu    babbbbcc','tsstu      bbbccc','uttt         ccc','uuu',}},
        ['-7 3 1 7 hook 0']={-8,-3,{'     bbbb','    baaaab','   caaaaaab','  dcaaaaabb','  sdcaabbbb',' ssdcbbbbbc',' stddcbbcc','sttudcccc','sttu','sttu','sttt',' ttt',' ttt',' tsst',' tttu','  uuu',}},
        ['-7 3 2 8 hook 0']={-8,-3,{'     bbbb','    baaaab','   caaaaaab','  dcaaaaabb','  sdcaabbbb',' ssdcbbbbbc',' stddcbbcc','sstudcccc','sttu',' ttt',' ttt',' ttt',' ttt','  ttt','  tsst','  tttu','   uuu',}},
        ['-7 4 2 7 hook 0']={-8,-3,{'      bbb','    baaaab','   baaaaaab','   caaaaabb','  dccaaabbb','  sdcabbbbc',' ssddcbbcc',' sttdccccc','sstu  c','sttt',' ttt',' ttt',' ttt','  ttt','  tsst','  tttu','   uuu',}},
        ['-7 4 3 7 hook 1']={-7,-2,{'    baaab','   aaaaabb','  caaabbbb',' dccbbbbbb',' tdcbbbbbc','ttddcbbcc','tuudcccc','tuu','uuu','uuuu','uuuu',' uuu',' uuutt','  utsst','   tttu','    uuu',}},
        ['-7 4 4 6 hook 0']={-7,-3,{'     bbb','   baaaab','  baaaaaab','  caaaaabb',' dccaaabbb',' sdcabbbbc','ssddcbbcc','sttdccccc','stt  c','tttt','tttt',' tttt','  ttttt','   ttsst','    tttu','     uuu',}},
        ['-7 4 4 7 hook 0']={-7,-3,{'     bbb','   baaaab','  baaaaaab','  caaaaabb',' dccaaabbb',' sdcabbbbc','ssddcbbcc','sttdccccc','stt  c','tttt','tttt',' tttt','  ttt','  ttttt','   ttsst','    tttu','     uuu',}},
        ['-7 4 5 6 fist 0']={-7,-3,{'     bbb','   baaaab','  baaaaaab','  caaaaabb',' dccaaabbb',' sdcabbbbc','ssddcbbcc','sttdccccc','sttt c','tttt',' tttt','  tttt','   ttttt','    tsstu','    tsttu','     uuu',}},
        ['-7 5 6 4 hook 0']={-7,-3,{'     bbb','   bbaaab','  baaaaaab','  caaaaaab',' dcaaaabbb',' sdcabbbbc',' sddcbbccc','sstdccccc','sttud c','tttts',' tttts','  ttttstt','    tttsst','      tttu','       uuu',}},
        ['-8 0 -2 7 hook 0']={-12,-4,{'          b','        caaabb','       dcaaaaab','     ssdcaaaabb','   ssttdcaaabbb','   sttudcabbbbc','  sttuudcbbbccc','  sttu  cbbccc','  stu     c','  ttu',' ttt','tsst','uttt','uuu',}},
        ['-8 1 2 7 fist 0']={-9,-3,{'     bbaabb','   dcaaaaaab','   dcaaaaaab','  ssdcaaabbb',' sstdcabbbbc',' studcbbbbcc','sttudcbbccc',' ttt  ccc',' ttt',' ttt','  ttt',' tsstu',' tsttu','  uuu',}},
        ['-8 1 2 8 hook 0']={-9,-3,{'     bbaabb','   dcaaaaaab','   dcaaaaaab','  ssdcaaabbb',' sttdcabbbbc','sstudcbbbbcc','sttudcbbccc',' ttt  ccc',' ttt',' ttt',' ttt','  ttt','  tsst','  tttu','   uuu',}},
        ['-8 2 1 7 hook 1']={-9,-3,{'      bbbb','     baaaab','   dcaaaabbb','   ddcabbbbb',' tttdcbbbbbb',' tuudcbbbbcc','ttuvdcbbccc','tuuvd ccc','tuuv','tuuu',' uuu',' utt',' tsst',' tttu','  uuu',}},
        ['-8 2 1 8 hook 0']={-9,-3,{'      bbbb','    caaaaab','   dcaaaaaab','   ddcaaabbb',' sssdcaabbbb',' sttdcbbbbcc','sstudcbbccc','sttud cccc','sttu','sttt',' ttt',' ttt',' ttt',' tsst',' tttu','  uuu',}},
        ['-8 2 3 7 fist 0']={-8,-3,{'     bbbb','   caaaaab','  dcaaaaaab','  ddcaaabbb',' ssdcaabbbb','sttdcbbbbcc','studcbbccc','tttd cccc','tttt','tttt',' ttt',' ttttt','  tsstu','  tsttu','   uuu',}},
        ['0 8 7 -3 fist 0']={-4,-2,{'  bbbbb',' baaaaab',' baaaaab',' aaaaabb','baaaabbbb  ttt',' aabbbbc  tsstu',' ccccccc  tsttu','  dddddssssuuu','   tttssttuu','   tttttuuu','    uuuuu',}},
        ['0 8 7 3 fist 0']={-4,-2,{'  bbbbb',' baaaaab',' baaaaab',' aaaaabb','baaaabbbb',' aabbbbc',' ccccccc','  ddddd','   tttt','   tttt','   ttttss','    tttttss','     utttttttt','       uuttsstu','          tsttu','           uuu',}},
        ['1 8 7 3 down 1']={-3,-2,{'  bbbb',' baaaa','baaaabb','baabbbb','bbbbbbb','bbbbbbc',' bbcccc',' ccdddd',' dduuu','   uuuu','   uuuutt','    uuuuutt','     vuuuuuttt','       vvutssttu','          vuttst','             uu',}},
        ['2 8 8 1 down 1']={-3,-2,{'  bbbb',' baaaab','baaaabb','baabbbbb','babbbbbb','bbbbbbcc',' bbcccc','  cddddd','  dduuu','    uuuttt','    uuuuuutttttt','     vvuuuuutssttu','        vvvvvuttst','               uu',}},
        ['3 7 5 -7 fist 0']={-3,-3,{'           ttt','  bbbb    tsstu',' baaaab   tsttu','baaaaaab  suuu','baaaaabb stu','baaabbbbsttu','babbbbccstu',' bbbccddtuu','  ccdddttu','   dttttu','     uuu',}},
        ['3 7 6 -3 fist 1']={-3,-2,{'  bbbb',' baaaab',' aaaabb','baabbbbb    ttt','babbbbbb   tsstu',' bbbbbcc   tsttu',' bbbccdd tttuuu','  ccdddttuuuv','   duuuuuuvv','     vvvvv',}},
        ['3 7 6 -5 fist 0']={-3,-2,{'  bbbb',' baaaab     ttt','baaaaaab   tsstu','baaaaabb   tsttu','baaabbbb  ssuuu','babbbbcc sstu',' bbbccddsttu','  ccdddsttu','   dtttttu','     uuuu',}},
        ['3 7 7 -1 down 1']={-3,-2,{'  bbbb',' baaaab',' aaaabb','baabbbbb','babbbbbb',' bbbbbcc',' bbbccdd','  ccdddutttttttt','   duuuuuuuutssttu','     vuuuuuvvuttst','       vvvv    uu',}},
        ['3 8 7 -4 fist 0']={-3,-2,{'  bbbb',' baaaab','baaaaaab','baaaaabb     ttt','baaabbbb    tsstu','babbbbcc    tsttu',' bbbcccd  sssuuu','  ccdddtsssttu','   dtttssttuu','    tttttuu','     uuuuu',}},
        ['4 7 5 -7 fist 0']={-3,-3,{'            ttt','  baab     tsstu',' baaaaab   tsttu','baaaaaab   suuu','baaaaabb  stu','baaabbbbcsttu',' abbbbccsstu',' bbbccddstuu','  bccddtttu','    dttttu','      uuu',}},
        ['4 7 6 -4 fist 1']={-2,-2,{' bbbb','baaaab','aaaabbb     ttt','aabbbbb    tsstu','abbbbbb    tsttu','bbbbbcc   ttuuu',' bbccdd ttuuv','  ccdduttuuv','   duuuuuvv','     vvvvv',}},
        ['4 7 7 -3 down 1']={-2,-2,{' bbbb','baaaab','aaaabbb','aabbbbb','abbbbbb','bbbbbcc     tttt',' bbccdd  ttttssttu','  ccddutttuuvuttst','   duuuuuuvvv  uu','     vvvvvv',}},
        ['5 6 3 -7 seal 1']={-2,-2,{' baab','baaaaa','aaaabbb','aabbbbb','bbbbbbcc','bbbbbcdd      ttsstt',' bbccddttttttttttttstt','  ccdduuuuuuuuvuuvtt u','    dvvuuuvvvv  v  u','        vv',}},
        ['5 6 4 -7 seal 1']={-2,-2,{' baab','baaaaa','aaaabbb','aabbbbb','bbbbbbcc','bbbbbcdd      ttsstt',' bbccddttttttttttttstt','  ccdduuuuuuuuvuuvtt u','    dvvuuuvvvv  v  u','        vv',}},
        ['5 6 5 -5 fist 1']={-2,-2,{' baab       ttt','baaaaa     tsstu','aaaabbb    tsttu','aabbbbb   ttuuu','bbbbbbcc ttuv','bbbbbcddttuvv',' bbccddtuuvv','  ccdduuuvv','    dvvvvv',}},
        ['5 6 6 -5 seal 1']={-2,-2,{' baab','baaaaa','aaaabbb','aabbbbb','bbbbbbcc','bbbbbcdd      ttsstt',' bbccddttttttttttttstt','  ccdduuuuuuuuvuuvtt u','    dvvuuuvvvv  v  u','        vv',}},
        ['5 6 6 -5 wall 1']={-2,-2,{' baab','baaaaa','aaaabbb','aabbbbb','bbbbbbcc','bbbbbcdd',' bbccddtttttttttsstt','  ccdduuuutuuutttttstt','    dvvuuuuuvvvuuvtt u','       vvvvv    v  u',}},
        ['5 7 3 -7 seal 1']={-2,-2,{' babb','baaaab','aaaabbb','aabbbbb','abbbbbc','bbbbbccd',' bbbcddt      ttsstt','  ccdduutttttttttttstt','   duuuuuuuuuuvuuvtt u','      vuuuvvvv  v  u','        vv',}},
        ['5 7 6 -6 fist 0']={-3,-2,{'  baabb       ttt',' baaaaab     tsstu','baaaaaab     tsttu','baaaaabbb    suuu','baaabbbc   sstu',' bbbbbccd sstu',' bbbbcddssstuu','  bccddttttuu','    dtttttuu','       uuuu',}},
        ['6 5 3 -8 seal 1']={-2,-2,{' baabb','baaaaab','aaaabbbb','aabbbbbc','bbbbbbcdd',' bbbbcddtttttttttsstt','  bccdduuuttuuutttttstt','    cdvuuuuuuvvvuuvtt u','        vvvvv    v  u',}},
        ['6 5 4 -7 fist 1']={-2,-5,{'            ttt','           tsstu','           tsttu',' baabb     tuuu','baaaaab   tuu','aaaabbbb  tuv','aabbbbbc tuuv','bbbbbbcddtuv',' bbbbcddtuvv','  bccdduuvv','    cdvvvv',}},
        ['6 5 4 -7 seal 1']={-2,-2,{' baabb','baaaaab','aaaabbbb','aabbbbbc','bbbbbbcdd',' bbbbcddtttttttttsstt','  bccdduuuttuuutttttstt','    cdvuuuuuuvvvuuvtt u','        vvvvv    v  u',}},
        ['6 5 5 -7 wall 1']={-2,-2,{' baabb','baaaaab','aaaabbbb','aabbbbbc','bbbbbbcdd',' bbbbcddtt','  bccdduuutttttttsstt','    cdvuuuuuuuutttttstt','        vvvvvvvvuuvtt u','                 v  u',}},
        ['6 5 6 -6 wall 1']={-2,-2,{' baabb','baaaaab','aaaabbbb','aabbbbbc','bbbbbbcdd',' bbbbcddtt','  bccdduuutttttttsstt','    cdvuuuuuuuutttttstt','        vvvvvvvvuuvtt u','                 v  u',}},
        ['6 6 3 -6 fist 1']={-2,-3,{'           ttt',' baabb    tsstu','baaaaab   tsttu','aaaabbb   tuuu','aabbbbbc tuu','bbbbbbcd tuv','bbbbbcddtuuv',' bbccdduuuv','   cdduuuvv','      vvvv',}},
        ['6 6 3 -7 seal 1']={-2,-2,{' baabb','baaaaab','aaaabbb','aabbbbbc','bbbbbbcd','bbbbbcdd       ttsstt',' bbccdduttttttttttttstt','   cdduuuuuuuuuvuuvtt u','      vvuuuvvvv  v  u','        vvv',}},
        ['6 6 3 -8 seal 1']={-2,-2,{' baabb','baaaaab','aaaabbb','aabbbbbc','bbbbbbcd','bbbbbcdd       ttsstt',' bbccdduttttttttttttstt','   cdduuuuuuuuuvuuvtt u','      vvuuuvvvv  v  u','        vvv',}},
        ['6 6 4 -7 seal 1']={-2,-2,{' baabb','baaaaab','aaaabbb','aabbbbbc','bbbbbbcd','bbbbbcdd       ttsstt',' bbccdduttttttttttttstt','   cdduuuuuuuuuvuuvtt u','      vvuuuvvvv  v  u','        vvv',}},
        ['6 6 4 -7 wall 1']={-2,-2,{' baabb','baaaaab','aaaabbb','aabbbbbc','bbbbbbcd','bbbbbcdd',' bbccddutttttttttsstt','   cdduuuuttuuutttttstt','      vvuuuuuvvvuuvtt u','        vvvvv    v  u',}},
        ['6 6 5 -6 fist 1']={-2,-3,{'             ttt',' baabb      tsstu','baaaaab     tsttu','aaaabbb     tuuu','aabbbbbc   tuv','bbbbbbcd  tuuv','bbbbbcddttuuv',' bbccddutuuv','   cdduuuuvv','      vvvv',}},
        ['6 6 5 -6 wall 1']={-2,-2,{' baabb','baaaaab','aaaabbb','aabbbbbc','bbbbbbcd','bbbbbcdd',' bbccddutttttttttsstt','   cdduuuuttuuutttttstt','      vvuuuuuvvvuuvtt u','        vvvvv    v  u',}},
        ['6 6 6 -5 fist 1']={-2,-2,{' baabb        ttt','baaaaab      tsstu','aaaabbb      tsttu','aabbbbbc    ttuuu','bbbbbbcd   ttuv','bbbbbcddtttuuv',' bbccdduttuuv','   cdduuuuuv','      vvvvv',}},
        ['6 6 6 -6 wall 1']={-2,-2,{' baabb','baaaaab','aaaabbb','aabbbbbc','bbbbbbcd','bbbbbcdd',' bbccddutttttttttsstt','   cdduuuuttuuutttttstt','      vvuuuuuvvvuuvtt u','        vvvvv    v  u',}},
        ['7 1 4 -7 wall 1']={-2,-3,{'  bbbb',' baaaabc','baaaabbcd','baabbbcdtttttt','bbbbbbcduuuuuuttttsstt','bbbbbbcdvvvuuuuutttttstt',' bbbcccd   vvvvvvuuvtt u','                  v  u',}},
        ['7 1 5 -6 wall 1']={-2,-3,{'  bbbb',' baaaabc','baaaabbcd','baabbbcdtttttt','bbbbbbcduuuuuuttttsstt','bbbbbbcdvvvuuuuutttttstt',' bbbcccd   vvvvvvuuvtt u','                  v  u',}},
        ['7 2 3 -8 fist 1']={-2,-9,{'           ttt','          tsstu','          tsttu','           uuu','           tuv','          tuv','  bbb     tuv',' baaaab  tuuv','baaaabbcdtuv','baabbbbcduuv','bbbbbbcduuvv','bbbbbbcdvvv',' bbbcccdv','   cccd',}},
        ['7 3 3 -8 fist 1']={-2,-8,{'           ttt','          tsstu','          tsttu','           uuu','           tuv','   bb     tuv',' baaaab   tuv','baaaabbc tuuv','baaabbbcdtuv','babbbbcdtuuv','bbbbbbcduuvv',' bbbbcddvvv','   cccd',}},
        ['7 3 4 -7 seal 1']={-2,-3,{'   bb',' baaaab','baaaabbc','baaabbbcd','babbbbcdttt','bbbbbbcduuttttttttsstt',' bbbbcdduuuuuuuutttttstt','   cccdvvvvvvvvvvuuvtt u','                  v  u',}},
        ['7 3 4 -7 wall 1']={-2,-3,{'   bb',' baaaab','baaaabbc','baaabbbcd','babbbbcdtt','bbbbbbcduutttt',' bbbbcdduuuuuuttttsstt','   cccdvvvvuuuuutttttstt','            vvvvvuuvtt u','                  v  u',}},
        ['7 4 2 -8 seal 1']={-2,-2,{' baaab','baaaabb','baaabbbc','babbbbccd','bbbbbbcdttttttttttsstt',' bbbbcdduuuttuuutttttstt','  bcccdvuuuuuuvvvuuvtt u','        vvvvvv    v  u',}},
        ['7 4 3 -8 seal 1']={-2,-2,{' baaab','baaaabb','baaabbbc','babbbbccd','bbbbbbcdttttttttttsstt',' bbbbcdduuuttuuutttttstt','  bcccdvuuuuuuvvvuuvtt u','        vvvvvv    v  u',}},
        ['7 4 4 -7 wall 1']={-2,-2,{' baaab','baaaabb','baaabbbc','babbbbccd','bbbbbbcdttt',' bbbbcdduuttttttttsstt','  bcccdvuuuuuuuutttttstt','        vvvvvvvvvuuvtt u','                  v  u',}},
        ['7 5 2 -8 seal 1']={-2,-2,{' baaab','baaaaab','aaaabbbc','babbbbbcd','bbbbbbcdt',' bbbbcddttttttttttsstt','  bcccduuuuttuuutttttstt','     dvvuuuuuuvvvuuvtt u','         vvvvv    v  u',}},
        ['7 5 5 -7 wall 1']={-2,-2,{' baaab','baaaaab','aaaabbbc','babbbbbcd','bbbbbbcdt',' bbbbcddutt','  bcccduuuttttttttsstt','     dvvuuuuuuuutttttstt','        vvvvvvvvvuuvtt u','                  v  u',}},
        ['7 5 6 -6 wall 1']={-2,-2,{' baaab','baaaaab','aaaabbbc','babbbbbcd','bbbbbbcdt',' bbbbcddutt','  bcccduuuttttttttsstt','     dvvuuuuuuuutttttstt','        vvvvvvvvvuuvtt u','                  v  u',}},
        ['8 -1 2 -8 wall 1']={-2,-3,{'  baaacd','baaaaacdttttttt','baaabbcduuuuuuuttttsstt','babbbbcduvvvuuuuutttttstt','bbbbbbbcdvvvvvvvvvuuvtt u',' bbbbcccd          v  u','  bccc',}},
        ['8 1 2 -8 seal 1']={-2,-3,{'  bbbb',' baaaabcd','baaaabbcdt','baabbbcdtttttttttttsstt','bbbbbbcduuuuuuuuutttttstt','bbbbbbcdvvvvvvvvvvuuvtt u','  bbcccd           v  u',}},
        ['8 2 4 -7 wall 1']={-2,-3,{'  bbbb',' baaaab','baaaabbcd','baabbbcddt','bbbbbbcduuttttt','bbbbbbcduuuuuuuttttsstt',' bbbcccdvvvvuuuuutttttstt','   ccc d    vvvvvvuuvtt u','                   v  u',}},
    }

    local function arm(dot,sx,sy,a,b,c,d,hand,far)
        local key=table.concat({a,b,c,d,hand,far and 1 or 0},' ')
        local brush=assert(cuffs[key],key)
        stamp(dot,brush[3],sx+brush[1],sy+brush[2])
    end
    -- Draw the near elbow back to the waist. The far hand inscribes the
    -- seal upright. On release the shoulders drop and the wrist snaps down.
    local gesture={
        [432]={-4,7,7,2,'fist',5,6,5,-5,'fist'},
        [433]={-5,6,7,3,'fist',4,7,6,-4,'fist'},
        [434]={-7,5,6,4,'hook',5,6,6,-5,'seal'},
        [435]={-7,4,4,7,'hook',6,5,4,-7,'seal'},
        [436]={-6,6,5,5,'fist',6,5,3,-8,'seal'},
        [437]={-6,5,5,6,'fist',7,4,2,-8,'seal'},
        [438]={-6,6,6,5,'fist',7,5,2,-8,'seal'},
        [439]={-7,4,5,6,'fist',7,4,3,-8,'seal'},
        [440]={-8,2,3,7,'fist',8,1,2,-8,'seal'},
        [441]={-8,1,2,7,'fist',8,-1,2,-8,'wall'},
        [442]={-7,4,4,6,'hook',8,2,4,-7,'wall'},
        [443]={-5,7,6,5,'loose',2,8,8,1,'down'},
        [444]={-4,7,6,5,'loose',1,8,7,3,'down'},
        [445]={-5,7,6,5,'fist',3,7,7,-1,'down'},
        [446]={-6,6,5,6,'fist',5,6,6,-5,'wall'},
        [447]={-6,7,5,5,'loose',6,6,3,-8,'seal'},
        -- Pump the arms on opposing beats; keep both elbows bent.
        [16]={-8,1,2,8,'hook',6,5,4,-7,'fist'},
        [17]={-7,4,4,7,'hook',6,6,6,-5,'fist'},
        [18]={-3,8,7,3,'fist',3,7,6,-3,'fist'},
        [19]={5,7,6,-6,'fist',-8,2,1,7,'hook'},
        [20]={3,8,7,-4,'fist',-7,4,3,7,'hook'},
        [21]={-4,7,6,5,'fist',4,7,6,-4,'fist'},
        -- A tucked launch and a hooked trailing hand at the apex.
        [24]={-6,6,5,6,'fist',6,6,5,-6,'fist'},
        [25]={-7,3,2,8,'hook',7,3,3,-8,'fist'},
        [26]={-8,2,1,8,'hook',7,2,3,-8,'fist'},
        [27]={-8,0,-2,7,'hook',7,3,4,-7,'seal'},
        [28]={-7,-3,-4,6,'hook',7,1,4,-7,'wall'},
        [29]={-7,-4,-5,6,'hook',7,1,5,-6,'wall'},
        [30]={-5,7,5,6,'loose',4,7,7,-3,'down'},
        [340]={-4,7,7,2,'fist',6,5,6,-6,'wall'},
        [341]={-5,6,7,3,'fist',7,4,4,-7,'wall'},
        [342]={-6,5,6,4,'fist',7,3,4,-7,'wall'},
        [343]={-6,6,5,6,'loose',5,6,4,-7,'seal'},
        [6]={-6,6,4,6,'loose',6,6,3,-6,'fist'},
        [7]={-6,6,5,6,'loose',6,6,3,-7,'seal'},
        -- One forearm folds against the chest; the forward palm braces.
        [34]={-3,8,7,1,'fist',6,6,4,-7,'wall'},
        [150]={0,8,7,-3,'fist',6,5,5,-7,'wall'},
        [151]={3,7,6,-5,'fist',7,5,5,-7,'wall'},
        [35]={4,7,5,-7,'fist',7,5,6,-6,'wall'},
        [36]={3,7,5,-7,'fist',6,6,6,-6,'wall'},
        [37]={4,7,5,-7,'fist',7,5,5,-7,'wall'},
    }
    local stride={
        {-7,4,2,7,'hook',6,6,4,-7,'seal'},
        {-6,6,3,7,'loose',6,6,4,-7,'seal'},
        {-4,7,5,5,'loose',6,6,3,-7,'seal'},
        {-2,8,6,4,'fist',5,6,3,-7,'seal'},
        {0,8,7,3,'fist',5,7,3,-7,'seal'},
    }
    local function restHand(dot,x,y)
        stamp(dot,{' uttu ',' tttuv',' tuuuv',' uuuuv','  vvv '},x+1,y+4)
        stamp(dot,{'uttu   ','ttttu  ','tttttu ',' tttttu','  utttu','   uutu','    vv '},x-2,y+2)
        stamp(dot,{' tt  u  ',' tstttu ',' ttststt','  utttst','   vuutt','      vu'},x-7,y+0)
    end
    local function guardHand(dot,x,y)
        stamp(dot,{' tu ',' tuv',' tuv',' tuv','  v '},x+2,y+3)
        stamp(dot,{' u      ','tst     ','uttt    ',' vuttu  ','   utttu','    vutv'},x-3,y+2)
    end
    -- Composite the supporting arm in two passes around the vest.
    -- The guards fold the wrist below the near arm. Do not add an
    -- extra shade pixel at the elbow tip (approved guard, revision 04).
    local function heartSleeve(dot,i,dx,dy,guard)
        local function cloth(x,y,k)
            if k>=60 or (guard and x<52+dx) then dot(x,y,k) end
        end
        local a,b,c,d,h=6,6,3,-8,'seal'
        if i>=8 and i<=15 then
            local sway=({-2,-1,0,1,2,1,0,-1})[i-7]
            local p=stride[sway+3]
            a,b,c,d,h=p[6],p[7],p[8],p[9],p[10]
        elseif guard or i==27 then
            local p=gesture[i]
            a,b,c,d,h=p[6],p[7],p[8],p[9],p[10]
        end
        arm(cloth,46+dx,43+dy,a,b,c,d,h,true)
    end
    local function heartFront(dot,i,dx,dy,guard)
        if guard then
            guardHand(dot,48+dx,43+dy)
        else
            local x,y=47+dx,43+dy
            if i==17 or i==20 or i==24 or i==30 then y=y+1 end
            if i>=443 and i<=445 then y=y+1 end
            restHand(dot,x,y)
        end
    end

    local wardCells,n={},0
    local function tile(i)
        local cell=496+32*floor(n/16)+n%16
        n=n+1
        wardCells[i]=cell
        local x0,y0=cell%8*80,floor(cell/8)*80
        local function dot(x,y,k)
            assert(x>=0 and x<80 and y>=0 and y<80 and k<120,'ward cell '..i)
            sheet:set(x0+x,y0+y,k)
            sheet:set(x0+79-x,y0+160+y,k)
        end
        if i==314 then
            heartSleeve(dot,i,0,1,false)
            pivot(dot,i,true)
            restHand(dot,46,44)
            arm(dot,34,44,-6,6,3,7,'loose')
            return
        end
        local p,dx,dy=gesture[i],0,0
        if i>=8 and i<=15 then
            local swing=({-2,-1,0,1,2,1,0,-1})[i-7]
            dy=2-abs(i%4-2)
            p=stride[swing+3]
        elseif i>=16 and i<=21 or jumpPose[i] then
            local q=jumpPose[i] or phases[i-15]
            dx,dy=round(q[1]*.7+q[3]*.3),q[2]
        elseif stops[i] then
            local q=stops[i]
            dx,dy=round(q[2]*.8),q[1]
            if q[3]<-2 then
                p={-7,3,1,7,'hook',6,6,5,-6,'wall'}
            elseif dy>10 then
                p={-6,5,6,4,'fist',5,6,4,-7,'seal'}
            else p=gesture[447] end
        elseif guards[i] then
            local q=guards[i]
            dx,dy=round(q[2]*.3+q[3]*.7),q[1]
        elseif hop[i] then dx,dy=round(hop[i][4]*.7),hop[i][3]
        elseif chantKeys[i] then dx,dy=round(chantKeys[i][2]*.7),chantKeys[i][1]
        else dy=1 end
        heartSleeve(dot,i,dx,dy,guards[i])
        if i>=8 and i<=15 then idle(dot,i,true,true)
        elseif i>=16 and i<=21 then run(i-16,dot,true)
        elseif jumpPose[i] then jump(i,dot,true)
        elseif guards[i] then guard(dot,guards[i],true)
        elseif stops[i] then stop(dot,stops[i],i,true)
        elseif hop[i] then evade(dot,hop[i],i,true)
        elseif chantKeys[i] then chant(dot,chantKeys[i],true)
        else pivot(dot,i,true) end
        heartFront(dot,i,dx,dy,guards[i])
        arm(dot,36+dx,43+dy,p[1],p[2],p[3],p[4],p[5])
    end
    for i=6,21 do tile(i) end
    for i=24,37 do tile(i) end
    for _,i in ipairs({46,47,56,150,151,314,316,317,318,319,336,337,338,339,340,341,342,343}) do tile(i) end
    for i=432,447 do tile(i) end
    assert(n==64)
    wardCells[465],wardCells[466],wardCells[464]=wardCells[447],wardCells[432],wardCells[435]
    wardCells[467],wardCells[468]=wardCells[447],wardCells[447]
    -- Breathing while a long spell charges: everything above the skirt one pixel
    -- lower, the feet where they were. Cells 469..478 and their mirrors were empty.
    local breath,free={},469
    for bare=0,1 do for i=434,438 do
        local from=bare==1 and wardCells[i] or i
        for side=0,16,16 do
            local x0,y0=(from+side)%8*80,floor((from+side)/8)*80
            local x1,y1=(free+side)%8*80,floor((free+side)/8)*80
            for y=0,79 do for x=0,79 do
                local v=y>58 and y or y-1
                sheet:set(x1+x,y1+y,v>=0 and sheet:get(x0+x,y0+v) or 0)
            end end
        end
        breath[from]=free
        free=free+1
    end end
    -- Exhaustion is a separate track. The shared clip uses 36/37 for both
    -- guard and knockback, and 31..33 for both crouching and getting up.
    -- Keep the original cells (and the no-book Ward cells) unchanged.
    local koCells,moves={},{}
    do
        local function face(dot,x,y,tilt,back)
            -- Inverse sample the short bob around its centre, including the
            -- two pins. Closed eyelids, pink cheeks and a little open mouth.
            local c,sn=math.cos(tilt),math.sin(tilt)
            for dy=-17,17 do for dx=-17,17 do
                local u=41+round(dx*c+dy*sn)
                local v=29+round(dy*c-dx*sn)
                if u>=29 and u<=53 and v>=18 and v<=39 then
                    local k=base:get(240+u,v)
                    if back and k~=0 and (k<44 or k>47 and k<64) then
                        local fringe=v-abs(u-40)*.32
                        k=fringe>35 and 47 or fringe>32 and 46 or 45
                        if (u+v)%5==2 and v>=31 then k=46 end
                    elseif not back and (v==36 or v==37) and u>=42 and u<=44 then
                        k=v==36 and 36 or 39
                    end
                    if k~=0 and (not back or dy<11) then dot(x+dx,y+dy,k) end
                end
            end end
        end
        local function arm(dot,x,y,ex,ey,hx,hy,far)
            local sh=far and 1 or 0
            taperedLimb(dot,ex,ey,hx,hy,1.9,1.35,32+sh,33+sh,35)
            taperedLimb(dot,x,y,ex,ey,3.2,2.2,60+sh,61+sh,63)
            stamp(dot,far and farGripBook or gripBook,hx-2,hy-1)
        end
        local function tired(dot,f,bare)
            -- Bend at the waist over two planted shoes. The fingers brace
            -- the near knee, the other arm lets the closed book hang.
            local beat=f-60
            local lean=({8,12,14,15})[beat+1]
            local sink=({4,8,10,12})[beat+1]
            local angle=({.19,.35,.45,.52})[beat+1]
            local shoulder=round(lean*.72)
            local bx,by=51+shoulder,58+round(sink*.47)
            local pitch=.09+beat*.045
            arm(dot,43+shoulder,43+sink,48+shoulder,49+sink,bx,by,true)
            if not bare then swingBook(dot,bx,by+10,pitch) end
            stamp(dot,farGripBook,bx+1,by)
            for y=64,79 do for x=33,50 do
                local k=base:get(x,y)
                if k~=0 then
                    local j=x<=40 and -3 or 2
                    local bend=round(math.max(0,1-abs(66-y)/7)*3)
                    dot(x+j+bend,y,k)
                end
            end end
            tunic(function(x,y,k)
                local h=y-39
                local fold=round(sink*math.max(0,1-h/27))
                local shift=round(lean*math.max(0,1-h/14))-2
                local slant=round((x-41)*math.max(0,1-h/19)*lean/36)
                if h<17 then
                    dot(x+shift-1,y+fold+slant,k)
                    dot(x+shift,y+fold+slant+1,k)
                end
                dot(x+shift,y+fold+slant,k)
            end,0,0,2,64)
            arm(dot,34+shoulder,43+sink,34+round(shoulder*.55),53+round(sink*.44),39,64,false)
            stamp(dot,{'  bbbb',' baaaaab','baaaaabb','baaabbbc','baabbbcc',' bbbbcc','  bccc'},30+shoulder,40+sink)
            stamp(dot,{'utt','tsst','tsttu',' uttv'},37,63)
            face(dot,40+lean,29+sink,angle)
        end
        local function rise(dot,f,bare)
            if f==31 then
                stop(dot,{11,6,-3,2,46,59,3,2},f,true)
                if not bare then swingBook(dot,51,69,.28) end
                arm(dot,50,55,53,60,54,61,true)
                arm(dot,39,54,39,61,41,68,false)
            else
                local low=f==33
                stop(dot,{16,low and 8 or 6,-4,2,46,61,3,low and 3 or 2},f,true)
                if not bare then swingBook(dot,53,low and 72 or 73,low and .53 or .27) end
                arm(dot,50,59,54,64,low and 59 or 56,67,true)
                arm(dot,40,59,37,68,low and 32 or 39,low and 77 or 71,false)
            end
        end
        -- Use the caster's knees, cuffs and shoe contacts from the very same
        -- fall clip. Skip her cap, hair, face and staff. Repaint each section
        -- under Louise's green vest, pleats and white trim.
        local lining={[48]=69,[49]=70,[50]=71,[51]=50,[52]=50,[53]=50,
                      [21]=50,[22]=50,[23]=50,[20]=49,[29]=34,[30]=35}
        local function fall(dot,f,bare)
            local source=(f==38 or f==39) and f-2 or f
            local sx,sy=source%8*80,floor(source/8)*80
            local function body(front)
                for y=40,79 do for x=4,75 do
                    local k=sana:get(sx+x,sy+y)
                    local col=dye[k] or lining[k]
                    if col and not (k>=64 and k<=71) then
                        local skin=k>=32 and k<=35
                        local vest,arm
                        if f<=39 then
                            if y<42 or skin and y<48 and x<46 then col=nil end
                            vest=y<54 and x<43
                            arm=y<51 and (x<35 or x>=43)
                        elseif f<=41 then
                            if y<62 and x<34 then col=nil end
                            vest=x<32 and y<75
                            arm=x<26 and y>=64
                        elseif f==42 then
                            if y<69 and x<31 then col=nil end
                            vest=x<32
                            arm=x<29 and y>=73
                        elseif f==43 then
                            if x<30 and y<65 then col=nil end
                            vest=x<41
                            arm=(x<31 and y>=65) or (x>=32 and x<38 and y>=67)
                        elseif f==44 then
                            if x<28 and y<73 or x<21 and y<74 then col=nil end
                            vest=x<38
                            arm=x<36 and y>=65
                        end
                        if col and arm and k>=80 and k<=83 then col=60+k-80
                        elseif col and vest and k>=84 and k<=91 then col=52+math.min(2,k%4)
                        elseif col and vest and k>=80 and k<=83 then col=52+math.min(2,k-80) end
                        if col and (not front or arm) then dot(x,y,col) end
                    end
                end end
            end
            body(false)
            if f<=39 then
                local t=f==36 and 0 or f==37 and 1 or 2
                local shift=({-1,-4,-7})[t+1]
                local rise=({0,2,0})[t+1]
                tunic(function(x,y,k)
                    if y<54 then dot(x+shift-2+round((y-50)*.25),y+rise+2,k) end
                end,0,0,0,53)
                local gx,gy=44+shift,51+rise
                if not bare then swingBook(dot,gx,gy,-.53+t*.19) end
                arm(dot,32+shift,44+rise,32+shift,51+rise,gx,gy,false)
                face(dot,39+shift*2,32+rise,-.23-.14*t)
            elseif f<=41 then
                local q=f-40
                if not bare then swingBook(dot,44+q,54-q,.28+q*.36) end
                arm(dot,32,65,39,61,44+q,54-q,true)
                face(dot,23-q,53-q,-.36-q*.18)
                body(true)
            elseif f==42 then
                if not bare then swingBook(dot,13,74,-.75) end
                face(dot,25,67,-1.8,true)
                body(true)
            elseif f==43 then
                if not bare then swingBook(dot,13,76,-1.50) end
                face(dot,21,61,-2.28,true)
                body(true)
            else
                -- The cheek and arm rest at the bottom edge of the tile.
                if not bare then stamp(dot,{' eeeeeeeeeeeeeeeee','erhhhhghhhhhhhhhhe','egppppppppppppppge',
                    'ehwwwwwwwwwwwwwwhe','errrrrrrrrrrrrrrre'},5,75) end
                face(dot,22,67,-1.31)
                arm(dot,34,68,30,76,18,77,false)
            end
        end
        -- Panting, getting up and lying down are set pixel by pixel in
        -- dance_art.lua. The other falls keep the caster's leg contacts.
        local function handset(name,dot)
            local c=dance.cells[name]
            if not c then return false end
            for j,row in ipairs(c[3]) do for i=1,#row do
                local k=dance.key[row:sub(i,i)]
                if k then dot(c[1]+i-1,c[2]+j-1,k) end
            end end
            return true
        end
        local function knockdown(f)
            local j=f-36
            if f>=60 then j=9+f-60
            elseif f<36 then j=13+f-31 end
            local cell=624+j
            koCells[f]=cell
            local x0,y0=cell%8*80,floor(cell/8)*80
            local function dot(x,y,k)
                assert(x>=0 and x<80 and y>=0 and y<80,'exhaustion frame '..f)
                sheet:set(x0+x,y0+y,k)
                sheet:set(x0+79-x,y0+160+y,k)
            end
            if handset('ko'..f..'0',dot) then return end
            if f>=60 then tired(dot,f)
            elseif f<36 then rise(dot,f)
            else fall(dot,f) end
        end
        for f=36,44 do knockdown(f) end
        for f=60,63 do knockdown(f) end
        for f=31,33 do knockdown(f) end
        -- The same native numbers are used by unrelated tracks (guard,
        -- knockback, interrupted spells, crate push). Never overwrite them.
        -- Each new pose has a matching left-facing tile on the next two rows.
        local nextTile=0
        local function paint(draw,f,bare)
            local id=656+32*floor(nextTile/16)+nextTile%16
            nextTile=nextTile+1
            local x0,y0=id%8*80,floor(id/8)*80
            assert(y0+240<=sheet.h,'pose sheet full')
            draw(function(x,y,k)
                assert(x>=0 and x<80 and y>=0 and y<80,'outside pose '..f..' '..x..','..y)
                sheet:set(x0+x,y0+y,k)
                sheet:set(x0+79-x,y0+160+y,k)
            end,f,bare)
            return id
        end
        local function pair(f,draw)
            local id=paint(draw,f,false)
            moves[f],wardCells[id]=id,paint(draw,f,true)
        end
        for _,f in ipairs({36,37,38,39,40,41,42,43,44,60,61,62,63,31,32,33}) do
            wardCells[koCells[f]]=paint(function(dot,f,bare)
                if handset('ko'..f..'1',dot) then return end
                local draw=f>=60 and tired or f<36 and rise or fall
                draw(dot,f,bare)
            end,f,true)
        end

        -- Preserve the original flying leg contacts. The upper body folds
        -- over the book on one hit and is thrown backwards on the other.
        local function hit(dot,f,bare)
            local forward=f==36 or f==37
            local late=f==37 or f==39
            local held=f==23
            local x0,y0=f%8*80,floor(f/8)*80
            for y=53,79 do for x=18,63 do
                local k=sana:get(x0+x,y0+y)
                local color=dye[k]
                if color and (k>=80 or y>=55) then dot(x,y,color) end
            end end
            local tilt=forward and (late and 5 or 2) or (f==38 and -7 or -14)
            local drop=forward and (late and 6 or 3) or (held and -2 or 1)
            local dx=forward and -3 or -1
            local sx=dx+round(tilt*.78)
            local bx,by=42+sx,50+drop
            if forward then
                arm(dot,45+sx,43+drop,51+sx,51+drop,50+sx,47+drop,true)
            else
                arm(dot,44+sx,43+drop,50+sx,46+drop,held and 54 or 57+sx,held and 43 or 42+drop,true)
            end
            tunic(function(x,y,k)
                if y<=55 then dot(x+dx,y+drop-round(drop*math.max(0,y-49)/6),k) end
            end,0,tilt,2,55)
            if forward then
                if not bare then swingBook(dot,bx,by,-.4) end
                arm(dot,35+sx,43+drop,33+sx,50+drop,bare and 43+sx or bx,by,false)
                face(dot,41+dx+tilt,31+drop,late and .39 or .16)
            else
                if not bare then swingBook(dot,bx,by,held and .57 or .34) end
                arm(dot,35+sx,43+drop,36+sx,50+drop,bare and 46+sx or bx,by,false)
                face(dot,40+dx+tilt,29+drop,held and -.85 or late and -.67 or -.31)
            end
        end
        for _,f in ipairs({23,36,37,38,39}) do pair(f,hit) end

        -- Sleep sits all the way down. The soles, knees and pleats stay
        -- on the floor while the chin nods towards the closed book.
        local function sleep(dot,f,bare)
            if f==56 then
                stop(dot,{8,4,-3,2,44,56,3,1},f,true)
                if not bare then swingBook(dot,46,57,.18) end
                arm(dot,48,52,53,58,51,61,true)
                arm(dot,38,51,37,59,46,59,false)
                return
            end
            local nod=f-57
            for y=65,79 do for x=18,53 do
                local k=sana:get((f%8)*80+x,560+y)
                local col=dye[k] or lining[k]
                if col and (y>=69 or k>=80) then dot(x,y,col) end
            end end
            local dx=2+nod
            tunic(function(x,y,k)
                if y<=53 then dot(x,y+16+round((54-y)*nod/12),k) end
            end,0,dx,0,53)
            arm(dot,48,60+nod,51,67,47,70,true)
            if not bare then swingBook(dot,43,68,.76) end
            arm(dot,36+nod,60+nod,34,67,44,68,false)
            face(dot,41+dx,46+nod*2,.08+.17*nod)
        end
        for f=56,59 do pair(f,sleep) end

        -- Paralysis draws in the elbows. The ice effect and its tint are
        -- still supplied by the engine. The two stagger clips rock off axis.
        local function stiff(dot,f,bare)
            local j=f-50
            local ice=f==54
            local lean=({-6,-2,5,0,-3})[j+1]
            local drop=({3,1,4,0,2})[j+1]
            local s=round(lean*.7)
            uniform(dot,drop,lean,2)
            local x,y=43+s,49+drop
            arm(dot,46+s,43+drop,52+s,51+drop,ice and 55 or 51+s,ice and 39 or 43+drop,true)
            if not bare then swingBook(dot,x,y,ice and -.32 or .1) end
            arm(dot,35+s,43+drop,30+s,49+drop,bare and 39+s or x,bare and 42+drop or y,false)
            if ice then head(dot,lean,drop,1,0)
            else face(dot,41+lean,29+drop,lean*.07-.09) end
        end
        for f=50,54 do pair(f,stiff) end

        -- First long idle. Open the book, follow a line with a finger,
        -- turn a leaf, glance up, close. Ward rolls the two wrists instead.
        local function read(dot,f,bare)
            local j=f-119
            local dy=({0,1,1,2,2,1,0,0})[j]
            local lean=({0,1,2,3,3,2,1,0})[j]
            local eye=({0,1,2,2,3,2,1,0})[j]
            uniform(dot,dy,lean,0)
            if not bare and j==1 then
                hold(dot,44,49,false,38)
            elseif bare then
                local q=({0,2,4,6,8,6,3,1})[j]
                arm(dot,46,43+dy,49+q,50+dy,51+q,43-q,true)
                arm(dot,35,43+dy,35+q,52+dy,45+q,49-q,false)
            else
                local span=({4,6,8,10,10,9,7,5})[j]
                local bx,by=47+round(span*.46),54+dy
                arm(dot,46,44+dy,49,51+dy,bx+2,by,true)
                pages(dot,bx,by,span,0,({nil,nil,.32,1.19,2.13,2.91})[j])
                arm(dot,35,44+dy,36+lean,52+dy,bx-4+round(lean*1.4),by-3,false)
            end
            head(dot,lean,dy,eye,lean*.4)
        end
        for f=120,127 do pair(f,read) end
        -- Move the knee, ankle and boot separately. Never stretch the toe
        -- or the sole to make the airborne leg longer.
        local function stepLeg(dot,x,dx,dy,bend,far)
            local sh=far and 1 or 0
            local knee=x+round(dx*.56)+bend
            local level=67+round(dy*.45)
            taperedLimb(dot,x,61,knee,level,2.6,2.25,32+sh,33+sh,35)
            taperedLimb(dot,knee,level,x+dx,74+dy,2.25,1.9,72+sh,73+sh,75)
            for v=73,79 do for u=far and 42 or 33,far and 50 or 41 do
                local col=base:get(u,v)
                if col~=0 then dot(u+dx,v+dy,col) end
            end end
        end
        -- Second idle. Shift weight to one shoe, extend the other foot,
        -- stretch one arm above the head and keep the book tucked in.
        local function stretch(dot,f,bare)
            local j=f-128
            local drop=round(j*.48)
            stepLeg(dot,44,j*3,-round(j*1.35),1,true)
            stepLeg(dot,38,-1,0,0,false)
            tunic(dot,drop,-j,1,64)
            local q=({{50,51,51,48},{53,47,58,41},{52,39,59,31},{52,35,56,24},{51,34,53,19}})[j+1]
            arm(dot,46-j,43+drop,q[1],q[2],q[3],q[4],true)
            head(dot,-j,drop,j>=3 and 3 or 0,-j*.37)
            if not bare then swingBook(dot,42-j,51+drop,.14) end
            arm(dot,35-j,43+drop,34-j,51+drop,bare and 43-j or 42-j,51+drop,false)
        end
        for f=128,132 do pair(f,stretch) end
        -- Event clips 136..142 spring up and land, 144..149 wave.
        local function cheer(dot,f,bare)
            local jump=f<=142
            local j=f-(jump and 135 or 143)
            local y=jump and ({0,2,5,-3,-9,-6,2})[j] or ({1,3,1,0,0,1})[j]
            local lean=jump and ({0,2,4,0,-2,-3,3})[j] or ({0,3,1,-1,-2,-1})[j]
            local lift=jump and ({0,2,1,6,10,9,4})[j] or ({1,2,5,7,10,8})[j]
            local hx=jump and 52+round(lift*.68) or ({48,50,54,60,54,62})[j]
            local hy=51-3*lift+y
            local s=round(lean*.7)
            local airborne=y<0
            if airborne then
                local function air(x,v,k) dot(x,v+y,k) end
                stepLeg(air,44,round(-y*.45),0,1,true)
                stepLeg(air,38,round(y*.78),-4,1,false)
                tunic(dot,y,lean,3,64)
            else uniform(dot,y,lean,round(y*.65)) end
            arm(dot,46+s,43+y,52+s+round(lift*.37),49+y-2*lift,hx,hy,true)
            head(dot,lean,y,(j==2 or j==5) and 3 or 0,lean*.28)
            if lift>=6 then stamp(dot,castingHand[0],hx-2,hy-3) end
            if not bare then
                swingBook(dot,42+s,52+y,.16-lean*.045)
                arm(dot,35+s,43+y,32+s,51+y,42+s,52+y,false)
            else
                arm(dot,35+s,43+y,29+s-round(lift*.4),51+y-lift,36+s-lift,47+y-2*lift,false)
            end
        end
        for f=136,149 do if f~=143 then pair(f,cheer) end end

        -- The crate clip shares numbers with the book strike. Keep palm
        -- contact at a fixed x during the alternating steps, then let go.
        local function push(dot,f,bare)
            local j=f-103
            local lean=({3,6,7,6,7,6,2})[j]
            local sink=({3,5,6,4,5,6,2})[j]
            local stretch=({3,5,7,2,4,6,1})[j]
            local x=f==110 and 57 or 63
            stop(dot,{sink,lean,-stretch,3,46,55,f==110 and 0 or 1,0},f,true)
            local sx=round(lean*.75)
            if not bare then swingBook(dot,41+sx,52+sink,.05) end
            arm(dot,36+sx,43+sink,38+sx,52+sink,bare and x-1 or 41+sx,bare and 52 or 52+sink,false)
            arm(dot,46+sx,43+sink,54+sx,46+sink,x,46,true)
            stamp(dot,{' tu',' ts',' ts','uts',' vu'},x-1,42)
        end
        for f=104,110 do pair(f,push) end
        -- Celebration tiles, held like the native clips instead of tweened.
        -- hug and nod are her own standing cells. All drawing happens at
        -- sheet construction, never in the frame loop.
        nextTile=112
        local dances,poses={},{}
        local function dancer(name)
            if poses[name] then return poses[name] end
            local flip=name:sub(1,1)=='~'
            local n=flip and name:sub(2) or name
            local function draw(out,_,bare)
                local function dot(x,y,k) out(flip and 79-x or x,y,k) end
                local idle=n=='hug' and 0 or n=='nod' and 3
                if not idle then
                    assert(handset(n..(bare and 1 or 0),dot),n)
                    return
                end
                local from=bare and base or sheet
                for y=0,79 do for x=0,79 do
                    local k=from:get(idle*80+x,y)
                    if k~=0 then dot(x,y,k) end
                end end
            end
            local id=paint(draw,0,false)
            wardCells[id]=paint(draw,0,true)
            poses[name]=id
            return id
        end
        for _,event in ipairs({101,102,100}) do
            local track={}
            for name,count in dance.tracks[event]:gmatch('(%S+)%*(%d+)') do
                local id=dancer(name)
                for _=1,tonumber(count) do track[#track+1]=id end
            end
            assert(#track==(event==100 and 184 or 88),'dance length')
            dances[event]=track
        end
        function moves.dance(action,phase,age,active)
            local track=dances[action]
            if not track or (phase~=1 and phase~=2) or age<1 then return end
            local pivot=#track-40
            local index=1+floor((age-1)/4)
            local frame=track[phase==1 and math.min(pivot,index) or math.min(#track,math.max(pivot+1,index))]
            return active and wardCells[frame] or frame
        end

        -- Native confusion draws the weapon with a hit on beats 4 and 5.
        -- Keep its hit timing but use the existing book and hand gestures.
        local drawBook={104,105,106,310,107,311,108,109}
        local drawWard={432,433,435,438,440,441,443,445}
        local function resolve(action,k)
            if action==98 then return moves[k==39 and 39 or 38] end
            if action==99 then return moves[k==37 and 37 or 36] end
            if action==11 then return moves[k>=120 and k<=127 and k or 120] end
            if action==12 then return moves[k>=128 and k<=132 and k or 128] end
            if action==100 or action==101 or action==102 then
                return moves[k>=136 and k<=149 and k or 136] or moves[142]
            end
            if action==103 or action==104 then
                return moves[50+math.max(0,math.min(2,k-(action==103 and 4 or 12)))]
            end
            if action==118 then return moves[k>=56 and k<=59 and k or 56] end
            if action==119 then return moves[53] end
            if action==120 then return moves[54] end
            if action==115 and k>=104 and k<=110 then return moves[k] end
            if action==114 and k==56 then return moves[56] end
            if k==23 and action>=98 and action<=129 then return moves[23] end
            if action>=108 and action<=116 and action~=115 then
                if koCells[k] then return koCells[k] end
                if action~=114 then return koCells[36] end
            end
            if (action==117 or action==127) and k>=60 and k<=63 then return koCells[k] end
            if (action==121 or action==122 or action==123) and k==39 then return moves[39] end
        end
        function moves.select(action,k,active)
            if action==3 and k>=96 and k<=103 then
                if active then return wardCells[drawWard[k-95]] end
                return drawBook[k-95]
            elseif action==4 and k>=96 and k<=103 then
                return active and wardCells[moves[k+24]] or moves[k+24]
            end
            local id=resolve(action,k)
            if not id then return end
            if active then return wardCells[id] end
            return id
        end

    end
    return sheet,sliding,wardCells,breath,koCells,moves
end
