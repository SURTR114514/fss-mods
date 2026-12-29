-- JP 2.0002j and EN 2.0002e. mod.sym.va already returns a live address, including ASLR.
-- Resolve everything before allocating sprite banks or installing hooks.
return function(mod)
    local m,v=mod.mem,{}
    local en=m.read_u32(m.base()+m.read_u32(m.base()+0x3c)+8)==0x6b21e796
    v.en=en
    v.zh=not en and m.read_cstr(m.base()+0x51f680,12)=='SimHei'
    -- Loader bank numbers are four lower in EN. The English HUD has
    -- separate name and status artwork in the English resource module.
    v.bank=en and {hero=145,caster=149,npc=165,face=78,card=883,labels=75,icons=57,frame=63,numbers=55}
              or {hero=149,caster=153,npc=169,face=82,card=887,labels=79,icons=61,frame=67,numbers=59}
    local required={
        'actor_ai','actor_by_handle','arche_sword','beh_479e40','char_ai',
        'char_attack_hits','char_hit_target','char_skill_find','char_take_hit','char_unload',
        'clip_jitter','clip_seq_step','ent_move_h','entity_sprite_desc','g_rand_seed',
        'g_world','g_zdd','gfx_pool_flush','gfx_scene_snapshot','hud_bar_row_geom',
        'item_fits','member_create','member_skill_at','menu_item_fits','mh_409150',
        'mm_5956c0','mm_596620','opt_settings','opt_title_str','orbit_step',
        'party_stat_mp_display','pslot_init','rd_48c150','room_formation','room_leader_set',
        'room_member_join','room_member_leave','room_party_level','room_stats_refresh','sana_skills',
        'scene_spawn_at_door','shot_end','si_41d4a0','skill_cast','skill_stage',
        'slash_step','stat_table','tm_41d780','tm_560a40','win_tick',
        'wn_5624c0',
    }
    for _,name in ipairs(required) do
        local ptr=mod.sym.va(name)
        assert(ptr and ptr~=0,'Louise missing loader symbol: '..name)
        v[name]=ptr
    end
    -- Unnamed routines. A compatible Boss bar may already own the ribbon
    -- entry. Check its interior instead of assuming an untouched prologue.
    v.clip_reset=v.clip_jitter+0x60
    v.draw_status=v.party_stat_mp_display+0x390
    v.draw_ribbon=v.hud_bar_row_geom+0x2e0
    assert(m.read_u32(v.clip_reset)==0x0424448b and m.read_u32(v.clip_reset+4)==0x8966c933,'Louise: clip reset')
    assert(m.read_u32(v.draw_status)==0x560cec83,'Louise: status strip')
    assert(m.read_u32(v.draw_ribbon+0x262)==0x000a3d66,'Louise: spell ribbon')
    -- Both calls must still target gfx_pool_flush (verified in flush.lua).
    v.field_flush=v.rd_48c150+0x2e6
    v.menu_flush=v.gfx_scene_snapshot+0x493
    -- Tables in the same data segment as the named growth table.
    v.arche_growth=v.stat_table+0xdc
    v.skill_table=v.stat_table+0x84b8
    v.diamond_dust=v.skill_table+16*768
    v.icon_rows=v.stat_table-0x5f93c
    v.icon_flags=v.icon_rows+24
    v.chant_clip=v.stat_table-0x50990
    v.smash_clip=v.stat_table-0x4c270
    v.orb_forward=v.stat_table-0x4bc20
    v.orb_high=v.stat_table-0x4b5d0
    v.orb_low=v.stat_table-0x4ac50
    for key,id in pairs{chant_clip=72,smash_clip=104,orb_forward=64,orb_high=96,orb_low=88} do
        assert(m.read_u16(v[key])==id,'Louise clip mismatch: '..key)
    end
    -- In 2.0002j these two prompts moved with the data *after* the font.
    -- spellbooks.lua checks the operands before swapping the strings.
    v.book_hint=v.g_rand_seed-(en and 0x2568 or 0x25c4)
    v.book_info=v.book_hint+(en and 0x9c or 0x90)
    v.icon_bank=v.opt_settings+(en and 0x8bc or 0x8cc)
    v.name_bank=v.opt_settings+(en and 0x904 or 0x914)
    mod.log('Louise loader symbols ready',#required)
    return v
end
