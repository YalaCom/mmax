-- Versioned local storage. All filenames and persistent JSON keys use ASCII.
return function(json)
local S={}
local replace
if jit and jit.os=='Windows' and not rawget(_G,'MININGMAX_QA_MEMORY') then
    pcall(function()
        local ffi=require 'ffi'
        pcall(ffi.cdef,'int __stdcall MoveFileExA(const char*,const char*,unsigned long);')
        local move=ffi.C.MoveFileExA
        replace=function(a,b) return move(a,b,9)~=0 end -- REPLACE_EXISTING | WRITE_THROUGH
    end)
end
local function read(path)
    local f=io.open(path,'rb')
    if not f then return end
    local text=f:read('*a')
    f:close()
    return text
end
local function write(path,data,mode)
    local f=io.open(path,mode or 'wb')
    if not f then return false end
    local ok=f:write(data)
    local flush=f:flush()
    local close=f:close()
    return ok and flush and close and true or false
end
local function decode(text)
    if type(text)~='string' or not text:match('^%s*{') then return end
    local ok,t,pos,err=pcall(json.decode,text)
    if ok and type(t)=='table' and not err and pos and not text:sub(pos):find('%S') then return t end
end
local function encode(t)
    local ok,s=pcall(json.encode,t)
    if ok and decode(s) then return s end
end
function S.load(path)
    local raw=read(path)
    local t=decode(raw)
    if t then return t end
    local backup=decode(read(path..'.bak'))
    if backup then return backup,'backup' end
    if raw or (doesFileExist and doesFileExist(path)) then return {},'damaged' end
    return {},'missing'
end
local function move(a,b)
    if replace then return replace(a,b) end
    -- os.rename refuses overwrite on Windows. Leave the old file untouched if
    -- MoveFileExA is unavailable, rather than deleting the last valid copy.
    return os.rename(a,b)
end
function S.save(path,t)
    local data=encode(t)
    if not data then return false end
    local tmp=path..'.tmp'
    if not write(tmp,data) or read(tmp)~=data then return false end
    local old=read(path)
    if not old and doesFileExist and doesFileExist(path) then return false end
    if old then
        local dest=path..(decode(old) and '.bak' or '.damaged')
        if not read(path..'.original') and (not write(path..'.original',old) or read(path..'.original')~=old) then return false end
        if not write(dest..'.tmp',old) or read(dest..'.tmp')~=old or not move(dest..'.tmp',dest) then return false end
    end
    if not move(tmp,path) then return false end
    return read(path)==data
end
function S.key(name)
    local h=5381
    for i=1,#name do h=(h*33+name:byte(i))%4294967296 end
    return string.format('%08x',h)
end
local D={}
D.__index=D
local function clean(t,depth)
    -- Avoid arbitrary metatables, invalid strings and values in numeric profile keys.
    if type(t)~='table' or depth>9 then return {} end
    local b={}
    for k,v in pairs(t) do
        if type(v)=='table' then b[k]=clean(v,depth+1)
        elseif type(v)=='boolean' or type(v)=='number' and v==v and math.abs(v)<=1e13 then b[k]=v
        elseif type(v)=='string' and #v<256 then b[k]=v end
    end
    return b
