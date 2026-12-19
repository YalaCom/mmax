-- Pure model, in hours, percentage points, game dollars and coins.
-- No MoonLoader, UI, network, persistence, wall clock or game actions.
local M={gpu={.050325,.100650,.150975,.201300,.503250,.631349,.736575,.876874,1.052250,1.227625},
    asic={{1.097990,.503250},{1.280999,.631349},{1.372499,.736575}},
    chances={45,40,35,31,26,22,19,16,13,6,4,3},
    fee={8000000,6000000,5000000,4000000,3000000,2000000,1000000,700000,500000,450000,350000,300000}}
local function num(x,lo,hi)
    if type(x)=='number' and x==x and x> -math.huge and x<math.huge and x>=(lo or 0) and x<=(hi or 1e12) then return x end
end
M.num=num
local function pos(x) return num(x,1e-10) end
function M.price(q,now)
    if type(q)=='table' and pos(q.value) and num(q.time) then
        local age=now-q.time
        if age>=0 and age<=1800 then return q.value end
    end
end
function M.base(c,coin,p)
    p=p or {}
    if not c or not num(c.level,1,10) or c.level%1~=0 then return end
    if c.kind=='GPU' and coin=='btc' then return num((p.gpuRates or {})[tostring(c.level)],1e-9,1e4) or M.gpu[c.level] end
    if c.kind=='ASIC' and M.asic[c.level] then
        local rates=coin=='btc' and p.asicBtcRates or p.asicAscRates
        return num((rates or {})[tostring(c.level)],1e-9,1e4) or M.asic[c.level][coin=='btc' and 1 or 2]
    end
    if c.kind=='ASC' and coin=='asc' then return num((p.ascRates or {})[tostring(c.level)],1e-9,1e4) end
end
-- Legacy reference points from the input model. Prefer explicit in-game multipliers.
-- This is a bounded estimate, not the game's internal price function.
function M.market(price,p)
    if not pos(price) then return nil,'обновите курс','missing' end
    local q=p and p.btc
    if type(q)=='table' and q.value==price and q.source=='game' and num(q.factor,.001,2.4) then
        return q.factor,'игровое окно','game'
    end
    if price<30000 then return 2.4,'оценка при низком курсе','cap' end
    local k
    if price<=59257 then
        k=2.4-.55*(price-30000)/29257
    elseif price<=63808 then
        k=1.85-.23*(price-59257)/4551
    else
        k=math.max(1,1.62-.78*(price-63808)/33808)
    end
    return k,'оценка по курсу','estimate'
end

-- Accepted observations belong to one house in one session, never to the global
-- market. Unreported boosts are included in observed speed. Do not apply twice.
local function configSignature(row,p,h)
    local r={p.ratesVersion or 0,p.gpu10Cap or 0,row.speed or h.speed or p.fallback or 1,p.minutes or 10,p.online or 0,h.extra or 1,
        h.onBonus or 0,h.promo or 1,h.untilTime or 0,h.kitOn or 0,h.kitOff or 0,
        h.architect and 1 or 0,h.upgraded and 1 or 0,h.stack and 1 or 0,h.power==false and 0 or 1}
    return table.concat(r,'/')
end
local function gpuLimit(c,h,p,architect,stack)
    local limit,why,assumed=12,'базовая оценка',true
    if c.upgraded~=nil then
        limit,why=c.upgraded and 24 or 12,'по типу хранилища'
    elseif h.upgraded then
        limit,why,assumed=24,'настройка дома',false
    elseif c.level==10 and (p.gpu10Cap==12 or p.gpu10Cap==24) then
        limit,why,assumed=p.gpu10Cap,'профиль GPU 10',false
    end
    if architect and stack then limit=limit*1.5;why='набор +50%' end
    return limit,why,assumed
