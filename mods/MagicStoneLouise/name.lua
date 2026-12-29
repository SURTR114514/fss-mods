-- 13px hand-lettered field name. Append a fourth 48x16 cell to the bottom-up sheet.
return function(original,va)
    local rows={
        '...#......... ...#......... .#..########.',
        '..#######.... ...#.#######. ..#..#....#..',
        '.#.....#..... ..#.....#..#. ...#..#..#...',
        '.###########. ..#.....#..#. ......###....',
        '.#....#....#. .#..######### ....##...####',
        '.###########. .##.....#..#. .#.....#.....',
        '.#....#....#. #.#.....#..#. ..#....#.....',
        '.###########. ..#..#######. ..#.########.',
        '............. ..#.....#.... ..#....#.....',
        '############# ..#....#..... ..#....#.....',
        '.#.........#. ..#....#..... ..###########',
        '.###########. ..#...#...... ..#....#.....',
        '.#.........#. ..#..#....... .#.....#.....',
        '.###########. ..#.#........ #......#.....',
    }
    local head=va.en and 1150 or 1122
    assert(#original==head+48*48*3,'unexpected field name sheet')
    if not va.zh then
        -- Hand-lettered native labels. The centre and 48 by 16 cell match the original.
        -- Six small title-case letters with a two-pixel stem, matching the height of the party labels.
        local glyphs={
            L={48,48,48,48,48,48,48,48,48,48,63,63},
            o={0,0,0,30,51,51,51,51,51,51,51,30},
            u={0,0,0,51,51,51,51,51,51,51,51,31},
            i={3,3,0,3,3,3,3,3,3,3,3,3},
            s={0,0,0,30,51,48,56,30,7,3,51,30},
            e={0,0,0,30,51,51,63,48,48,48,51,30},
        }
        rows={}
        if va.en then
            for j=1,12 do
                local row='..'
                for key in ('Louise'):gmatch('.') do
                    for bit=key=='i' and 1 or 5,0,-1 do row=row..(math.floor(glyphs[key][j]/2^bit)%2==1 and '#' or '.') end
                    row=row..'.'
                end
                rows[j+1]=row
            end
        else
            rows={
                '........... ........#.. .......... .......#.#',
                '.....#..... .......#... .......... ...#....#.',
                '..#..#..... ......#.... .......... ...#......',
                '..#..#..... .....#..... .......... ...#....##',
                '..#..#..... ...###..... .......... ########.#',
                '..#..#..... .##..#..... ########## ...#...#..',
                '..#..#...#. #....#..... .......... ...#..#...',
                '..#..#..#.. .....#..... .......... ...#......',
                '.#...#.#... .....#..... .......... ...#......',
                '.#...##.... .....#..... .......... ...#......',
                '#....#..... .....#..... .......... ....######',
            }
            table.insert(rows,1,'')
        end
    end
    local rgb,mask={},{}
    local function color(r,g,b) return string.char(b,g,r) end
    for y=0,15 do for x=0,47 do
        local row=rows[y] or ''
        if row:sub(x-2,x-2)=='#' and x>=3 then mask[y*48+x]=true end
    end end
    for y=15,0,-1 do for x=0,47 do
        local k=y*48+x
        local c=color(255,0,255)
        for v=-2,2 do for u=-2,2 do
            if mask[k+48*v+u] and u*u+v*v<=5 then c=color(124,48,105) end
        end end
        for v=-1,1 do for u=-1,1 do
            if mask[k+48*v+u] then c=color(222,94,147) end
        end end
        rgb[#rgb+1]=mask[k] and color(255,255,255) or c
    end end
    local ffi=require('ffi')
    local header=ffi.new('uint8_t[?]',head)
    ffi.copy(header,original,head)
    local words=ffi.cast('uint32_t*',header)
    local base=words[0x448/4]
    local height=0x420/4+words[0x18/4]-base
    assert(height>=0 and height<280 and words[height]-base==48)
    words[height]=base+64
    return ffi.string(header,head)..table.concat(rgb)..original:sub(head+1)
end
