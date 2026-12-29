-- Keep retail pathfinding, obstacle checks, F3 orders and combat engagement.
-- Only translate combat actions for the actor selected by the engine.
return function(mod,skills,id,veil,ward,settings)
    local ffi=require('ffi')
    local game,m=mod.game,mod.mem
    local d,u,i,put=m.read_u32,m.read_u16,m.read_i32,m.write_u32
    local request=ffi.cast('void (__thiscall *)(uint32_t,uint32_t,int,int,int,uint32_t)',mod.va.beh_479e40)
    local abs,min,max=math.abs,math.min,math.max
    local arche=100000101
    local bosses={}
    for _,code in ipairs{100171,100175,59993,100176,100177,100178,100184,100183,100191,100185,100173,100180} do bosses[code]=true end
    local A,t={},nil
    function A.clear() t=nil end
    function A.sync(a,b,lead,room,grid)
        if lead or b==0 then A.clear() return end
        if not t or t.a~=a or t.b~=b or t.room~=room or t.grid~=grid then
            t={a=a,b=b,room=room,grid=grid,n=0,hit=0,spell=0,shots={},guard=0,pressure=0,cd={},hop=0}
        end
    end
    local function ours(a,b) return t and t.a==a and t.b==b end
    -- The 50010 host tries to draw its sword while engaged. Only mask
    -- that check in combat. A drawn sword in town triggers repeated sheathe
    -- requests before the engine gets to recompute the follower's direction.
    local function restore(ctx) put(ctx.weaponAt,0) end
    function A.before(ctx,a,b)
        if not ours(a,b) or (game.map.event and game.map.event()) then return end
        local st,order=d(a+0x760),i(a+0x1425c)
        if st==0 or i(st+0x54)<=0 or (order~=1 and order~=4 and order~=5) then return end
        local lead=d(t.room+0x200c)
        if lead==0 or d(lead+0xa14)~=d(a+0x14268) or d(a+0x14268)==0 then return end
        if order~=t.order or t.lead~=lead then
            t.order,t.lead,t.guard,t.pressure,t.interrupted=order,lead,0,0,nil
        end
        if u(a+0x142a4)~=0 and d(st+0xd8)==0 then
            ctx.weaponAt,ctx.restoreParty=st+0xd8,restore
            put(ctx.weaponAt,1)
        end
    end
    -- Companion policy only. The player keeps the original books and HUD.
    local manual={gems=true,refraction=true,uchoten=true}
    local ranked={rockfall=true,bedrock=true,barrier=true,peaks=true,sandstorm=true}
    local function accepts(family)
        if manual[family] then return false end
        local rule=settings.ward()
        return family=='bedrock' and rule~=2 or family~='bedrock' and rule~=3
    end
    function A.guarding(a,b) return ours(a,b) and t.guard>t.n end
    function A.striking(a,b) return ours(a,b) and t.heavy and t.heavy>=t.n end
    function A.take(a,b)
        if not ours(a,b) or not t.pending or t.pending.untilTick<t.n then return end
        local s=t.pending
        t.pending=nil
        if not accepts(s.family) or not skills.allowed(s.key) or d(b+76)~=s.row then return end
        t.casting=s
        return s.spell
    end
    function A.paid(spell)
        if not t or not t.casting or t.casting.spell~=spell then return end
        local s=t.casting
        t.casting=nil
        t.interrupted=nil
        t.spell=t.n+({[2]=380,[3]=155,[4]=42})[s.mode]
        t.cd[s.family]=t.n+s.delay
        -- Interrupted chants never count as a cast. Ranks I and II share history.
        t.repeatCount=t.last==s.family and t.repeatCount+1 or 1
        t.previous,t.last,t.lastTarget=t.last,s.family,s.target
        mod.log('Companion cast',s.key,'policy',s.mode)
    end
    local function priority(a)
        -- Read the effective attack/assist permissions installed by
        -- room_formation. They include the per-member override of F4.
        local attack,support=u(a+0x14844),u(a+0x14848)
        if attack==0 then return 0 end
        if attack==1 or support==0 then return 2 end
        return attack>=4 and 4 or 3
    end
    -- Enemy projectiles use the same pool as Barrier II. Track motion,
    -- never change a shot. Ignore friendly fire, stale slots, receding
    -- projectiles and trajectories passing above or below the body.
    local function incomingShot(b,x,y)
        local w=game.roster and game.roster.world()
        if not w or not w.world or w.world==0 then return false end
        local risk=false
        for k=0,63 do
            local s=d(w.world+0x1060+4*k)
            if s~=0 and d(s+0x1d0)~=0 and d(s+0x1dc)==2 and d(s+64)~=0 then
                local body=d(s+64)
                local px,py=i(body+4)+i(body+12)/2,i(body+8)+i(body+16)/2
                local prev=t.shots[k]
                local id,code=d(s+0x1d8),d(s+0x1d4)
                if prev and prev.ptr==s and prev.id==id and prev.code==code then
                    local dt=t.n-prev.n
                    if dt>0 and dt<=6 then
                        local vx,vy=(px-prev.x)/dt,(py-prev.y)/dt
                        local dx=px-x
                        if abs(vx)>=75 and dx*vx<0 and abs(dx)<=25500 then
                            local eta=-dx/vx
                            local height=y-py-eta*vy
                            local lead=u(b+72)==20951 and 24 or 14
                            if eta<=lead and height>=-500 and height<=i(b+16)+600 then risk=true end
                        end
                    end
                else
                    prev={ptr=s,id=id,code=code}
                    t.shots[k]=prev
                end
                prev.x,prev.y,prev.n=px,py,t.n
            else t.shots[k]=nil end
        end
        return risk
    end
    local function sense(a,b)
        local x,y=i(b+4)+i(b+12)/2,i(b+8)+i(b+16)
        -- Keep the engine target for offense. Anyone can threaten Louise.
        local target=d(a+0x14298)
        local danger=d(b+36)~=0 and incomingShot(b,x,y)
        local chosen,n,left,right,front,threat,boss=nil,0,0,0,false,false,false
        local alliesCasting=false
        local cam=game.camera.get()
        for _,v in ipairs(game.actors.list() or {}) do
            local dx,dy=(v.x+v.w/2-x)/100,(v.y+v.h-y)/100
            local dist=abs(dx)
            if v.party then
                local story=d(v.ptr+0x1d8)
                if story==arche and dist<300 and abs(dy)<115 and (game.actors.hp(v) or 0)>0 then front=true end
                if story~=id and dist<=150 then
                    local body=d(v.ptr+64)
                    if body~=0 and u(body+72)>=20000 and u(body+88)<4 then alliesCasting=true end
                end
            elseif (dist<=420 or (v.ptr==target and cam and dist*100<=cam.width))
                and abs(dy)<145 and d(v.ptr+0x1dc)==2 and (game.actors.hp(v) or 0)>0
                and (not cam or v.x+v.w>=cam.left and v.x<=cam.left+cam.width) then
                local isBoss=bosses[d(v.ptr+0x1d4)]
                if isBoss and v.ptr==target then boss=true end
                if dist<150 and abs(dy)<48 then
                    if dx<0 then left=left+1 else right=right+1 end
                end
                local body=d(v.ptr+64)
                local act=body~=0 and u(body+72) or 0
                if dist>110 and act>=20000 and act<30000 then threat=true end
                -- Observed: sword 52 phases 1/2 telegraph a lunge from
                -- 125 px. Phase 3 can hit at 83 px. 98..117 are reactions.
                -- Check direction and feet, not just an action-number range.
                -- A diving attacker may still be above melee height when a
                -- heavy attack would commit us. Ignore stationary upper floors.
                local diving=dy < -68 and body~=0 and d(body+36)==0
                    and dy+min(65,i(body+24)*.12)>=-68
                if body~=0 and (act>=40 and act<98 or act>=10000 and act<20000)
                    and u(body+88)<=3 and (abs(dy)<=68 or diving) then
                    local face=u(body+44)
                    local toward=dist<=18 or (dx<0 and face==1) or (dx>=0 and face==3)
                    local aimed=d(v.ptr+0x14298)==a
                    local reach=aimed and 135 or 100
                    if (toward or face==0) and dist<=reach then danger=true end
                    -- Org archers can finish their draw before a chant can
                    -- be cancelled. Use the visible wind-up for aimed shots.
                    local code=d(v.ptr+0x1d4)
                    if (code==51110 or code==51111) and act==54 and aimed and toward
                        and abs(dy)<=52 and dist<=315 then danger=true end
                end
                if v.ptr==target then
                    local cx=v.x+v.w/2
                    local visible=cam and cx>=cam.left and cx<cam.left+cam.width and dist*100<=cam.width
                    chosen={ptr=v.ptr,hp=game.actors.hp(v) or 0,dx=dx,dy=dy,dist=dist,h=v.h/100,act=act,
                        canDrop=visible or (not cam and dist<=280)}
                end
                n=n+1
            end
        end
        if chosen then
            chosen.n,chosen.front,chosen.boss=n,front,boss
            chosen.flanked,chosen.line,chosen.threat=left>0 and right>0,max(left,right),threat
            chosen.protect=alliesCasting
        end
        return chosen,danger
    end
    local function cast(a,b,c,v,mode,active)
        if t.n<t.spell or mode<2 then return end
        local only=settings.ward()==3
        if active and only then return end
        local st=d(a+0x760)
        local mp=i(st+0x5c)
        local reserve=mode==4 and 0 or math.floor(i(st+0x60)*(mode==2 and .48 or .16))
        -- The row is shared by every spell. Prepare only the winner, never
        -- speculative candidates. Scoring has no side effects on the spellbook.
        local function available(k)
            if not skills.allowed(k) then return end
            local s=skills.spell(k)
            if mp>=reserve+s.cost and (not s.ready or s.ready(a,b)) then return s end
        end
        local function ready(key)
            return accepts(key) and t.n>=(t.cd[key] or 0) and (key~=t.last or t.repeatCount<2)
        end
        local function start(key,delay,pick,s)
            local row=skills.prepare(a,b,s.id,s)
            if not row then return end
            request(a,c,s.id,210,0,0)
            put(c+16,14)
            t.pending={key=pick,family=key,mode=mode,delay=delay,spell=s,untilTick=t.n+3,row=row,
                target=v.ptr}
            t.spell=t.n+60
            return true
        end
        -- Rank preference applies only when the player gave us both ranks.
        -- An A/B book with only II must still pass the usual cost, reserve,
        -- cooldown and spell checks. An I on page C is manual only.
        local function second(key,prefer)
            if ranked[key] and (prefer or not skills.allowed(key)) then return available(key..'2') end
        end
        local function try(key,delay,upgrade)
            if not ready(key) then return end
            local high=second(key,upgrade)
            if high then return start(key,delay,key..'2',high) end
            local low=available(key)
            if low then return start(key,delay,key,low) end
        end
        local close=v.dist<85
        local strong=mode==4 or v.boss or v.n>=3
        if only then
            if mode>=3 then return try('bedrock',150,strong) end
            return
        end
        -- Beyond the normal engagement band only offer spells that can
        -- really hit. Peaks II ends at 325 px. Rockfall aims at release.
        if v.dist>280 then
            if v.dist<=325 and abs(v.dy)<=50 and ready('peaks') then
                local high=second('peaks',mode>=3 or strong)
                if high then return start('peaks',165,'peaks2',high) end
            end
            if v.canDrop and abs(v.dy)<=110 then return try('rockfall',90,mode>=3 or strong) end
            return
        end
        -- Keep the original emergency Ward and the melee fighter's priorities.
        if v.flanked and try('quake',200) then return true end
        if not active and mode>=3 and (not v.front or t.pressure>=12 or v.flanked or (close and v.n>=2))
            and try('bedrock',150,strong) then return true end
        if active and (close or (v.dist<185 and abs(v.dy)<94)) then return end
        if active then
            if mode>=3 and v.threat and try('barrier',960,true) then return true end
            if mode>=3 and v.protect and v.dist<165 and try('barrier',960,false) then return true end
            if v.n>=2 or v.boss then
                if v.line>=2 and try('peaks',165,strong) then return true end
                if abs(v.dy)<65 and try('sandstorm',370,strong) then return true end
            end
            if v.canDrop and abs(v.dy)<=110 then return try('rockfall',90,strong) end
            return
        end

        -- Like the native caster, vary spells even against one ordinary foe.
        -- A family gets one ticket regardless of how many ranks are equipped.
        local dist,height=v.dist,abs(v.dy)
        local rich=mode>=3 and mp>=.52*i(st+0x60)
        local durable=v.boss or v.hp>=150 or v.ptr==t.lastTarget
        local choices,total={},0
        local function offer(key,delay,weight,two,preferHigh,highOnly)
            if not ready(key) then return end
            local low
            if not highOnly then low=available(key) end
            local high=two and second(key,mode>=3 or strong)
            if not low and not high then return end
            if key==t.last then
                weight=weight*.075
            elseif key==t.previous then weight=weight*.54 end
            total=total+weight
            choices[#choices+1]={key=key,delay=delay,low=low,high=high,prefer=preferHigh,ceiling=total}
        end
        if height<=40 and dist<=128 then
            offer('quake',200,close and 104 or 29)
        end
        -- At point blank prefer a book strike or guard when a shock wave
        -- is unavailable. No long-range chant through a melee attack.
        if dist>=60 then
            if v.canDrop and height<=110 and not close then
                offer('rockfall',90,height>62 and 82 or dist>215 and 54 or 35,true,strong)
            end
            if height<=50 then
                offer('peaks',165,v.line>=2 and 91 or dist<172 and 56 or 36,true,
                    strong or dist>210,dist>240)
            end
            if not close and height<=95 and (v.n>=2 or durable or rich) then
                offer('sandstorm',370,(v.n>=2 or durable) and 56 or 18,true,strong or (rich and durable))
            end
            if mode>=3 and not close then
                if v.threat or (v.protect and dist<165) then
                    offer('barrier',960,v.threat and 43 or 9,true,v.threat)
                end
            end
        end
        if total==0 then return end
        local roll=math.random()*total
        for _,pick in ipairs(choices) do
            if roll<pick.ceiling then
                local upgrade=pick.high and (not pick.low or pick.prefer or
                    (rich and pick.key~='barrier' and math.random()<.42))
                if upgrade then return start(pick.key,pick.delay,pick.key..'2',pick.high) end
                return start(pick.key,pick.delay,pick.key,pick.low)
            end
        end
    end
    function A.continue(a,b)
        if not ours(a,b) or not t.casting then return false end
        local s=t.casting
        local mode=priority(a)
        if not accepts(s.family) or mode<2 or (mode==2 and (s.family=='bedrock' or s.family=='barrier'))
            or not skills.allowed(s.key) then return false end
        local lead=d(t.room+0x200c)
        if lead==0 or (veil.get(id) and veil.get(d(lead+0xa10))) then return false end
        -- Ask the native chant stage to cancel while it is still legal.
        -- No clip resets or shortcuts through the cancellation animation.
        if s.retreat then return false end
        local charging=u(b+102)<1000
        if t.n%3~=0 and charging then return true end
        local v,danger=sense(a,b)
        if charging and danger and d(b+36)~=0 then
            s.retreat=true
            -- Two aborted wind-ups close together: leave an opening for a
            -- free attack instead of starting a third chant immediately.
            if t.interrupted and t.n-t.interrupted<=165 then
                t.spell=max(t.spell,t.n+84)
                t.interrupted=nil
            else t.interrupted=t.n end
            return false
        end
        if not v then return false end
        if s.family=='rockfall' and (not v.canDrop or abs(v.dy)>112 or
            (v.dist>16 and ((u(b+44)==3)~=(v.dx<0)))) then return false end
        return true
    end
    function A.think(a,b)
        local c=a+0x14874
        local raw=u(c+20)
        -- Never discard damage, incapacitation, script or warp commands.
        if raw==3 or raw==4 or (raw>=10100 and raw<10200) or raw==20141 then
            request(a,c,0,0,0,0)
        elseif raw~=0 and raw~=10301 and raw~=10302 and raw~=10303 and raw~=20951 then return end
        if not ours(a,b) then return end
        t.n=t.n+1
        local act=u(b+72)
        if raw==10301 or raw==10302 or raw==10303 or raw==20951 then request(a,c,0,0,0,0) end
        if act~=0 then
            -- Measure the pause from the end of a real attack. The request
            -- cooldown alone often expires before the book has come down.
            if (act==10301 or act==10302) and not ward.active(a) then t.basic=t.n+12 end
            return
        end
        local st=d(a+0x760)
        if st==0 or i(st+0x54)<=0 or u(a+0x142a4)==0 or (game.map.event and game.map.event()) then
            t.pressure,t.guard,t.interrupted=0,0,nil return
        end
        local lead=d(t.room+0x200c)
        if lead==0 or (veil.get(id) and veil.get(d(lead+0xa10))) then return end
        local hold=t.order==1
        local ground=d(b+36)~=0
        -- Respect native guard orders before offering a new spell or strike.
        -- A short renewable hold bridges scans. A second wind-up can always
        -- start another guard, even if we just blocked the previous attack.
        local native=ground and d(c+12)==11
        local v,danger
        if t.n%3==0 then v,danger=sense(a,b) end
        if not ground then t.guard=0
        elseif danger then t.guard=t.n+6
        elseif native and t.guard<=t.n then t.guard=t.n+1 end
        if ground and t.guard>t.n then
            if not native then put(c+12,11) end
            return
        end
        if t.n%3~=0 then return end
        if not v then t.pressure=0 return end
        local active=ward.active(a)
        t.pressure=v.dist<=90 and min(t.pressure+3,90) or max(0,t.pressure-3)
        -- Direction, speed and jumps belong to the native command. Wait
        -- for the engine to face its target before a directional attack.
        if v.dist>14 and ((u(b+44)==3)~=(v.dx<0)) then return end
        if cast(a,b,c,v,priority(a),active) then return end
        if t.n<t.hit then return end
        -- Only take an evasive hop already cleared by the game's terrain probe.
        if not hold and not active and ground and t.n>=t.hop and v.dist<70 and raw==10108
            and skills.prepare(a,b,10303) then
            request(a,c,10303,210,0,0)
            t.hop=t.n+125
            return
        end
        local skill,dir
        if not active and t.basic and t.n<t.basic then return end
        if active then
            if v.dist>129 or abs(v.dy)>105 then return end
            skill,dir=10301,v.dy < -33 and 1 or (v.h<=34 or v.dy>22) and 3 or 0
            if not skills.prepare(a,b,10302) then return end
        elseif v.dist<39 and abs(v.dy)<40 then skill,dir=10302,0
        elseif v.dist<=181 and abs(v.dy)<85 then
            skill,dir=10301,v.dy < -24 and 1 or (v.dy>22 or (v.h<=28 and v.dist<80)) and 3 or 0
        end
        if skill and skills.prepare(a,b,skill) then
            request(a,c,skill,210,dir,0)
            t.heavy=active and t.n+4 or nil
            t.hit=t.n+15
        end
    end
    return A
end
