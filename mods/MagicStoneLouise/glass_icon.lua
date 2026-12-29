-- 琉璃桥 skill icon, 32x32: a clear pane laid between two rock ledges.
-- One character is one pixel, "." is transparent, two columns stay free at
-- each side for the gold frame. Every colour is an entry of JP's skill sheet.
local ink={
    W=0xff,q=0x64,K=0x46,
    a=0x90,b=0x91,c=0x92,d=0x93,e=0x94,f=0x95,
    ['1']=0x2a,['2']=0x2b,['3']=0x2c,['4']=0x2d,['5']=0x2e,['6']=0xe1
}
local rows={
    '................................',
    '................................',
    '................................',
    '................................',
    '................................',
    '................................',
    '.......................q........',
    '.......................W..ccb...',
    '...................ccqWWWqbba...',
    '............ccbcccceddeWebbae...',
    '.......bcccceceeeeeddeeqbbbae...',
    '..1111eebbbaceeeeeeddeeebbaec1..',
    '..1111ebbbaeceeeeeedffebbbaec1..',
    '..1111ebbbaeffffffddffebbbece1..',
    '..1111bbbafcffffffdfffbbbadcd2..',
    '..111ebbbafcfcfffddfffbbbacd22..',
    '..111ebbaecfffcffffffbbbadcd22..',
    '..111bbbadcfffcffffffbbbadaaa2..',
    '..21dbbaqcfffffcfffaWWaaaaccc2..',
    '..11bbbaWcffaaaaaaaccccccceee2..',
    '..12bbqWWWqWccccccceeeeedeKKK2..',
    '..22aaccWcccdeeeeedKKKKKKK3223..',
    '..22ccdeqeeeKKKKKKK..453333223..',
    '..22eeKKKKKK....e....443334233..',
    '..22KK233.........f...63333333..',
    '..2233333..............4343333..',
    '..322333.......e.......6343333..',
    '..223343........f.......444333..',
    '..2333333...............444334..',
    '..3333345.....f...e....4444544..',
    '..333334................444544..',
    '..333344................445554..',
}
assert(#rows==32)
return function(img,x0,y0)
    for y,row in ipairs(rows) do
        assert(#row==32,y)
        for x=1,32 do
            local ch=row:sub(x,x)
            if ch~='.' then img:set(x0+x-1,y0+y-1,assert(ink[ch],ch)) end
        end
    end
end
