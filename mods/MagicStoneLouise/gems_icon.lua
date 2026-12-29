-- 五光十色, 32x32: six stones around a diamond. One character is one pixel, "." is
-- transparent. Every colour is an entry of JP's skill sheet.
local ink={['0']=0x10,['1']=0x11,['2']=0x3d,['3']=0x44,['4']=0x46,['5']=0x49,['6']=0x4a,['7']=0x4b,['8']=0x4c,['9']=0x4f,['a']=0x63,['b']=0x64,['c']=0x65,['d']=0x66,['e']=0x67,['f']=0x6f,['g']=0x70,['h']=0x71,['i']=0x73,['j']=0x74,['k']=0x76,['l']=0x77,['m']=0x7f,['n']=0x90,['o']=0x91,['p']=0x93,['q']=0x95,['r']=0xab,['s']=0xac,['t']=0xc0,['u']=0xc2,['v']=0xc3,['w']=0xc4,['x']=0xc5}
local rows={
    '...............333..............',
    '.0............302p3...........0.',
    '000..........3002pq3.........000',
    '.0...........302ppq3..........0.',
    '....f.....99932ppqe3xxx.........',
    '...f8f..xx9...3qee3...99944444..',
    '..f8x9fxx......333......411ggh4.',
    '.f88x9af................41ghhi4.',
    '.f8xx9af................41ghhi4.',
    '.fx99aaf................4ghhii4.',
    '..f99af...000000000111d.4hiiii4.',
    '...faf...n010n00000b0boe.44444..',
    '....f...n0001n00010oncoce...x...',
    '...99..n00011n00110oonodde..xx..',
    '...9..dbb0000n00000nnnbnnnb..x..',
    '...9...dbc0110booonbbccnnb...x..',
    '...9....dbc11o0oondobcnnb....9..',
    '...x.....bc11o0bondoocnb.....9..',
    '...xx....bc01n00ncdbob1e....99..',
    '....xs....bc00n0ndooc1e.....x...',
    '....s0s....bdcdnn1ddee...sssx...',
    '...s0jls....bcdnn1dee...s176s...',
    '..s00jkrs....ed1n1de...s11765s..',
    '..s0jjlrs.....cd1de....s17665s..',
    '..sjklrrs.....bd1ee....s7665ts..',
    '...sklrs9......mmm......s5tts...',
    '....srs.999...m8wvm...9xxsss....',
    '.....s....xxxm88wvum999.........',
    '.............m8wvvum............',
    '.0...........mwvvutm..........0.',
    '000...........muttm..........000',
    '.0.............mmm............0.',
}
assert(#rows==32)
return function(img,x0,y0)
    for y,row in ipairs(rows) do for x=1,32 do
        local ch=row:sub(x,x)
        if ch~='.' then img:set(x0+x-1,y0+y-1,assert(ink[ch],ch)) end
    end end
end
