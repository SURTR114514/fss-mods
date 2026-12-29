-- Display strings follow the active game language. Never rewrite original game strings.
local native=mod.ui and mod.ui.native
if not native then mod.log('HD menu requires native Options') return end
local ffi=require('ffi')
for _,sig in ipairs{
    'void* __stdcall GetModuleHandleA(const char*);',
    'void* __stdcall GetProcAddress(void*,const char*);',
    'int __stdcall MultiByteToWideChar(unsigned,int,const char*,int,unsigned short*,int);',
    'int __stdcall WideCharToMultiByte(unsigned,int,const unsigned short*,int,char*,int,const char*,int*);'
} do pcall(ffi.cdef,sig) end
local k=ffi.C
local handle=k.GetModuleHandleA('MagicStoneHD.dll')
local addr=handle~=nil and k.GetProcAddress(handle,'MagicStoneHDOptionsV1') or nil
if addr==nil then mod.log('HD menu needs MagicStoneHD 0.12.0') return end
local hd=ffi.cast('int (__cdecl *)(int,int,int)',addr)
if hd(6,0,0)~=12 then mod.log('HD 0.12.0 native initialization required') return end
local mode=hd(7,0,0) -- 0 native JP, 1 native EN, 2 localized CN
local en=mode==1
local translations={
    ['开启']={'オン','On'},
    ['关闭']={'オフ','Off'},
    ['高清修复设置']={'HD表示設定','HD settings'},
    ['快速治疗提示']={'回復ヒント','Heal hints'},
    ['没有可用的药']={'薬がありません','No medicine'},
    ['调整中文字体、头像和战斗显示，选择后即时预览。']={'文字、顔、戦闘表示を設定します。','Preview fonts, portraits and combat text.'},
    ['在 F2 上方显示自动回复将使用的药和对象。']={'F2で使う薬と対象を表示します。','Show what F2 will use and on whom.'},
    ['高清修复']={'HD表示','HD display'},
    ['关闭后使用原版画面，并隐藏附加的怪物血量。']={'原作の表示に戻すにはオフにします。','Switch off to use the original display.'},
    ['中文字体']={'フォント','Font'},
    ['影响高清中文。开启菜单文字即可在本页预览。']={'メニューでフォントを確認できます。','Preview the selected font in this menu.'},
    ['菜单与标题']={'メニューとタイトル','Menus & title'},
    ['以窗口分辨率显示菜单、列表和标题文字。']={'メニュー、一覧、タイトルの文字を高精細にします。','Render menus, lists and title options in HD.'},
    ['剧情对话']={'会話','Dialogue'},
    ['高清显示人物姓名和对白。']={'名前と会話の文字を高精細にします。','Render character names and dialogue in HD.'},
    ['队伍数值']={'仲間の数値','Party HP/MP'},
    ['高清显示队长和队友的生命、魔力数值。']={'仲間のHPとMPを高精細にします。','Show party HP and MP at window resolution.'},
    ['技能与怪物名']={'技と敵の名前','HUD labels'},
    ['高清显示技能名称、魔力消耗和怪物名称。']={'技の名前、消費MPと敵の名前を表示します。','Show skill names, MP cost and enemy names in HD.'},
    ['战斗跳字']={'戦闘の数値','Combat text'},
    ['高清显示伤害、恢复量和经验值。']={'ダメージと回復量、経験値を高精細にします。','Show damage, healing and experience in HD.'},
    ['角色头像']={'キャラの顔','Portraits'},
    ['放大窗口时使用游戏自带的角色原画。']={'画面拡大時に原作の顔グラフィックを使用します。','Use original portrait art in enlarged windows.'},
    ['显示提示']={'ヒント表示','Show hint'},
    ['受伤或中毒时，显示药名、数量和治疗对象。']={'薬の名前と残りの数、使用対象を表示します。','Show the medicine, quantity and recipient.'},
}
local function cn(s)
    local pair=translations[s]
    if mode~=2 and pair then s=pair[mode+1] end
    local w,b=ffi.new('unsigned short[128]'),ffi.new('char[256]')
    local n=k.MultiByteToWideChar(65001,8,s,#s,w,128)
    local len=k.WideCharToMultiByte(mode==2 and 936 or 932,0,w,n,b,256,nil,nil)
    assert(len>0 and len<64,'HD menu text length')
    return ffi.string(b,len)
end
local function register()
    local families={'黑体','宋体','楷体','微软雅黑','仿宋','幼圆','思源黑体','思源宋体','Noto 黑体','Noto 宋体'}
    if mode==0 then families={'MS Gothic','Yu Gothic','Meiryo','MS Mincho','Noto Sans JP','Noto Serif JP'} end
    if en then families={'Consolas','Courier New','Lucida Console','Cascadia Mono','MS Gothic'} end
    local names,ids,indices={},{},{}
    for i,label in ipairs(families) do
        if hd(2,i-1,0)==1 then
            names[#names+1]=cn(label)
            ids[#names]=i-1
            indices[i-1]=#names
        end
    end
    local function row(key,label,help)
        return {label=cn(label),help=cn(help),labels=key==1 and names or {cn('开启'),cn('关闭')},
            live=true,default=1,
            enabled=function() return key==0 or hd(0,0,0)==1 end,
            get=function()
                local n=hd(0,key,0)
                if key==1 then return indices[n] or 1 end
                return 2-n
            end,
            set=function(v) assert(hd(1,key,key==1 and ids[v] or 2-v)>=0) end}
    end
    local pages={}
    local function add(spec)
        spec.on_save=function() if hd(3,0,0)~=1 then mod.log('HD settings not saved') end end
        spec.on_cancel=function() mod.log('HD preview cancelled') end
        local page,err=native.page(spec)
        if page then pages[page.id]=page else mod.log('HD options failed: '..tostring(err)) end
        return page
    end
    local page=add{
        id='MagicStoneHD',entry=cn('高清修复设置'),title=cn('高清修复设置'),
        entry_help=cn('调整中文字体、头像和战斗显示，选择后即时预览。'),
        rows={
            row(0,'高清修复','关闭后使用原版画面，并隐藏附加的怪物血量。'),
            row(1,'中文字体','影响高清中文。开启菜单文字即可在本页预览。'),
            row(2,'菜单与标题','以窗口分辨率显示菜单、列表和标题文字。'),
            row(3,'剧情对话','高清显示人物姓名和对白。'),
            row(4,'队伍数值','高清显示队长和队友的生命、魔力数值。'),
            row(5,'技能与怪物名','高清显示技能名称、魔力消耗和怪物名称。'),
            row(6,'战斗跳字','高清显示伤害、恢复量和经验值。'),
            row(7,'角色头像','放大窗口时使用游戏自带的角色原画。')
        }
    }
    if not page then return end
    -- The loader fits eight rows on a page, and the page above is full.
    add{
        id='MagicStoneQuickHeal',entry=cn('快速治疗提示'),title=cn('快速治疗提示'),
        entry_help=cn('在 F2 上方显示自动回复将使用的药和对象。'),
        rows={row(8,'显示提示','受伤或中毒时，显示药名、数量和治疗对象。')}
    }
    if not en then
    -- The JP graphics page asks for nine slots, not the ten expected by
    -- loader 0.2.0, and has an extra ruby option (26). Restrict both fixes
    -- to the two-column list belonging to this page, never retail Options.
    mod.hook.typed(mod.sym.va('ui_list_new'),'int __thiscall(void*, int, int, int, int, int, int)',{
        pre=function(c)
            local a=c.args
            if a[2]==40 and a[3]==56 and a[4]==9 and a[5]==2 and a[6]==9 then
                local open=pages[native.status().open]
                if open then a[4],a[6]=#open.rows+3,#open.rows+3 end
            end
        end
    })
    mod.hook.typed(mod.sym.va('ui_list_add'),'int __thiscall(void*, int, int)',{
        pre=function(c)
            local a=c.args
            if a[2]==0 and a[3]==26 then
                local open=pages[native.status().open]
                if open and open.list==tonumber(ffi.cast('uintptr_t',a[1])) then c.blocked,c.ret=true,-1 end
            end
        end
    })
    end
    mod.log('HD options ready, fonts: '..#names..', selected: '..hd(0,1,0))
end
-- The tag above F2: which item the quick heal would use, and on whom.
local heal
do
    local p=k.GetProcAddress(handle,'MagicStoneHDQuickHealV1')
    local chunk,why=loadfile(mod.dir..'quickheal.lua')
    if p==nil or not chunk then mod.log('Quick heal tag unavailable: '..tostring(why or 'old MagicStoneHD.dll'))
    else
        local ok,fn=pcall(chunk,mod,hd,ffi.cast('int (__cdecl *)(int,int,const char*,int,unsigned,unsigned)',p),cn)
        if ok then heal=fn else mod.log('Quick heal tag off: '..tostring(fn)) end
    end
end
-- The D3D device can be created after Lua startup.
local frames,refresh=0,0
mod.on_frame(function()
    if refresh==0 then
        local g=mod.gfx.info()
        hd(5,g.view_w or 640,g.hud or 0)
    end
    refresh=(refresh+1)%8
    if heal and frames>=600 then heal() end
    if frames>=600 then return end
    frames=frames+1
    if hd(4,0,0)>0 then frames=600;register()
    elseif frames==600 then mod.log('HD renderer unavailable') end
end)
