-- Only the house list can receive a selection. Card lists are read and dismissed.
-- Phone ownership begins with our own /call, and ends on any unrelated dialog or click.
return function(A,ev)
local P,M,s=A.parse,A.math,A.scan
local function time() return getGameTimer() end
local function idle()
    return not sampIsDialogActive() and not sampIsChatInputActive() and not isPauseMenuActive()
end
local function debugState(reason)
    if A.saved.debug then
        print('[MiningMAX] '..tostring(s.stage)..' / '..reason..' / '..tostring(s.current and s.current.id or '-'))
    end
end
local function fmt(n,dec)
    local f=string.format('%.'..(dec or 5)..'f',n)
    if f:find('%.') then f=f:gsub('0+$',''):gsub('%.$','') end
    return (f:gsub('%.',','))
end
local function money(n)
    local a=string.format('%.0f',math.abs(n)):reverse():gsub('(%d%d%d)','%1 '):reverse():gsub('^ ','')
    return (n<0 and '-$' or '$')..a
end
local function coins(obj,k)
    local parts={}
    for _,coin in ipairs({'btc','asc'}) do
        local v=M.value(obj[coin],k)
        if v then parts[#parts+1]=fmt(v,6)..' '..coin:upper() end
    end
    return table.concat(parts,' + ')
end
local function report(r)
    local t=A.summary()
    local day=A.income()
    local skipped=r.empty+r.basement
    local notes={}
    if skipped>0 then notes[#notes+1]='пропущено '..skipped..' (без подвала '..r.basement..')' end
    if r.unknown>0 then notes[#notes+1]='без ответа '..r.unknown end
    local tail=#notes>0 and '  |  '..table.concat(notes,'  |  ') or ''
    A.say('Ферм '..#r.rows..'  |  Работает '..t.active..' из '..t.n..tail)
    local journal=A.recent()
    if journal.count>0 then
        local pair={}
        if journal.btc>0 then pair[#pair+1]=fmt(journal.btc,8)..' BTC' end
        if journal.asc>0 then pair[#pair+1]=fmt(journal.asc,8)..' ASC' end
        local value=journal.cash and ('  |  По курсам сбора '..money(journal.cash)) or ''
        A.say('Выплаты за 24 ч  {66DFA5}'..table.concat(pair,' + ')..'{FFFFFF}'..value)
    end
    if t.n==0 then
        A.say(t.partial and 'Нет полных данных. Повторите /mstats.' or 'Нет ферм с картами. Прогноз добычи за 24 ч равен нулю.')
        return
    end
    local quote=t.plan.price and money(t.plan.price) or nil
    local ready=coins(t,'held')
    local info={}
    if t.btc.count then
        local suffix=A.p.btc and A.p.btc.source=='manual' and ' (вручную)' or r.cached and ' (из памяти)' or ''
        info[#info+1]=quote and ('BTC '..quote..suffix) or 'Нет курса BTC'
    end
    if ready~='' then info[#info+1]='На полках '..ready end
    if t.gpu10>0 then info[#info+1]='GPU 10 ур. '..t.gpu10 end
    if t.low>0 then info[#info+1]='Мало ОЖ '..t.low end
    if #info>0 then A.say(table.concat(info,'  |  ')) end
    if t.partial then
        local part,n=0,0
        for _,h in ipairs(day.rows) do
            local known=M.total(h,'gross')
            if known then part=part+known;n=n+1 end
        end
        if n>0 then A.say('Прогноз только по проверенным фермам ('..n..') '..day.schedule..'  ~'..money(part)..' за 24 ч до расходов') end
        A.say('{FFC472}Данные неполные. Общий прогноз скрыт. Проверьте раздел «Сигналы» в /mmax.')
        return
    end
    local gross=M.total(day,'gross')
    local gain=coins(day,'gain')
    if gross then
        A.say('Прогноз за 24 ч '..day.schedule..'  {69E4B7}~'..money(gross)..'{FFFFFF} до расходов')
        if gain~='' then A.say('Добыча  '..gain..(day.net and '  |  После расходов ~'..money(day.net) or '')) end
    else
        if gain~='' then A.say('За 24 ч '..day.schedule..', известная часть  '..gain) end
        local known={}
        for _,k in ipairs({'btc','asc'}) do
            local part=M.value(day[k],'gross')
            if part and part>0 then known[#known+1]=k:upper()..' ~'..money(part) end
        end
        A.say((#known>0 and 'До расходов  '..table.concat(known,' + ')..'  |  ' or '')..'Нет полной суммы. '..(day.issue or 'Проверьте параметры')..'  /mmax')
    end
    local without=M.total(t,'gross')
    if without and (not gross or math.abs(gross-without)>.5) then
        local m=t.fill and math.floor(t.fill*60+.5)
        local limit=m and (m==0 and 'Есть полные полки' or string.format('Первый лимит через %d ч %02d мин',math.floor(m/60),m%60))
        A.say('Без сбора за 24 ч  ~'..money(without)..' до расходов'..(limit and '  |  '..limit or ''))
    end
    local details={}
    if day.measured then details[#details+1]='По замерам '..day.measured..' из '..#r.rows..' ферм'
    elseif t.plan.k then details[#details+1]='Коэф. x'..fmt(t.plan.k,4)..' ('..t.plan.source..')' end
    if t.auto10>0 then details[#details+1]='Лимит 12 BTC принят для '..t.auto10..' GPU 10. Уточнить в /mmax'
    elseif t.gpu10>0 then details[#details+1]='GPU 10 с лимитом от 24 BTC по расчёту '..t.large10 end
    if #details>0 then A.say(table.concat(details,'  |  ')) end
end
local function reset()
    s.stage=nil;s.send=nil;s.current=nil;s.requested=false;s.phone=nil;s.nextAt=nil;s.stopList=nil
    A.busy(false,true)
end
local function finish()
    if s.phone and s.phone.cancelled then reset();return end
    local result={time=os.time(),rows=s.rows,factor=s.factor,price=s.price,empty=s.empty,basement=s.basement,unknown=s.unknown,
        ids=s.ids,phoneWarning=s.phoneWarning,inspected=s.total}
    table.sort(result.rows,function(a,b) return a.id<b.id end)
    s.last=result;s.error=nil
    reset()
    A.snapshot(result)
    report(result)
    if result.phoneWarning then A.say('Проверьте телефон. Сервер не подтвердил закрытие меню.') end
end
local function abort(message)
    debugState('stop')
    A.log('scanError')
    s.error=message
    reset()
    if message then A.say(message) end
end
local function update(stage,timeout)
    s.stage=stage;s.deadline=time()+(timeout or 6500)
end
local function queue(id,button,index,text,stage)
    s.send={id,button,index or 0,text or ''}
    s.nextAt=time()+155
    update(stage)
end
local function closeButton(first,second)
    local function exits(b)
        local x=P.lower(b):match('^%s*(.-)%s*$')
        return x=='закрыть' or x=='выход' or x=='выйти' or x=='закрыть телефон' or x=='close'
    end
    if exits(first) and not exits(second) then return 1 end
    return 0
end
local function mark(id,reason)
    if s.visited[id] then return end
    s.visited[id]=true
    if reason then
        s[reason]=s[reason]+1
        table.insert(s.ids[reason],id)
        debugState(reason)
    end
end
local function recover(delay)
    s.current=nil;s.send=nil
    s.nextAt=time()+(delay or 850)
    update('recoverList')
end
local function unavailable()
    local e=s.current
    if not e then return end
    if e.retry or s.accepted>0 then mark(e.id,'unknown')
    else s.retry[e.id]=true end
    s.current=nil
end
local function houses(id,style,text)
    local entries=P.houseEntries(text,style)
    if #entries==0 then
        if s.stage=='cards' and s.current and not s.send and P.absence(text) then
            mark(s.current.id,P.absence(text));s.current=nil
            queue(id,0,0,'','back');return true
        end
        if #s.rows==0 and s.total==0 and P.absence(text) then
            queue(id,0,0,'','done')
            return true
        end
        abort('Список домов не распознан. Оставил игровое окно открытым.')
        return
    end
    if s.stage=='cards' then
        if s.send then return true end
        unavailable()
    end
    local nextHouse
    for _,e in ipairs(entries) do
        if not s.listed[e.id] then s.total=s.total+1;s.listed[e.id]=true end
        if not s.visited[e.id] then
            if e.skip then mark(e.id,e.skip)
            elseif not nextHouse then nextHouse=e end
        end
    end
    if nextHouse then
        local e=nextHouse
        e.retry=s.retry[e.id]
        local input=(e.retry or s.raw) and e.raw or ''
        if #input>255 then input=P.clean(e.raw:match('^[^\t]*')):sub(1,255) end
        s.current=e
        queue(id,1,e.index,input,'cards')
    else
        for num in pairs(s.listed) do if not s.visited[num] then mark(num,'unknown') end end
        queue(id,0,0,'','done')
    end
    return true
end
local function cards(id,style,title,text)
    local e=s.current
    local actual=P.house(title)
    if not e or s.send or (actual and actual~=e.id) then
        -- A delayed response must never be associated with another farm.
        if e then unavailable() end
        queue(id,0,0,'','back')
        return true
    end
    if e.retry then s.raw=true end
    s.accepted=s.accepted+1
    local speed,conflict=P.speed(title)
    local row={id=e.id,cards={},speed=e.speed or speed,conflict=e.conflict or conflict or
        (e.speed and speed and e.speed~=speed) or not actual,dailyBill=P.dailyBill(text) or e.dailyBill,emptySlots={}}
    local seen,blank,header={},nil,style==5
    for line in text:gmatch('[^\r\n]+') do
        if not header then
            local c=P.card(line)
            local low=P.lower(line)
            if c then
                local key=c.rack and c.slot and (c.rack..'-'..c.slot)
                if key and seen[key] then row.partial=true
                else
                    if key then seen[key]=true end
                    row.cards[#row.cards+1]=c
                end
            elseif P.absence(line) then
                blank=P.absence(line)
                local rack,slot=P.slot(line)
                if rack and slot and rack>=1 and rack<=32 and slot>=1 and slot<=4 then row.emptySlots[(rack-1)*4+slot]=true end
            elseif low:find('полка') or low:find('btc') or low:find('asc') or low:find('asic') or
                low:find('видеокарт') or low:find('асик') or low:find('gpu') then row.partial=true end
        end
        header=false
    end
    if #row.cards==0 then mark(e.id,not row.partial and (blank or P.absence(text)) or 'unknown')
    else
        mark(e.id)
        s.rows[#s.rows+1]=row
        for _,c in ipairs(row.cards) do if c.btc or c.kind=='ASIC' then s.needQuote=true end end
    end
    s.current=nil
    queue(id,0,0,'','back')
    return true
end

-- Some servers return a phone menu after the quote, others send a textdraw selector.
local function phoneMenu(title)
    local x=P.lower(title):match('^%s*(.-)%s*$')
    return x=='телефон' or x=='меню телефона' or x=='мобильный телефон' or x=='сотовый телефон'
        or x=='меню мобильного телефона' or x=='главное меню телефона' or x=='телефонное меню' or x=='смартфон' or x=='меню смартфона' or x=='телефонная книга' or x=='phone'
        or x:find('^телефон%s*[%[#№]') or x:find('^телефон%s*%-') or x:find('^мобильный телефон%s*%(') or x:find('^мобильный телефон%s*%-')
        or x:find('^меню телефона%s*[%(%[]') or x:find('^iphone%s+%d')
end
local function phoneDialog(id,title,b1,b2,text)
    local phone=s.phone
    if not phone then return end
    if phone.user then s.send=nil;finish();return end
    if id==65535 or id==-1 then
        s.send=nil;update('closing',1100);return
    end
    local rate=P.quoteWindow(title,text)
    local x=P.lower(text)
    local denied=(P.lower(title):find('ошиб') or P.lower(title):find('телефон')) and
        (x:find('телефон') or x:find('8828') or x:find('сим%-карт') or x:find('балансе недостаточно'))
    local titleLow=P.lower(title):match('^%s*(.-)%s*$')
    if rate or phoneMenu(title) or denied or titleLow=='курсы валют' or titleLow=='курс валют' then
        if rate and not phone.cancelled then
            local price=P.price(title,text)
            if price then s.price=price;s.factor=P.marketFactor(title,text) end
        end
        if phone.count>=5 then s.phoneWarning=true;finish();return end
        phone.count=phone.count+1
        queue(id,closeButton(b1,b2),0,'','closeQuote')
        return true
    end
    -- Leave unexpected prompts visible, including trade, login and private messages.
    s.send=nil
    finish()
end
local selected=false
function ev.onToggleSelectTextDraw(active)
    selected=active==true or active==1
    local p=s.phone
    if p then
        p.selected=selected
        if not selected then p.tags={} end
    end
end
local function textdraw(id,value)
    local p=s.phone
    if not p or type(value)~='string' then return end
    local x=P.lower(value)
    if x:find('phone',1,true) or x:find('телефон',1,true) or x:find('smartfon',1,true)
        or x:find('8828',1,true) or x:find('телеф.',1,true) then p.tags[id]=true end
end
function ev.onShowTextDraw(id,data)
    if s.phone and data then textdraw(id,data.text) end
end
function ev.onTextDrawSetString(id,str) textdraw(id,str) end
function ev.onTextDrawHide(id) if s.phone then s.phone.tags[id]=nil end end
function ev.onSendClickTextDraw(id)
    local p=s.phone
    if p and not p.sending then p.user=true end
    if id==65535 or id==-1 then selected=false end
end
local function closeSelector()
    local p=s.phone
    if not p or p.user or p.sent or not p.selected or not next(p.tags) or not idle() then return end
    local click=sampSendClickTextdraw or sampSendClickTextDraw
    if click then
        p.sending=true;p.sent=true
        local ok,result=pcall(click,65535)
        p.sending=false
        if not ok or result==false then s.phoneWarning=true end
    end
end
function A.scanStop(allowClose,grace)
    if allowClose and grace and not s.phone and not s.send and
       (s.stage=='cards' or s.stage=='recoverList' or s.stage=='houses') then
        -- A response may be in flight when the user presses Esc.
        s.stopList=true
        update('stopping',1700)
        return
    end
    if allowClose and grace and s.phone and sampIsLocalPlayerSpawned() then
        -- Allow a late quote or a parent menu to arrive after Esc, without publishing an aborted scan.
        s.phone.cancelled=true
        if not s.send then update('closing',1750) end
        return
    end
    if allowClose and s.phone and sampIsLocalPlayerSpawned() and idle() then
        if s.send and s.stage=='closeQuote' then pcall(sampSendDialogResponse,unpack(s.send)) end
        closeSelector()
    elseif allowClose and s.send and idle() then
        pcall(sampSendDialogResponse,s.send[1],0,0,'')
    end
    if not allowClose then selected=false end
    reset()
end
function A.scanDialog(id,style,title,b1,b2,text)
    if s.stopList then
        if id==7238 then
            reset()
            pcall(sampSendDialogResponse,id,0,0,'')
            return true
        elseif s.current and P.cardsTitle(title) and P.house(title)==s.current.id then
            s.current=nil
            update('stopping',1200)
            pcall(sampSendDialogResponse,id,0,0,'')
            return true
        end
        reset()
        return
    end
    if s.phone then return phoneDialog(id,title,b1,b2,text) end
    if id==65535 or id==-1 then return end
    if id==7238 and (s.stage=='houses' or s.stage=='recoverList' or s.stage=='cards' or s.stage=='back' or s.stage=='done') then
        return houses(id,style,text)
    end
    if s.stage=='cards' and s.current then
        if P.cardsTitle(title) then return cards(id,style,title,text) end
        local reason=P.absence(title..' '..text)
        if reason and not s.send then
            mark(s.current.id,reason);s.current=nil
            queue(id,closeButton(b1,b2),0,'','back')
            return true
        end
    end
    abort('Проверка остановлена. Открыто другое игровое окно.')
end
function A.scanMessage(text)
    if s.send then return end
    local low=P.lower(text)
    if low:find('говорит') or low:find('кричит') or low:find('шепчет') or low:find('%[vip%]') or low:find('объявление') then return end
    if s.stage=='cards' and s.current then
        local reason=P.absence(text)
        if reason and (not P.house(text) or P.house(text)==s.current.id) then
            mark(s.current.id,reason)
            recover()
        end
    elseif s.stage=='quote' then
        local x=low
        if (x:find('курс') or x:find('стоимость')) then
            local price=P.price('',text)
            if price then s.price=price;s.factor=P.marketFactor('',text);update('closing',1100) end
        elseif x:find('нет телефона') or x:find('телефон выключен') or x:find('нет сим%-карты') then update('closing',1100) end
    end
end
function A.beginScan()
    s.rows={};s.visited={};s.retry={};s.listed={};s.ids={basement={},empty={},unknown={}}
    s.empty=0;s.basement=0;s.unknown=0;s.total=0;s.accepted=0;s.reopens=0
    s.price=nil;s.factor=nil;s.raw=nil;s.needQuote=nil;s.phoneWarning=nil;s.requested=false
    s.started=time()
    A.busy(true,true)
    update('houses')
    sampSendChat('/flashminer')
end
function A.tickScan()
    local now=time()
    if not s.stage then return end
    if s.stopList then if now>=s.deadline then reset() end;return end
    if now-s.started>600000 or now<s.started then abort('Истекло время проверки домов.');return end
    if s.send then
        if sampIsDialogActive() then abort('Проверка прервана другим диалогом.');return end
        if now>=s.nextAt then
            local args=s.send
            s.send=nil
            local oldStage=s.stage
            if oldStage=='back' then recover(1200)
            elseif oldStage=='done' then update('requestQuote');s.nextAt=now+300
            elseif oldStage=='closeQuote' then update('closing',1100)
            else update('cards',5500) end
            local ok,res=pcall(sampSendDialogResponse,unpack(args))
            if not ok or res==false then
                if s.phone then s.phoneWarning=true;finish() else abort('Сервер не принял ответ на диалог.') end
            end
        end
    elseif s.stage=='closing' then
        if now>=s.deadline-800 or (s.phone and s.phone.cancelled) then closeSelector() end
        if now>=s.deadline then
            if s.phone and s.phone.selected and not s.phone.user then s.phoneWarning=true end
            finish()
        end
    elseif now>=s.deadline then
        debugState('timeout')
        if s.stage=='quote' then update('closing',1100)
        elseif s.stage=='cards' then unavailable();recover(250)
        elseif s.stage=='requestQuote' then finish()
        else abort('Нет ответа на /flashminer. Проверьте флешку и доступ к домам.') end
    elseif s.stage=='recoverList' and now>=s.nextAt and idle() then
        s.reopens=s.reopens+1
        if s.reopens>2*s.total+3 then abort('Список домов не обновляется.');return end
        update('houses')
        sampSendChat('/flashminer')
    elseif s.stage=='requestQuote' and now>=s.nextAt then
        if not s.needQuote or selected then finish()
        elseif idle() then
            s.phone={count=0,tags={}}
            update('quote',7500)
            sampSendChat('/call 8828')
        end
    end
end
A.abortScan=abort
end
