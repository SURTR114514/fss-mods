-- Learned spells and companion magic preference. Values are kept by the loader in
-- oss_mods.cfg, see mod.toml. Source text is UTF-8, emit GBK for Chinese and CP932 for Japanese.
return function(mod,cnFont)
    local ffi=require('ffi')
    local S={}
    local KEY='unlock_all'
    local value=mod.config and mod.config.get(KEY)==true or false
    local ward=mod.config and mod.config.get('ward_mode')
    if ward~=2 and ward~=3 then ward=1 end
    function S.ward() return ward end
    local function setWard(v)
        if v~=1 and v~=2 and v~=3 then return end
        ward=v
        if mod.config then mod.config.set('ward_mode',v) end
        mod.log('Companion Ward mode',v)
    end
    function S.all() return value end
    function S.set(on)
        value=on==true
        if mod.config then mod.config.set(KEY,value) end
        mod.log('All spells',value and 'unlocked' or 'by level')
    end

    local native=mod.ui and mod.ui.native
    if not native then mod.log('Louise options need native Options') return S end
    for _,sig in ipairs{
        'int __stdcall MultiByteToWideChar(unsigned,int,const char*,int,unsigned short*,int);',
        'int __stdcall WideCharToMultiByte(unsigned,int,const unsigned short*,int,char*,int,const char*,int*);'
    } do pcall(ffi.cdef,sig) end
    local function text(zh,en,jp)
        if mod.va.en then return en end
        if not cnFont then zh=assert(jp) end
        local w,b=ffi.new('unsigned short[128]'),ffi.new('char[256]')
        local n=ffi.C.MultiByteToWideChar(65001,8,zh,#zh,w,128)
        local len=ffi.C.WideCharToMultiByte(cnFont and 936 or 932,0,w,n,b,256,nil,nil)
        assert(len>0 and len<64,'option text length')
        return ffi.string(b,len)
    end
    local ID='MagicStoneLouise'
    local function register()
        local page,err=native.page{
            id=ID,entry=text('鲁伊泽设置','Louise','ルイーゼ設定'),title=text('鲁伊泽设置','Louise','ルイーゼ設定'),
            entry_help=text('设置技能、队友施法和战斗语音。','Spells, companion magic and battle voice.','魔法、仲間の行動と戦闘ボイスを設定します。'),
            rows={{label=text('全技能解锁','All spells','全魔法を習得'),labels={text('开启','On','オン'),text('关闭','Off','オフ')},default=2,
                help=text('开启后不看等级，全部技能都能用。','On: every spell, whatever her level.','レベルに関係なく全魔法を使えます。'),
                get=function() return value and 1 or 2 end,
                set=function(v) S.set(v==1) end},
                {label=text('队友磐岩加护','Ally Ward','仲間の岩の加護'),default=1,
                 labels={text('开启','Auto','自動'),text('不开启','Off','禁止'),text('只开启','Only','加護のみ')},
                 help=text('按战况使用、禁用或只用加护。遵守用魔指令和ＡＢ书限制。','Auto, no Ward or Ward only. Respects MP orders and books A/B.','自動、禁止、加護のみ。ＭＰ指示と魔法書ＡＢに従う。'),
                 get=S.ward,set=setWard},
                {label=text('战斗语音','Battle voice','戦闘ボイス'),default=1,
                 labels={text('全部','All','すべて'),text('仅魔法','Spells','魔法のみ'),text('关闭','Off','オフ')},
                 help=text('仅影响鲁伊泽。需要本地语音文件。','Louise only. Requires local voice files.','ルイーゼ専用。別途音声ファイルが必要です。'),
                 get=mod.voice.mode,set=mod.voice.set}}

        }
        if not page then mod.log('Louise options failed',err) return end
        -- The JP page asks for nine places, not ten, and has a row of its own (26).
        -- Correct both only for this page.
        assert(mod.hook.typed(mod.sym.va('ui_list_new'),'int __thiscall(void*, int, int, int, int, int, int)',{
            pre=function(c)
                local a=c.args
                if a[2]==40 and a[3]==56 and a[4]==9 and a[5]==2 and a[6]==9 and native.status().open==ID then
                    a[4],a[6]=#page.rows+3,#page.rows+3
                end
            end
        }))
        assert(mod.hook.typed(mod.sym.va('ui_list_add'),'int __thiscall(void*, int, int)',{
            pre=function(c)
                local a=c.args
                if a[2]==0 and a[3]==26 and native.status().open==ID and page.list==tonumber(ffi.cast('uintptr_t',a[1])) then
                    c.blocked,c.ret=true,-1
                end
            end
        }))
        mod.log('Louise options ready, all spells:',value and 1 or 0,'Ward mode',ward)
    end
    -- A little later than the HD page, which waits for its renderer.
    local frames,done=0,false
    function S.frame()
        if done then return end
        frames=frames+1
        if frames>=90 then
            done=true
            local ok,why=pcall(register)
            if not ok then mod.log('Louise options off',why) end
        end
    end
    return S
end
