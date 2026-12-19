-- Game-facing coordinator. Only the original main script may issue dialog actions.
return function(A)
local S,P,M=A.store,A.parse,A.math
local function changed()
    A.cache=nil;A.rev=(A.rev or 0)+1
end
A.changed=changed
local function now() return os.time() end
local function notice(s) if A.say then A.say(s) end end
function A.persist()
    changed()
    if not A.db or not A.db:save() then notice('Настройки профиля не сохранены. Проверьте папку config.') end
end
function A.log(kind,e)
    if A.db then A.db:add(kind,now(),e) end
end
function A.online(force)
    local tm=now()
    if not force and A.check and tm==A.check then return end
    A.check=tm
    local spawned=sampIsLocalPlayerSpawned()
    local key,label,account
    if spawned then
        local ok,addr,port=pcall(sampGetCurrentServerAddress)
        local found,yes,id=pcall(sampGetPlayerIdByCharHandle,PLAYER_PED)
        local nickok,nick=false,nil
        if found and yes then nickok,nick=pcall(sampGetPlayerNickname,id) end
        if ok and type(addr)=='string' and addr~='' and addr~='0.0.0.0' and port and nickok and nick and nick~='' then
            key=S.key(addr..':'..tostring(port)..'/'..nick);account=S.key(nick)
            local success,n=pcall(sampGetCurrentServerName)
            label=success and type(n)=='string' and P.clean(n):sub(1,42) or ('Профиль '..key)
        else key='volatile';label='Без идентификатора' end
    end
    if A.key~=key then
        if A.db then A.log('leave'); A.db:save() end
        if A.cancel then A.cancel('Смена подключения',true) end
        A.key=key;A.server=label; A.db=nil;A.p=nil;A.pending=nil
        A.scan.last=nil; A.scan.selected=nil; A.localRow=nil; A.uiState=nil; A.snap=nil; A.recentCache=nil
        if key then
            local d=S.open(A.root,key=='volatile' and S.key(tostring({})..tm) or key,tm)
            A.profiles={key}
            if key=='volatile' then d.readonly=true
            elseif account then
                local path=A.root..'profiles-'..account..'.json'
                local roster=S.load(path)
                for id,enabled in pairs(roster) do
                    if type(id)=='string' and id:match('^%x%x%x%x%x%x%x%x$') and id~=key and enabled==true then A.profiles[#A.profiles+1]=id end
                end
                if not roster[key] then roster[key]=true;S.save(path,roster) end
            end
            A.db=d;A.p=d.p; A.p.btc=nil;A.p.asc=nil
            -- Preserve last observed quotes for display only until a new sync.
            A.log('join')
            if d.bad>0 or d.status=='damaged' or d.status=='backup' or d.readonly then
                notice('Есть предупреждения хранилища. Откройте настройки MiningMAX.')
            end
        end
        changed()
    end
    if A.db and (not A.beat or tm-A.beat>=300 or tm<A.beat) then
        A.beat=tm; A.log('online')
    end
    if A.pending and (tm<A.pending.at or tm-A.pending.at>15) then A.pending=nil end
end
function A.price(coin,value,source,factor)
    if not A.p or not P.finite(value,1e-8,1e10) then return end
    local q={value=value,time=now(),source=source,factor=factor}
    A.p[coin]=q; A.p['last'..coin]=q
    A.log('quote',{coin=coin:upper(),value=value,mode=source})
    changed()
end
function A.newOperation(mode)
    if A.snap then A.snap.dirty=true end
    changed()
    A.operation=(A.operation or 0)+1
    A.sum.btc=0; A.sum.asc=0
    A.pending=nil
    A.log('start',{mode='op'..mode})
    A.touch()
end
function A.touch() A.deadline=getGameTimer() end
function A.markPayment(mode,house,slot)
    if not A.db then return end
    A.nextId=(A.nextId or 0)+1
    A.pending={token=A.db.session..'-pay-'..A.nextId,at=now(),mode=mode,house=house,slot=slot,op=A.operation}
end
function A.payment(coin,value)
    if not A.db then return false end
    local ctx=A.pending
    local tm=now()
    if ctx and (tm<ctx.at or tm-ctx.at>15) then ctx=nil end
    local price=M.price(A.p[coin:lower()],tm)
    if A.db:payment(coin,value,tm,ctx,price) then
        if A.snap then A.snap.dirty=true end
        if ctx and ctx.op==A.operation and A.work.on and A.work.mode==1 then
            local k=coin:lower();A.sum[k]=A.sum[k]+value
        end
        changed()
        return true
    end
    return false
end
-- A shelf is stable only when its address is unique within this house.
function A.keyCards(row)
    local seen={}
    for _,c in ipairs(row.cards) do
        if c.slot then
            local k=(c.rack or 'shelf')..'-'..c.slot
            seen[k]=(seen[k] or 0)+1
        end
    end
    for i,c in ipairs(row.cards) do
        local key=(c.rack or 'shelf')..'-'..(c.slot or i)
        c.inferred=not c.slot or seen[key]~=1
        if c.inferred then key='pos-'..i end
        local signature=c.kind..'-'..c.level
        c.key=key..'-'..signature
        c.position=key
    end
end
function A.snapshot(result)
    if not A.db then return end
    local d=A.db
    local at=result.time
    local before=A.snap
    local oldRows={}
    if before and not before.dirty and (before.unknown or 0)==0 then
        for _,r in ipairs(before.rows) do oldRows[r.id]=r end
    end
    A.p.fallback=A.utils.defaultHouseSpeed()
    if result.price then A.price('btc',result.price,'game',result.factor)
    elseif M.price(A.p.btc,at) then result.cached=true
    else A.p.btc=nil end
    for _,row in ipairs(result.rows) do
        A.keyCards(row)
        local h=d:house(row.id)
        h.last=at
        if row.speed then h.detected=row.speed;h.detectedAt=at end
        h.recent=type(h.recent)=='table' and h.recent or {}
        local b,a=0,0
        for _,c in ipairs(row.cards) do
            c.previous=nil;c.measuredDrain=nil
            local old=h.recent[c.position]
            local key=c.key
            local e={house=row.id,slot=key,value=c.cooling}
            if type(old)=='table' then
                if old.key~=key then
                    A.log('changed',e)
                    h.slots[key]=nil
                elseif old.active~=c.active then A.log(c.active and 'run' or 'stop',e)
                elseif old.cooling and c.cooling and P.finite(old.cooling,0,100) and c.cooling>old.cooling+.01 then A.log('refill',e) end
                if old.key==key and P.finite(old.at) and at>old.at and at-old.at<=86400 then
                    c.previous=old
                    if old.active and c.active and P.finite(c.cooling,0,100) and P.finite(old.cooling,0,100) and old.cooling>c.cooling then
                        c.measuredDrain=(old.cooling-c.cooling)*3600/(at-old.at)
                    end
                end
            end
            h.recent[c.position]={key=key,at=at,upgraded=c.upgraded,cap=c.btcCap,btc=c.btc,asc=c.asc,cooling=c.cooling,active=c.active,price=result.price,speed=row.speed}
            b=b+(c.btc or 0);a=a+(c.asc or 0)
        end
        row.sampleTime=at
        M.observe(row,oldRows[row.id],A.p,at,result.price,before and before.price,(result.unknown or 0)>0)
        A.log('snapshot',{house=row.id,value=#row.cards,btc=b,asc=a,partial=row.partial})
    end
    A.snap=result
    A.persist()
end
function A.view(rows,tag)
    local tm=now()
    local p=A.p or {}
    p.fallback=A.utils.defaultHouseSpeed();p.threshold=A.saved.warningAt
    local cached=A.cache
    if cached and cached.rows==rows and cached.tag==tag and cached.tm==tm then return cached.t end
    local t=M.compute(rows,p,tm,{trace=tag=='scan'})
    t.server=A.key;t.time=tm
    if tag=='scan' and A.snap and ((A.snap.unknown or 0)>0 or A.snap.time>tm or tm-A.snap.time>1800 or A.snap.dirty==true) then
        t.partial=true; t.net=nil;t.plan.trace=nil
        t.stale=A.snap.time>tm or tm-A.snap.time>1800 or A.snap.dirty==true
    end
    A.cache={rows=rows,tm=tm,tag=tag,t=t}
    return t
end
function A.summary()
    return A.view(A.snap and A.snap.rows or A.empty,'scan')
end
-- Both models share one timestamp, price, rates, expenses and set of houses.
-- Changing this preference never starts a withdrawal.
function A.income()
    local base=A.summary()
    local n=A.p.cadence or 0
    if base.daily and base.daily.cadence==n then return base.daily end
    local opt={trace=true,ignoreStorage=n==0,collect=n>0 and n or nil}
    local result=M.compute(A.snap and A.snap.rows or A.empty,A.p,base.time,opt)
    if base.partial then result.partial=true;result.net=nil;result.plan.trace=nil end
    result.stale=base.stale
    result.cadence=n
    result.schedule=n==0 and 'при сборе вовремя' or 'при сборе каждые '..n..' ч'
    if n==1 then result.schedule='при сборе каждый час' end
    result.byHouse={}
    for _,r in ipairs(result.rows) do result.byHouse[r.id]=r end
    base.daily=result
    return result
end
function A.localFarm(title,raw)
    local house=P.house(title)
    local speed,conflict=P.speed(title)
    local row={id=house or 0,speed=speed,conflict=conflict,cards={},lookup={},at=now()}
    if not speed and not conflict and A.snap and now()>=A.snap.time and now()-A.snap.time<=1800 then
        for _,v in ipairs(A.snap.rows) do if v.id==house then row.speed=v.speed; break end end
    end
    for i,v in ipairs(raw) do
        local c=P.card(v[2])
        if c then row.cards[#row.cards+1]=c;row.lookup[i]=c
        elseif not P.lower(v[2]):find('пуст') and not P.lower(v[2]):find('свобод') then row.partial=true end
    end
    A.keyCards(row)
    A.localRow=row; A.localList={row}
    changed()
end
-- Rolling 24 hours, independent of midnight, local day settings or the session start.
function A.recent()
    local tm=now()
    local db=A.db
    local prev=A.recentCache
    if prev and prev.db==db and prev.rev==db.revision and prev.at==tm then return prev end
    local r={at=tm,db=db,rev=db.revision,count=0,btc=0,asc=0,cash=0}
    for _,e in ipairs(db.events) do
        if e.kind=='payment' and e.at>tm-86400 and e.at<=tm then
            local k=e.coin:lower()
            r[k]=r[k]+e.value
            if e.cash then r.cash=r.cash+e.cash else r.unpriced=true end
            r.count=r.count+1
        end
    end
    if r.unpriced or r.count==0 then r.cash=nil end
    A.recentCache=r
    return r
end
function A.day(ts,cut)
    local d=os.date('*t',ts)
    if d.hour<(cut or 0) then d.day=d.day-1 end
    d.hour=cut or 0; d.min=0; d.sec=0; d.isdst=nil
    return os.time(d)
end
function A.history(days,house,slot,session,cut,clock,archive)
    local d=archive or A.db
    local at=clock or now()
    local dt=os.date('*t',A.day(at,cut))
    dt.day=dt.day-days+1;dt.isdst=nil
    local start=os.time(dt)
    local r={events={},bars={},count=0,btc=0,asc=0,cash=0,capital=0,expense=0,hasExpense=false,hasCapital=false,
        quote={},houses={},start=start,at=at}
    for i=1,days do
        local t=os.time(dt)
        r.bars[i]={at=t}
        dt.day=dt.day+1;dt.isdst=nil
    end
    for _,e in ipairs(d and d.events or {}) do
        if e.at<=at and (session and e.session==d.session or not session and e.at>=start)
            and (not house or e.house==house) and (not slot or e.slot==slot) then
            r.events[#r.events+1]=e
            if e.kind=='payment' then
                r.count=r.count+1
                local coin=e.coin:lower()
                r[coin]=r[coin]+e.value
                if e.cash then r.cash=r.cash+e.cash else r.unpriced=true end
                for i=days,1,-1 do
                    local b=r.bars[i]
                    if e.at>=b.at then
                        b[coin]=(b[coin] or 0)+e.value
                        if e.cash then b.cash=(b.cash or 0)+e.cash else b.unknown=true end
                        break
                    end
                end
            elseif e.kind=='quote' and e.coin=='BTC' then r.quote[#r.quote+1]=e
            elseif e.kind=='capital' and e.value then r.capital=r.capital+e.value;r.hasCapital=true
            elseif (e.kind=='electric' or e.kind=='coolant') and e.value then r.expense=r.expense+e.value;r.hasExpense=true end
        end
    end
    if r.unpriced or r.count==0 then r.cash=nil end
    local sums={btc=0,asc=0}
    local compensation={btc=0,asc=0}
    local last,connected,seconds=nil,false,0
    -- Do not infer offline time when connection records are missing.
    for _,e in ipairs(d and d.events or {}) do
        if e.at<=at and (e.kind=='join' or e.kind=='online' or e.kind=='leave') then
            if connected and last and e.at>=last and e.at-last<=360 and e.kind~='join' then
                seconds=seconds+math.max(0,e.at-math.max(last,start))
            end
            last=e.at;connected=e.kind~='leave'
        end
    end
    if connected and last and d==A.db and at>=last and at-last<=360 then seconds=seconds+math.max(0,at-math.max(last,start)) end
    r.connected=seconds
    for _,e in ipairs(r.events) do
        if e.kind=='payment' then
            local k=e.coin:lower()
            local y=e.value-compensation[k]
            local nextVal=sums[k]+y
            compensation[k]=(nextVal-sums[k])-y
            sums[k]=nextVal
        end
    end
    r.btc=sums.btc;r.asc=sums.asc
    table.sort(r.quote,function(a,b) return a.at<b.at end)
    return r
end
end
