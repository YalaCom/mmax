-- CP1251 input/output. Never send cleaned strings back to the game.
local P={}
function P.clean(s)
    if type(s)~='string' then return '' end
    return (s:gsub('{%x%x%x%x%x%x%x%x}',''):gsub('{%x%x%x%x%x%x}',''):gsub('\160',' '))
end
function P.lower(s)
    return (P.clean(s):lower():gsub('[\192-\223]',function(c) return string.char(c:byte()+32) end):gsub('\168','\184'))
end
function P.finite(x,min,max)
    return type(x)=='number' and x==x and x> -math.huge and x<math.huge and x>=(min or 0) and x<=(max or 1e15)
end
-- In price dialogs “59.257” means 59 257. Decimal coin fields keep all digits.
function P.number(s,money)
    if type(s)=='number' then return P.finite(s) and s or nil end
    s=P.clean(s):match('^%s*(.-)%s*$')
    if #s==0 or #s>40 or s:find('[^%d%., ]') then return nil end
    local left,tail=s:match('^(.*)[%.,](%d+)$')
    if tail and not (money and #tail==3 and left~='0' and not left:find(' ') and
        (#left<=3 or left:find('[.,]')) and not (s:find('%.') and s:find(','))) then
        local sep=s:sub(#left+1,#left+1)
        if left:find(sep,1,true) or #tail>10 then return nil end
        s=left
    else tail=nil end
    local sep=s:match('[%., ]')
    if sep then
        local first,rest=s:match('^(%d%d?%d?)(.*)$')
        if not first then return nil end
        while #rest>0 do
            if rest:sub(1,1)~=sep or not rest:sub(2,4):match('^%d%d%d$') then return nil end
            rest=rest:sub(5)
        end
        s=s:gsub('[%., ]','')
    end
    if not s:match('^%d+$') then return nil end
    local n=tonumber(s..(tail and '.'..tail or ''))
    if P.finite(n) then return n end
end
local function btcName(s)
    return s:find('%f[%a]btc%f[%A]') or s:find('bitcoin',1,true) or s:find('битко',1,true)
end
local function rateName(s)
    return s:find('курс',1,true) or s:find('стоимость',1,true) or s:find('цена',1,true)
end
function P.quoteWindow(title,text)
    local s,x=P.lower(title),P.lower(text)
    if s:find('перевод') or s:find('вывод') or s:find('подтверд') or s:find('покупк') or s:find('продаж') then return false end
    return (btcName(s) and (rateName(s) or x:find(':cash:') or x:find('%$'))) or
        ((rateName(s) or s:find('обмен') or s:find('валют') or s:find('бирж') or s:find('банк') or s:find('информац') or s:find('справоч') or s:find('экономик') or s:find('8828')) and btcName(x))
        or (btcName(x) and x:find(':cash:') and (x:find('курс') or x:find('bitcoin%s*[:=%-%s]*:cash:')))
end
function P.price(title,text)
    local titleLow=P.lower(title)
    local btcTitle=btcName(titleLow)
    local found
    for line in (P.lower(text)..'\n'..titleLow):gmatch('[^\r\n]+') do
        local tail=line:match('bitcoin(.*)') or line:match('%f[%a]btc%f[%A](.*)') or line:match('битко[ий]н[а-я]*(.*)')
        if not tail and btcTitle and not line:find('asc') and not line:find('евро') and not line:find('eur') and
           (rateName(line) or line:match('^%s*[:$]') or line:find(':cash:')) then tail=line end
        if tail and not (line:find('баланс') or line:find('счёт') or line:find('счет') or line:find('комисси') or
            line:find('кошел') or line:find('у вас') or line:find('продаж') or line:find('покупк')) then
            local token=tail:match(':cash:%s*(%d[%d%. ,]*)') or tail:match('%$%s*(%d[%d%. ,]*)')
                or tail:match('(%d[%d%. ,]*)%s*%$') or tail:match('(%d[%d%. ,]*)%s*:cash:')
                or tail:match('(%d[%d%. ,]*)%s*вирт')
            if not token and not line:find('%%') and not P.marketFactor('',line) then
                token=tail:match('^%s*[:=%-]?%s*(%d[%d%. ,]*)%s*$')
            end
            local n=P.number(token,true)
            if P.finite(n,1e-8,1e10) then
                if found and found~=n then return nil end
                found=n
            end
        end
    end
    return found
end
-- Only amounts with explicit daily and monetary units can stand in for expenses.
-- Do not infer the electricity bill from the balance or a price per unit.
function P.dailyBill(s)
    local found
    for line in P.lower(s):gmatch('[^\r\n|;]+') do
        if (line:find('электр',1,true) or line:find('свет',1,true)) and
           (line:find('за сутки',1,true) or line:find('в сутки',1,true) or line:find('за день',1,true)) and
           not (line:find('баланс',1,true) or line:find('квт',1,true) or line:find('%%')) then
            local raw=line:match('%$%s*([%d%. ,]+)') or line:match(':cash:%s*([%d%. ,]+)') or line:match('([%d%. ,]+)%s*%$')
            local x=P.number(raw,true)
            if P.finite(x,0,1e12) then
                if found and found~=x then return nil end
                found=x
            end
        end
    end
    return found
end
-- Only explicit mining-price labels, never a house multiplier or online bonus.
function P.marketFactor(title,text)
    local value
    for line in P.lower((title or '')..'\n'..(text or '')):gmatch('[^\r\n]+') do
        if not (line:find('дом',1,true) or line:find('онлайн',1,true) or line:find('asc',1,true)) and
           (line:find('защит%S*%s+курс') or line:find('множител%S*%s+курс') or line:find('курсов%S*%s+множ') or
            line:find('коэффициент%s+курс') or line:find('множител%S*%s+добычи%s+btc')) then
            local n=P.number(line:match('[xх]%s*(%d+[%.,]?%d*)') or line:match('[:=]%s*(%d+[%.,]?%d*)%s*$'))
            if P.finite(n,.001,2.4) then
                if value and math.abs(n-value)>1e-6 then return nil end
                value=n
            end
        end
    end
    return value
end
function P.speed(s)
    local val
    for token in P.lower(s):gmatch('%f[%aа-я][xх]%s*(%d+[.,]?%d*)') do
        local n=P.number(token:gsub('[.,]$',''),false)
        if P.finite(n,1,3) then
            if val and val~=n then return nil,true end
            val=n
        end
    end
    return val,false
end
function P.house(text)
    local s=P.lower(text)
    local id=s:match('дом[а-я]*%s*[:%-]?%s*[№#]?%s*(%d+)') or s:match('дом[^%d]-№%s*(%d+)')
        or s:match('дом[^%d]-id%s*[:#]?%s*(%d+)') or s:match('дом[^%d]-#%s*(%d+)')
    if not id and not (s:find('полка',1,true) or s:find('стойка',1,true)) then
        id=s:match('[№#]%s*(%d+)') or s:match('id[^%d]*(%d+)')
    end
    id=tonumber(id)
    if P.finite(id,1,1e9) then return id end
end
function P.slot(s)
    s=P.lower(s)
    return tonumber(s:match('стойка%s*[№#]?%s*(%d+)')),tonumber(s:match('полка%s*[№#]?%s*(%d+)'))
end
function P.cardsTitle(s)
    s=P.lower(s)
    return s:find('выберите видеокарт',1,true) or s:find('выбор видеокарт',1,true)
end
-- Explicit absence, never an equipment status, missing power or an empty slot in an occupied house.
local negative={'нет','без','отсутств[а-я]*','не имеется','не имеете','не имеет','не куп[а-я]*','не приобрет[а-я]*',
    'не постро[а-я]*','не установ[а-я]*','не оборудован[а-я]*','не найден[а-я]*','не создан[а-я]*','не обустро[а-я]*',
    'не предусмотрен[а-я]*','не улучшен[а-я]*','не откры[а-я]*','не добавлен[а-я]*'}
local function absent(s,pattern)
    local part=pattern..'[а-я]*'
    local subject=pattern=='подвал' and 'подвал[а]?' or part
    for _,no in ipairs(negative) do
        if s:find('%f[а-я]'..no..'%s+'..part..'%f[^а-я]') or
            s:find('%f[а-я]'..subject..'%s+'..no..'%f[^а-я]') then return true end
    end
    return s:find(part..'%s+0$') or s:find(part..'%s+0[%s/|]') or s:find('%f[%d]0%s+'..part..'%f[^а-я]') or s:find(part..'%s+пуст[а-я]*%f[^а-я]')
end
function P.absence(text)
    local s=P.lower(text):gsub('ё','е'):gsub('[%[%]%(%)"«»:%-–—=]',' '):gsub('%s+',' ')
    if s:find('нет электр') or s:find('нет свет') or s:find('нет питан') or s:find('нет доступ') or s:find('нет жидкост') or s:find('нет охлажд') then return end
    s=s:gsub('не установлен[а-я]* улучшени[а-я]* ', 'не установлен '):gsub('нет в этом доме ', 'нет ')
        :gsub('майнингов[а-я]* фер','фер'):gsub('не имеет[а-я]* улучшени[а-я]* ', 'не имеет ')
        :gsub('не приобретен[а-я]* улучшени[а-я]* ', 'не приобретен '):gsub('подвал для майнинга','подвал')
    s=s:gsub('ни одн[а-я]* ',''):gsub('нет установлен[а-я]* ','нет '):gsub('нет куплен[а-я]* ','нет ')
        :gsub('нет улучшения ','нет '):gsub('отсутствует улучшение ','отсутствует '):gsub('майнинг фер','майнингфер')
    if s:find('подвал') and (absent(s,'подвал') or s:find('необходим[а-я]*%s+купить подвал') or
        s:find('купите подвал') or s:find('сначала куп[а-я]* подвал') or s:find('сначала постро[а-я]* подвал') or s:find('сначала установ[а-я]* подвал') or s:find('нужно приобрести подвал') or
        s:find('необходим[а-я]* приобрести подвал') or s:find('необходим[а-я]* построить подвал') or
        s:find('нужен подвал') or s:find('требуется подвал') or s:find('необходим подвал')) then return 'basement' end
    if s:find('нет видеокарт для') or s:find('нет видеокарт с ') or s:find('нет работающ') or
       s:find('нет свободн') or s:find('нет активн') or s:find('не подключен[а-я]* к') then return end
    if s:find('полка') and not (s:find('btc') or s:find('asc')) and (s:find('пуст') or s:find('свобод')) then return 'empty' end
    if s:find('нет ни ') then s=s:gsub('нет ни ','нет ') end
    if s:find('нет карт для майнинга') or s:find('нет установленных') and s:find('карт') or
        s:find('видеокарт[а-я]* в [а-я]+ нет') or s:find('майнинг в [а-я]+ отсутств') or s:find('пустая ферма') then return 'empty' end
    for _,subject in ipairs({'майнинг','видеокарт','оборудовани','стойк','стоек','ферм','майнер','асик','ригов'}) do
        if s:find(subject,1,true) and absent(s,subject) then return 'empty' end
    end
end
local function columns(line)
    local out={}
    for col in (P.lower(line)..'\t'):gmatch('([^\t]*)\t') do out[#out+1]=col:match('^%s*(.-)%s*$') end
    return out
end
function P.houseEntries(text,style)
    local entries,seen,header={},{},nil
    local index=style==5 and -1 or 0
    for line in text:gmatch('[^\r\n]+') do
        if index==-1 then header=columns(line) end
        local cells=columns(line)
        local house=P.house(cells[1]) or tonumber(cells[1]:match('^%b[]%s*(%d+)$')) or P.house(line)
        local skip=P.absence(line)
        if header and index>=0 then
            for k,head in ipairs(header) do
                local val=cells[k] or ''
                if not house and (head:find('дом') or head=='id') then house=tonumber(val:match('^(%d+)$')) end
                if val=='нет' or val=='отсутствует' or val=='не установлен' or val=='0' or val:find('^0%s*/%s*%d+$') then
                    if head:find('подвал') then skip='basement'
                    elseif not skip and (head=='майнинг' or head=='ферма' or head=='видеокарты' or head=='видеокарт' or head=='карт' or head=='количество видеокарт' or head=='стоек' or head=='стойки' or head=='оборудование') then skip='empty' end
                end
            end
        end
        if index>=0 and P.finite(house,1,1e9) and not seen[house] then
            local speed,conflict=P.speed(line)
            entries[#entries+1]={id=house,index=index,raw=line,dailyBill=P.dailyBill(line),speed=speed,conflict=conflict,skip=skip}
            seen[house]=true
        end
        index=index+1
    end
    return entries
end
function P.cool(s)
    local low=P.lower(s)
    local q=low:match('охлажд[а-я]*%s*[:=]?%s*([%d%.,%-]+)%s*%%') or low:match('ож%s*[:=]?%s*([%d%.,%-]+)%s*%%')
    if not q then
        for match in low:gmatch('([%d%.,%-]+)%s*%%') do
            if q then return nil end
            q=match
        end
    end
    local n=P.number(q)
    if P.finite(n,0,100) then return n end
end
function P.balance(s,coin)
    s=P.clean(s):upper()
    local before=s:match('^(.-)%f[%a]'..coin..'%f[%A]')
    if not before then return nil end
    local tagged=s:match('%f[%a]'..coin..'%f[%A]%s*[:=]%s*(%d.*)')
    local a,b=before:match('([%-+%d%.,]+)%s*/%s*([%-+%d%.,]+)%s*$')
    if not a then a=before:match('([%-+%d%.,]+)%s*$') end
    if tagged then
        local tail=tagged
        if tail then
            a,b=tail:match('^([%d%.,]+)%s*/%s*([%d%.,]+)')
            if not a then a=tail:match('^([%d%.,]+)') end
        end
    end
    if a and not b then
        local low=P.lower(s)
        b=s:match('%f[%a]'..coin..'%f[%A]%s*/%s*([%d%.,]+)%s*'..coin..'%f[%A]')
            or low:match('лимит%s*[:=]?%s*([%d%.,]+)%s*'..coin:lower()..'%f[%A]')
    end
    local held,cap=P.number(a),P.number(b)
    if not P.finite(held,0,1e7) or (b and not P.finite(cap,1e-8,1e7)) then return nil end
    if cap and held>cap+1e-9 then return nil end
    return held,cap
end
function P.card(line)
    local s=P.clean(line)
    local low=P.lower(s)
    local b,bc=P.balance(s,'BTC')
    local a,ac=P.balance(s,'ASC')
    if not b and not a then return nil end
    if (not b and low:find('%f[%a]btc%f[%A]')) or (not a and low:find('%f[%a]asc%f[%A]')) then return nil end
    local isAsic=low:find('asic',1,true) or low:find('асик',1,true) or (b and a)
    local kind=isAsic and 'ASIC' or b and 'GPU' or 'ASC'
    local lvl=low:match('уровень производительности%s*[:#]?%s*(%d+)') or low:match('(%d+)%s*ур') or low:match('(%d+)%s*lvl') or low:match('lvl%.?%s*[:#]?%s*(%d+)') or low:match('ур%.%s*(%d+)') or low:match('уровень%s*[:#]?%s*(%d+)') or low:match('asic%s*№?%s*(%d+)')
        or low:match('асик%s*№?%s*(%d+)') or low:match('gpu%s*(%d+)') or low:match('[ba][ts]c%s+(%d+)%s*$')
    if not lvl then lvl=low:match('[ba][ts]c%s+(%d+)%s+') end
    lvl=tonumber(lvl)
    if not P.finite(lvl,1,isAsic and 3 or 10) then return nil end
    local paused=low:find('не включ',1,true) or low:find('не актив',1,true) or low:find('неактив',1,true) or low:find('не запущ',1,true) or low:find('пауз',1,true) or low:find('отключ',1,true) or low:find('не работает',1,true) or low:find('останов',1,true) or low:find('выключ',1,true)
    local active
    if paused then active=false elseif low:find('работает',1,true) or low:find('запущен') or low:find('включен') or low:find('включён') or low:find('активн') or low:find('в работе') then active=true end
    local rack,slot=P.slot(s)
    local cool=P.cool(s)
    if not cool and not low:find('%%') then
        local last=low:match('%d+%s*уровень%s+([%d%.,]+)%s*$') or low:match('%d+%s*ур%.%s+([%d%.,]+)%s*$')
            or low:match('%d+%s*уровень%s+([%d%.,]+)%s*\t')
        if last then
            local value=P.number(last)
            if P.finite(value,0,100) then cool=value end
        end
    end
    -- A level is a speed grade. Only a separate storage marker suggests more room.
    local upgraded
    if low:find('хранилище не улучш') or low:find('без улучшения хранилища') or low:find('обычное хранилище') then upgraded=false
    elseif low:find('улучшен[а-я]* хранилищ') or low:find('хранилище%s*:?%s*улучшен') or low:find('увеличен[а-я]* хранилищ')
        or low:find('видеокарта%s*%(%+1%)') or low:find('gpu%s*%(%+1%)') or low:find('video card%s*%(%+1%)') then upgraded=true end
    return {kind=kind,level=lvl,active=active,cooling=cool,rack=rack,slot=slot,upgraded=upgraded,
        btc=b,asc=a,btcCap=bc,ascCap=ac,coin=b and 'BTC' or 'ASC',held=b or a,cap=b and bc or (not b and ac or nil)}
end
function P.withdrawal(text)
    local clean=P.clean(text):gsub('^%s*%[Майнинг%]%s*',''):gsub('^%s*%[Информация%]%s*','')
    local amount,coin=clean:match('^%s*Вы вывели%s+([%d%., ]+)%s+([A-Z]+)%f[^A-Z]')
    if coin~='BTC' and coin~='ASC' then return end
    local x=P.number(amount)
    if P.finite(x,1e-8,1e7) then return coin,x end
end
-- Server confirmed integer withdrawals in 2.0.6. Keep this eligibility threshold.
function P.canCollect(line)
    local s=P.clean(line)
    local btc=P.balance(s,'BTC')
    local asc=P.balance(s,'ASC')
    if btc or asc then return (btc or 0)>=1 or (asc or 0)>=1 end
    if s:match('BTC%s*[:=]') or s:match('ASC%s*[:=]') then
        return (P.number(s:match('BTC%s*[:=]%s*([%d%.,]+)') or s:match('ASC%s*[:=]%s*([%d%.,]+)')) or 0)>=1
    end
    if P.lower(s):find('выв') and not s:find('BTC') and not s:find('ASC') then return (tonumber(s:match('(%d+)%.%d%d%d%d%d%d')) or 0)>0 end
    return false
end
return P