end
local function profile(t)
    local r=clean(t,1)
    for _,k in ipairs({'houses','ascRates','gpuRates','asicBtcRates','asicAscRates','points','slots'}) do if type(r[k])~='table' then r[k]={} end end
    for _,k in ipairs({'day','first','minutes','k','online','bottle','grease','kTime','ratesVersion','defaultElectric','defaultFluid','ascUpdated','ratesUpdated'}) do
        if type(r[k])~='number' then r[k]=nil end
    end
    for _,field in ipairs({'lastbtc','lastasc'}) do
        if type(r[field])~='table' or type(r[field].value)~='number' or type(r[field].time)~='number' then r[field]=nil end
    end
    for _,field in ipairs({'ascRates','gpuRates','asicBtcRates','asicAscRates'}) do
        for lv,v in pairs(r[field]) do
            if type(v)~='number' or v<=0 or v>1e4 then r[field][lv]=nil end
        end
    end
    if r.gpu10Cap~=12 and r.gpu10Cap~=24 then r.gpu10Cap=nil end
    if r.cadence~=1 and r.cadence~=3 and r.cadence~=6 and r.cadence~=12 then r.cadence=0 end
    r.day=r.day==5 and 5 or 0
    local points={}
    for _,q in ipairs(r.points) do
        if type(q)=='table' and type(q.k)=='number' and type(q.price)=='number' then points[#points+1]=q end
    end
    r.points=points
    for id,h in pairs(r.houses) do
        if type(h)~='table' then r.houses[id]=nil
        else
            for k,v in pairs(h) do
                local toggle=k=='architect' or k=='power' or k=='stack' or k=='upgraded'
                if k~='slots' and k~='recent' and type(v)~=(toggle and 'boolean' or 'number') then h[k]=nil end
            end
            if type(h.slots)~='table' then h.slots={} end
            for key,slot in pairs(h.slots) do
                if type(slot)~='table' then h.slots[key]=nil
                else
                    for name,v in pairs(slot) do if type(v)~='number' then slot[name]=nil end end
                end
            end
        end
    end
    return r
end
local function valid(e)
    return type(e)=='table' and type(e.kind)=='string' and type(e.id)=='string'
        and type(e.at)=='number' and e.at>0 and e.at<4102444800 and type(e.session)=='string'
        and (e.house==nil or type(e.house)=='number') and (not e.slot or type(e.slot)=='string')
        and (not e.coin or e.coin=='BTC' or e.coin=='ASC')
        and (e.kind~='quote' or type(e.value)=='number' and e.value>0)
        and (not e.value or type(e.value)=='number' and e.value>=0 and e.value<=1e12)
        and (not e.cash or type(e.cash)=='number' and e.cash>=0 and e.cash<=1e16)
        and (e.kind~='payment' or e.value and (e.coin=='BTC' or e.coin=='ASC'))
end
function S.open(root,key,at)
    local path=root..'server-'..key
    local t,status=S.load(path..'.json')
    local d=setmetatable({key=key,path=path,events={},ids={},prev={},p=profile(t),status=status,seq=0,
        session=key..'-'..at..'-'..S.key(tostring({})),revision=1,bad=0},D)
    if t.version and t.version~=1 then d.readonly=true;d.p=profile({}) end
    local f=io.open(path..'.jsonl','rb')
    if f then
        local length=f:seek('end') or 0
        local offset=math.max(0,length-8*1024*1024)
        f:seek('set',offset)
        if offset>0 then f:read('*l'); d.truncated=true end
        for line in f:lines() do
            if line:find('%S') then
                local e=decode(line)
                if valid(e) then
                    if not d.ids[e.id] then
                        d.ids[e.id]=true; d.events[#d.events+1]=e
                        if e.kind=='payment' then d.lastPay=e; d.prev[e.coin]=e end
                    end
                else d.bad=d.bad+1 end
            end
        end
        f:close()
    end
    return d
end
function D:save()
    self.revision=self.revision+1
    if self.readonly then return false end
    self.p.version=1
    local ok=S.save(self.path..'.json',self.p)
    if not ok then self.failed=true end
    return ok
end
function D:house(id)
    local k=tostring(id)
    local h=self.p.houses[k]
    if not h then h={slots={}}; self.p.houses[k]=h end
    return h
end
function D:add(kind,at,data,id)
    if id and self.ids[id] then return false end
    self.seq=self.seq+1
    local e=data or {}
    e.kind=kind;e.at=at;e.session=self.session;e.id=id or (self.session..'-'..self.seq)
    if not valid(e) then self.failed=true;return false end
    local encoded=encode(e)
    if self.readonly or not encoded or not write(self.path..'.jsonl','\n'..encoded..'\n','ab') then self.failed=true end
    self.ids[e.id]=true
    self.events[#self.events+1]=e
    self.revision=self.revision+1
    return true,e
end
function D:payment(coin,v,at,ctx,price)
    local prev=self.prev[coin]
    local token=ctx and ctx.token
    local id=token and (token..'-'..coin) or nil
    if id and self.ids[id] then
        if prev and prev.token==token and prev.value~=v then self:add('review',at,{coin=coin,value=v,house=ctx.house}) end
        return false
    end
    -- A retransmission without a transaction id cannot always be distinguished from
    -- another manual payment. Keep it as an uncounted, visible review event.
    if prev and prev.coin==coin and prev.value==v and math.abs(at-prev.at)<=3
        and (not token or prev.session~=self.session or not prev.token) then
        self:add('review',at,{coin=coin,value=v,house=ctx and ctx.house})
        return false
    end
    local ok,e=self:add('payment',at,{coin=coin,value=v,price=price,cash=price and v*price or nil,
        house=ctx and ctx.house,slot=ctx and ctx.slot,token=token,mode=ctx and ctx.mode or 'manual'},id)
    if ok then self.lastPay=e;self.prev[coin]=e end
    return ok
end
function D:export(list,name)
    local lines={'time_unix,kind,house,slot,coin,amount,price,game_money,source'}
    local safe={}
    local function field(x)
        if type(x)=='number' then return tostring(x) end
        if type(x)=='string' and x:match('^[%w_][%w_%.%-]*$') then return x end
        return ''
    end
    for _,e in ipairs(list) do
        local t={}
        for _,k in ipairs({'at','kind','house','slot','coin','value','price','cash','mode'}) do t[k]=field(e[k]) end
        safe[#safe+1]=t
        lines[#lines+1]=table.concat({t.at,t.kind,t.house,t.slot,t.coin,t.value,t.price,t.cash,t.mode},',')
    end
    local s=encode({version=1,events=safe})
    local prefix=self.path..'-export-'..name
    return s and write(prefix..'.json',s) and write(prefix..'.csv',table.concat(lines,'\r\n'))
end
return S
end
