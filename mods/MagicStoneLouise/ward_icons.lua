-- Painted at 1:1. Each character is a palette entry from JP's skill sheet.
local ink={
    k=0xcf,d=0xce,c=0xcd,b=0xcc,a=0xcb,s=0xca,t=0xc9,u=0xc8,v=0xc7,
    L=0x7a,H=0x79,W=0x10,p=0x5b,q=0x5a,r=0x59,m=0x58,
    o=0xc1,O=0xc2,x=0xc3,y=0xc4,Y=0x6c,F=0x4c,
    i=0x63,g=0x62,G=0x61,h=0x60,z=0x7c,S=0x7d,T=0x7e,I=0x7f,
    j=0x73,e=0x72,f=0x71,l=0x70,n=0x3c
}
local function paint(img,x0,y0,buff)
    local function stamp(x,y,rows,flip)
        for row in rows:gmatch('[^%s]+') do
            for i=1,#row do
                local ch=row:sub(i,i)
                if ch~='.' then
                    local xx=x+(flip and #row-i or i-1)
                    assert(xx>=0 and xx<32 and y>=0 and y<32,ch)
                    img:set(x0+xx,y0+y,assert(ink[ch],ch))
                end
            end
            y=y+1
        end
    end
    local function glint(x,y)
        stamp(x-1,y-2,[[.h. .F. YWY .F. .G.]])
    end
    if not buff then
        -- Back of the tilted orbit, seen between the floating crags.
        stamp(1,6,[[
..................iGGhGGi
...............iGhhgi...ihg
.............gGGi.........ih
...........gGi.............Gg
.........iGi................G
.......iGg..................h
......ig...................gG
.....g.....................G
....g.....................Ig
...g......................g
..G......................g
.g......................g
i......................i
g
        ]])
        -- Hewn slab with a glowing amber seam and a pale upper lip.
        stamp(5,3,[[
.........gGGi
.......ghzFFyg
.....gGYYhGgGOyi
..igGYhgggiiiiGyyGi
.gYzhgiiiigggiiigGyhgi
.hYgiiGGhzzYyGggiiiGhg
.GihhzYLLHLLvuSYhGiigi
.iGFLHvuuLLuussauzYGgi
.iYLvtastasvurrbcbtYgi
.iGtssbuucsyGmrrqqqiGi
.igtrucqaayFYirqqbpiGi
..gtvrqppyFWFYirccpgi
..gStapoyFWYYFyipdpgi
..iGaraOYFYxxYFOcdki
..iGapqbyYxppxYipdgi
...Gtrpobxpxxipcdpg
...iGuqpcbyYipccpgi
....hGscdcxYopdpGi
....iYhabcOyoppiG
.....iYgtcxOdpig
......ihGsbOpgG
.......igGugGg
.........gYGi
..........gi
        ]])
        -- Five dark stones, as in the ward around Louise.
        stamp(1,3,[[
..iGgp
.hYLtrp
.Gvraxp
.iapypk
..ppok
...pk
        ]])
        stamp(11,0,[[
..ghgp
.hYvrqp
.grobpk
..dkk
        ]])
        stamp(25,9,[[
..iGgp
.hYvrrp
.gsxqpk
.ipopk
..dkk
        ]])
        stamp(21,21,[[
...iGgi
..hYLLtrp
.gLvumrqp
.hrqxyqpdk
.gqxppqpk
..pokpkk
...kkk
        ]])
        stamp(1,13,[[
..ghgip
.hFLurqp
.Grxaqpk
.ipopdk
..dkk
        ]])
        -- Sunlit front edge of the orbit.
        stamp(0,15,[[
...........................ih
..........................gYG
........................ihYg
......................igYFg
....................ighFYg
..g..............igGYFYgi
..G............gGYFFYgi
..hi........ighYFFhgi
..Ghi....ighYFFhgi
...hYhhhYFFFYhgi
....iGYYYhGgi
.......ii
        ]])
        glint(7,24)
        glint(22,5)
        stamp(4,10,[[Y]])
        stamp(18,28,[[gYg]])
        stamp(10,28,[[h]])
        stamp(26,18,[[F]])
    else
        -- Status crest. The native timer occupies rows 27 to 30.
        stamp(4,1,[[
..........iggi
........igYFFYgi
.....iggYzGggGzYggi
.igghzYYggiiiiGGYYzhggi
.gYFFhGGiiGGGGiiGGhYYhg
.hYhgiighzFFFFzhgiiGyyi
.GgigGzFSuuLLvvSFzGigiI
.GiGzSLvuutuvvutmGSgigI
.GiYHvuuttbutrrqqaSgiGI
.hiSutsaaapGGmrrqpTgiGi
.hilnsrtssGYYGqqrnlgiGi
.GielrsaaGFFFFGqclfigGi
.GgjaqbaGFFWWYYGpcjigGi
.iGTbbcGhYFWFYYhGdIigi
..hSccpdGhFYyyGdpdIig
..gGbcpdpGhyxGddpiIGi
...hGdpddpGGGddpdiGi
...iYSpcdpfnfpdpiGGi
....iYubcdpepddiGGi
.....iYSbcdpddiGGi
......ihScdddiGGi
.......igGbdigGi
........ihGgGGi
.........ihYGi
..........iGi
        ]])
        glint(5,6)
        glint(25,17)
        stamp(1,11,[[.g .Y iFg .h .i]])
        stamp(28,7,[[G YF h i]])
    end
end
return paint