end
function M.observe(row,old,p,now,price,previous,dirty)
    row.measure=nil
    local h=(p.houses or {})[tostring(row.id)] or {}
    row.signature=configSignature(row,p,h)
    if dirty or not old or old.conflict or row.conflict or row.partial or old.partial or
       row.signature~=old.signature or not pos(price) or not pos(previous) or
       math.abs(price/previous-1)>.02 or h.power==false or h.balance==0 then return end
    local step=(num(p.minutes,1,120) or 10)*60
    local observations={}
    for _,c in ipairs(row.cards) do
        local a=c.previous
        if c.kind=='GPU' and c.active and a and a.active and c.slot and not c.inferred and a.upgraded==c.upgraded and a.key==c.key
          and a.at==old.sampleTime and num(a.btc) and num(c.btc) and c.btc>a.btc and num(a.cooling)
          and pos(c.cooling) and c.cooling<=a.cooling and not (c.btcCap and a.cap and c.btcCap~=a.cap) then
            local dt=now-a.at
            local n=math.floor(dt/step+.5)
            local custom=(h.slots or {})[c.key] or {}
            local cap=c.btcCap or custom.btcCap or h.GPUbtc or gpuLimit(c,h,p,h.architect,h.stack)
            local base=M.base(c,'btc',p)
            local drain=custom.drain or (h.drain or .462)*(h.architect and .8 or 1)
            local spent=a.cooling-c.cooling
            local coolingOK=math.abs(spent-drain*n*step/3600)<=math.max(.12,.25*drain*n*step/3600)
            if base and n>=1 and dt<=7200 and math.abs(dt-step*n)<=math.min(65,step*.12)
               and c.btc<cap-1e-5 and coolingOK then
                local factor=(c.btc-a.btc)*3600/(n*step*base)
                local expected=M.market(price,p)*(row.speed or h.speed or p.fallback or 1)*(h.extra or 1)
                if factor>=expected*.52 and factor<=expected*2.7 then observations[#observations+1]=factor end
            end
        end
    end
    if #observations<2 then return end
    table.sort(observations)
    local middle=observations[math.ceil(#observations/2)]
    local count,sum=0,0
    for _,x in ipairs(observations) do
        if math.abs(x/middle-1)<=.04 then count=count+1;sum=sum+x end
    end
    if count>=2 and count>=#observations*.7 then
        row.measure={factor=sum/count,n=count,at=now,price=price}
    end
end
local function stream(c,coin)
    return c.kind=='ASIC' or (coin=='btc' and c.kind=='GPU') or (coin=='asc' and c.kind=='ASC')
end
local function min2(x,y)
    if x and y then return math.min(x,y) end
    return x or y
end
function M.plan(p,now,opt)
    opt=opt or {}
    local hours=num(opt.hours,1/60,24*31) or 24
    local step=(num(opt.minutes or p.minutes,1,120) or 10)*60
    local first=num(opt.first or p.first,1,step) or step
    local spans=opt.spans or {}
    local online=num(opt.online or p.online,0,24) or 0
    local price=pos(opt.price) or M.price(p.btc,now)
    local asc=pos(opt.asc) or M.price(p.asc,now)
    local k,source,method=M.market(price,p)
    if method=='game' and M.price(p.btc,now)~=price then k,source,method=M.market(price,nil) end
    if num(opt.k,.001,2.4) then k=opt.k; source='сценарий';method='scenario' end
    local plan={unit='h',confidence='estimate',ticks={},price=price,asc=asc,k=k,source=source,method=method,hours=hours,step=step,now=now,options=opt}
    if opt.trace then plan.trace={[0]=0} end
    for sec=first,hours*3600+1e-6,step do
        local h=sec/3600
        local tick={h=h,btc=price,asc=asc,k=k,online=((sec-1)%86400)<online*3600}
        for _,span in ipairs(spans) do
            if h>(span.from or 0) and h<=(span.to or hours) then
                if span.price~=nil then tick.btc=pos(span.price); tick.k=M.market(tick.btc,nil) end
                if span.asc~=nil then tick.asc=pos(span.asc) end
                if span.k~=nil then tick.k=num(span.k,.001,2.4) end
                if span.online~=nil then tick.online=span.online end
                tick.power=span.power; tick.active=span.active
            end
        end
        plan.ticks[#plan.ticks+1]=tick
    end
    return plan
end
function M.card(c,coin,row,p,h,plan)
    if not stream(c,coin) then return end
    local opt=plan.options
    local held=num(c[coin],0,1e7)
    local base=M.base(c,coin,p)
    local custom=type(h.slots)=='table' and h.slots[c.key] or nil
    if type(custom)~='table' then custom={} end
    local architect=h.architect
    if opt.architect~=nil then architect=opt.architect end
    local cap=num(c[coin..'Cap'],.000001,1e7)
    local capSource='диалог'
    if not cap then
        cap=num(custom[coin..'Cap'],.000001,1e7) or num(h[c.kind..coin],.000001,1e7)
        capSource='вручную'
    end
    local assumed=false
    if not cap and c.kind=='GPU' and coin=='btc' then
        cap,capSource,assumed=gpuLimit(c,h,p,architect,h.stack or opt.stack)
    end
    if cap and held and held>cap+1e-8 then
        if c.kind=='GPU' and capSource~='диалог' and capSource~='вручную' and held<=36 then
            cap=held<=24 and 24 or 36;capSource='оценка по остатку';assumed=true
        else cap=nil;capSource='лимит меньше запаса' end
    end
    local speed=num(row.speed,0.01,10) or num(h.speed,.01,10) or num(p.fallback,.01,10) or 1
    local drain=num(custom.drain,.0001,100) or num(h.drain,.0001,100) or .462
    if architect and not custom.drain then drain=drain*.8 end
    local cooling=num(c.cooling,0,100)
    local power=h.power~=false and h.balance~=0
    local daily=num(h.electric) or num(row.dailyBill) or num(p.defaultElectric)
    local powerHours=num(h.balance) and pos(daily) and h.balance/daily*24 or nil
    local z={used=0,confidence='estimate',unit=coin:upper(),at=plan.now,coin=coin,held=held,cap=cap,capSource=capSource,assumed=assumed,base=base,speed=speed,drain=drain,
        powerHours=powerHours,coolHours=cooling and cooling/drain,service=cooling and math.max(0,cooling-(p.threshold or 50))/drain,
        potential=base and base*speed,active=c.active,manual=custom.drain~=nil}
    -- Daily production is independent of collection schedules. Preserve the
    -- real balance/cap in the return value, but do not constrain accrual by them.
    local productive=opt.ignoreStorage==true
    if productive then cap=math.huge end
    if not power then z.reason='Нет питания'
    elseif c.active==false then z.reason='На паузе'
    elseif cooling==0 then z.reason='Нет жидкости'
    elseif held and cap and held>=cap then z.reason='Заполнено';z.fill=0
    elseif c.active==nil or not cooling then z.reason='Статус неизвестен'
    elseif not held then z.reason='Нет запаса'
    elseif not cap then z.reason='Неизвестен лимит'
    elseif not base then z.reason='Нет ставки'
    elseif coin=='btc' and not plan.k then z.reason='Нужен курс BTC'
    else z.reason='Работает' end
    local stopped=not power or c.active==false or cooling==0 or z.fill==0
    if not stopped and (c.active==nil or not cooling or not held or not cap or not base) then return z end
    if not base or not held or not cap or not cooling then
        if stopped then z.gain=0;z.gross=0 end
        return z
    end
    local observation=row.measure
    local useMeasured=observation and c.kind=='GPU' and coin=='btc' and plan.k and plan.method~='scenario'
        and observation.price==plan.price and observation.at<=plan.now and plan.now-observation.at<=1800
        and not opt.ignoreMeasured and opt.architect==nil and opt.stack==nil and not opt.price and row.signature==configSignature(row,p,h)
        and not row.partial and not row.conflict and not c.simulated
    local amount,gain,gross,loss=held,0,0,0
    local priced,known,lossKnown=true,true,true
    local interval=num(opt.collect,1/60,744)
    local nextCollect=interval
    local campaign=num(h.promo,.01,10)
    local discount=num(h.extra,.01,10) or 1
    local step=plan.step/3600
    for i,t in ipairs(plan.ticks) do
        local mult=coin=='asc' and 1 or t.k
        local bonus=t.online and num(h.onBonus,0,500) or nil
        local kit=architect and num(t.online and h.kitOn or h.kitOff,0,500) or nil
        local bonusFactor=1+((bonus or 0)+(kit or 0))/100
        local action=num(opt.promo,.01,10) or ((campaign and num(h.untilTime) and plan.now+t.h*3600<=h.untilTime) and campaign or 1)
        local rate=mult and base*speed*mult*bonusFactor*action*discount
        if useMeasured and (not campaign or campaign==1) and (h.onBonus or 0)==0 and not architect and t.btc==plan.price and not opt.promo and not opt.spans and not opt.k then
            -- Observation is the combined rate, not a second multiplier.
            rate=base*observation.factor;z.observed=observation.factor
        end
        if i==1 then z.rate=rate;z.bonus=bonusFactor;z.promo=action;z.extra=discount end
        local enabled=(t.active==true or (t.active==nil and c.active==true))
        local powered=(t.power==true or (t.power==nil and power))
        if powerHours and t.h>powerHours+1e-10 then powered=false end
        local running=enabled and powered and cooling>0 and amount<cap-1e-10
        local delta=0
        if running then
            if not rate then known=false
            else
                delta=math.min(cap-amount,rate*step)
                amount=amount+delta; gain=gain+delta
                z.used=z.used+math.min(cooling,drain*step)
                cooling=math.max(0,cooling-drain*step)
                if amount>=cap-1e-10 and not z.fill then z.fill=t.h end
                local price=t[coin]
                if price then
                    gross=gross+delta*price
                    if plan.trace then
                        local hour=math.ceil(t.h-1e-10)
                        plan.trace[hour]=(plan.trace[hour] or 0)+delta*price*(num(c.count,1,10000) or 1)
                    end
                elseif delta>0 then priced=false end
            end
        end
        if rate then loss=loss+math.max(0,rate*step-delta) else lossKnown=false end
        -- Calculator only: assume whole-coin withdrawal and immediate manual restart.
        if nextCollect and t.h+1e-9>=nextCollect then
            amount=amount-math.floor(amount+1e-10)
            repeat nextCollect=nextCollect+interval until nextCollect>t.h+1e-9
        end
    end
    if known and not productive and not z.fill and not interval and z.rate and z.rate>0 and amount<cap and not stopped and #plan.ticks>0 then
        local horizon=plan.ticks[#plan.ticks].h
        local remain=math.ceil((cap-amount)/(z.rate*step)-1e-9)
        local expected=horizon+remain*step
        if remain>0 and cooling>(remain-1)*drain*step+1e-10 and (not powerHours or expected<=powerHours) then
            z.fill=expected;z.extended=true
        end
    end
    if known then z.gain=gain; z.gross=priced and gross or nil;z.endHeld=amount end
    if lossKnown then z.loss=loss end
    if not known then z.confidence='unknown' end
    return z
end
local function empty()
    return {n=0,active=0,low=0,gpu10=0,large10=0,assumed10=0,auto10=0,btc={},asc={},rows={},partial=false}
end
local function merge(dst,z,weight)
    dst.count=(dst.count or 0)+weight
    for _,k in ipairs({'held','gain','gross','loss','potential','rate','cap'}) do
        if z[k]~=nil then dst[k]=(dst[k] or 0)+z[k]*weight else dst[k..'Missing']=true end
    end
end
function M.value(z,k)
    if z and not z[k..'Missing'] then return z[k] end
end
function M.total(t,k)
    local a,b=t.btc,t.asc
    if not t.n or t.n==0 or t.partial or a[k..'Missing'] or b[k..'Missing'] then return nil end
    return (a[k] or 0)+(b[k] or 0)
end
function M.compute(rows,p,now,opt)
    local total=empty()
    local plan=M.plan(p,now,opt)
    total.plan=plan
    for _,row in ipairs(rows or {}) do
        local house=empty()
        local h=(p.houses or {})[tostring(row.id)] or {}
        if type(h)~='table' then h={} end
        house.used=0;house.id=row.id;house.profile=h;house.cards={};house.input=row
        house.partial=row.partial or row.conflict or false
        if house.partial then total.partial=true end
        for _,c in ipairs(row.cards or {}) do
            local weight=num(c.count,1,10000) or 1
            local pair={raw=c}
            local active=false
            for _,coin in ipairs({'btc','asc'}) do
                local z=M.card(c,coin,row,p,h,plan)
                if z then
                    pair[coin]=z
                    if z.observed then house.measured=true end
                    if not z.gross then
                        local why=z.reason=='Работает' and ('Нужен курс '..coin:upper()) or z.reason
                        house.issue=house.issue or why;total.issue=total.issue or why
                    end
                    if c.active and c.cooling and c.cooling>0 and z.reason~='Нет питания' and z.fill~=0 then active=true end
                    for _,q in ipairs({house,total}) do
                        merge(q[coin],z,weight)
                        q.fill=min2(q.fill,z.fill)
                        q.powerHours=min2(q.powerHours,z.powerHours)
                        q.service=min2(q.service,z.service)
                        q.coolHours=min2(q.coolHours,z.coolHours)
                        q.cool=min2(q.cool,c.cooling)
                    end
                end
            end
            pair.active=active
            house.used=house.used+math.max(pair.btc and pair.btc.used or 0,pair.asc and pair.asc.used or 0)*weight
            house.cards[#house.cards+1]=pair
            for _,q in ipairs({house,total}) do
                q.n=q.n+weight
                if c.kind=='GPU' and c.level==10 then
                    q.gpu10=q.gpu10+weight
                    if pair.btc.cap and pair.btc.cap>=24 then q.large10=q.large10+weight end
                    if pair.btc.assumed then q.assumed10=q.assumed10+weight end
                    if pair.btc.capSource=='базовая оценка' then q.auto10=q.auto10+weight end
                end
                if active then q.active=q.active+weight end
                if c.cooling and c.cooling<=(p.threshold or 50) then q.low=q.low+weight end
            end
        end
        local gross=M.total(house,'gross')
        local daily=num(h.electric) or num(row.dailyBill) or num(p.defaultElectric)
        local fluid=num(h.fluid) or num(p.defaultFluid)
        house.electric=daily and daily*plan.hours/24
        -- Only count free coolant entered by the player. A reward chance is not stock.
        local allowance=(num(h.freeBottles,0,10000) or 0)*plan.hours/24
        house.fluid=fluid and fluid*plan.hours/24 or (num(p.bottle) and math.max(0,house.used/50-allowance)*p.bottle)
        if house.electric and house.fluid then
            house.cost=house.electric+house.fluid
            if gross then house.net=gross-house.cost end
            total.cost=(total.cost or 0)+house.cost
        else
            house.costPartial=true;total.costPartial=true
        end
        if house.measured then total.measured=(total.measured or 0)+1 end
        total.rows[#total.rows+1]=house
    end
    local gross=M.total(total,'gross')
    if plan.trace and gross then
        for h=1,math.ceil(plan.hours) do plan.trace[h]=plan.trace[h-1]+(plan.trace[h] or 0) end
    else plan.trace=nil end
    if gross and total.cost and not total.costPartial then total.net=gross-total.cost end
    return total
end
function M.upgrade(i,price,qty,chance,fee)
    if not M.chances[i] or not num(price) or not num(qty,0,1e4) then return end
    local pct=num(chance or M.chances[i],.001,100)
    local fixed=num(fee or M.fee[i])
    if not pct or not fixed then return end
    local attempt=fixed+price*qty
    return attempt,100/pct,attempt*100/pct
end
return M
