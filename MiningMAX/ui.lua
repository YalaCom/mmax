-- MiningMAX / Moon ImGui classic / CP1251.
return function(A)
local i,M,P=A.imgui,A.math,A.parse
local U,fonts,tex={},{},{}
local vec=i.ImVec2
local assets=A.dir..'assets\\'
local unpack=unpack or table.unpack
local W,H=1300,756
local v,t,d,p,S,origin,ox,oy,colors,tip
local themeColors={
    {bg='090C15',rail='191C24',panel='181D2B',frame='242A3B',hover='343950',ink='F4F5FA',muted='AFB5C9',accent='B7B8FF',good='62E3BB',warn='FFBF6B',bad='FF8A86',border='343946',shadow='0D1017',mark='6660D9',special='35375A',dim='101522',bar='747AF5',bar2='AFB5FF',track='3A4052',line='B1ADFF',alert='463520',danger='47282E',tag='1C403B',forest='FFFFFF',butterHover='5554C0',segment='44495F'},
    {bg='F1F3F9',rail='E8EBF5',panel='FFFFFF',frame='EEF0F6',hover='EBECFF',ink='191D2D',muted='59647A',accent='5049C5',good='00775C',warn='964F00',bad='B02D3C',border='DEE3ED',shadow='E6E9F1',mark='564FC9',special='D8DCF9',dim='F5F7FB',bar='615ED6',bar2='777CE1',track='E0E5F0',line='6153CF',alert='FFF2DC',danger='FFEBEC',tag='D8F5EA',forest='FFFFFF',butterHover='4941B4',segment='FFFFFF'},
}
for _,theme in ipairs(themeColors) do
    theme.mint='74FFD1';theme.sky='5DDCFF';theme.rose='FF89C8';theme.orbit='313654'
    theme.mist='D6DAF5';theme.night='0E1125'
end
local clock,elapsed=0,0
local function progress(ms,delay)
    if A.saved.still then return 1 end
    return 1-(1-math.min(1,math.max(0,(elapsed-(delay or 0))/ms)))^3
end
local function tween(key,target)
    v.effects=v.effects or {}
    local q=v.effects[key] or {x=target,at=clock}
    local dt=math.max(0,clock-q.at)
    q.x=A.saved.still and target or target+(q.x-target)*math.exp(-dt/65)
    q.at=clock;v.effects[key]=q
    return q.x
end
local palettes={}
local function appearance(n)
    n=n==2 and 2 or 1
    if not palettes[n] then
        local c={}
        for k,h in pairs(themeColors[n]) do
            c[k]=i.ImVec4(tonumber(h:sub(1,2),16)/255,tonumber(h:sub(3,4),16)/255,tonumber(h:sub(5,6),16)/255,1)
        end
        palettes[n]=c
    end
    return palettes[n]
end
local native={
    bg={'WindowBg','ScrollbarBg'},panel={'PopupBg'},frame={'FrameBg','ScrollbarGrab'},
    hover={'FrameBgHovered','FrameBgActive','ScrollbarGrabHovered','ScrollbarGrabActive'},
    ink={'Text'},muted={'TextDisabled'},accent={'CheckMark','TextSelectedBg'},border={'Border'}
}
local function nativeTheme()
    if not (i.Col and i.PushStyleColor and i.PopStyleColor) then return 0 end
    local n=0
    for k,roles in pairs(native) do
        for _,role in ipairs(roles) do
            if i.Col[role]~=nil then i.PushStyleColor(i.Col[role],p[k]);n=n+1 end
        end
    end
    return n
end
local function u(s) return A.u8((tostring(s):gsub('—','-'):gsub('–','-'):gsub('№','#'))) end
local function state()
    if not A.uiState then
        A.uiState={page=1,period=2,coin=1,fields={},pageAt={},order=1,group=1,tab=1,device=1,cat=1,filter=1,range=2,
                   form=1,sub=1,scope=1,mode=1,kind=1,success=1,kit=1,gear=1,files=1}
    end
    return A.uiState
end
local function init()
    if fonts.done then return end
    fonts.done=true
    if not (i.GetIO and i.RebuildFonts and i.PushFont and i.PopFont) then return end
    local ok,err=pcall(function()
        local atlas=i.GetIO().Fonts
        local range=atlas:GetGlyphRangesCyrillic()
        for _,n in ipairs({15,17,19,21,24,29,38,44,54}) do
            local file=assets..(n>=21 and 'Inter-Bold.ttf' or 'Inter-Medium.ttf')
            if doesFileExist(file) then fonts[n]=atlas:AddFontFromFileTTF(file,n,nil,range) end
        end
        i.RebuildFonts()
    end)
    if not ok then fonts={done=true};print('[MiningMAX] Font fallback '..tostring(err)) end
end
i.BeforeDrawFrame=init
local function texture(name)
    if tex[name]==nil then
        tex[name]=false
        local f=assets..name..'.png'
        if i.CreateTextureFromFile and doesFileExist(f) then
            local ok,id=pcall(i.CreateTextureFromFile,f)
            if ok and id and id~=0 then tex[name]=id end
        end
    end
    return tex[name]
end
function U.release()
    for name,id in pairs(tex) do
        if id and i.ReleaseTexture then pcall(i.ReleaseTexture,id) end
        tex[name]=nil
    end
end
local function fmt(n,dec)
    if not P.finite(n,-1e18,1e18) then return '—' end
    local s=string.format('%.'..(dec or 4)..'f',math.abs(n))
    if s:find('%.') then s=s:gsub('0+$',''):gsub('%.$','') end
    local a,b=s:match('^(%d+)(.*)$')
    return (n<0 and '-' or '')..a:reverse():gsub('(%d%d%d)','%1 '):reverse():gsub('^ ','')..b:gsub('%.',',')
end
local function money(n) return type(n)=='number' and ((n<0 and '-$' or '$')..fmt(math.abs(n),0)) or '—' end
local function num(n,unit,dec) return type(n)=='number' and (fmt(n,dec)..unit) or '—' end
local function mult(x) return x and 'x'..fmt(x,6) or '—' end
local function time(n)
    if not n then return '—' end
    local m=math.max(0,math.floor(n*60+.5))
    return m>=1440 and string.format('%d д %02d ч',math.floor(m/1440),math.floor(m/60)%24)
        or string.format('%d ч %02d мин',math.floor(m/60),m%60)
end
local function ts(n,f) return P.finite(n,1,4102444800) and os.date(f or '%d.%m  %H:%M',n) or '—' end
local function px(x) return math.floor(x*S+.5) end
local function pt(x,y) return vec(origin.x+px(x+ox),origin.y+px(y+oy)) end
local function color(k)
    if type(k)~='string' then return k end
    if not colors[k] then colors[k]=i.GetColorU32(p[k]) end
    return colors[k]
end
local function mix(a,b,f)
    local x,y=p[a],p[b]
    return i.GetColorU32(i.ImVec4(x.x+(y.x-x.x)*f,x.y+(y.y-x.y)*f,x.z+(y.z-x.z)*f,1))
end
local function rect(x,y,w,h,c,r)
    if w>0 and h>0 then d:AddRectFilled(pt(x,y),pt(x+w,y+h),color(c),px(r or 0)) end
end
local function stroke(x,y,xx,yy,c,w) d:AddLine(pt(x,y),pt(xx,yy),color(c),math.max(1,(w or 1)*S)) end
local function panel(x,y,w,h,c)
    rect(x,y+2,w,h,'shadow',21)
    rect(x,y,w,h,c or 'panel',21)
end
local function cursor(x,y)
    local xx,yy=px(ox+x),px(oy+y)
    if i.SetCursorPos then i.SetCursorPos(vec(xx,yy))
    else i.SetCursorPosX(xx);i.SetCursorPosY(yy) end
end
local function picture(name,x,y,w,h)
    local id=texture(name)
    if not id then return false end
    if d.AddImage and pcall(function() d:AddImage(id,pt(x,y),pt(x+w,y+h)) end) then return true end
    if i.Image then cursor(x,y);return pcall(i.Image,id,vec(px(w),px(h))) end
    return false
end
local function art(name,x,y,n) return picture(name,x,y,n,n) end
local function icon(name,x,y,n,active)
    local suffix=A.cfg.theme==2 and (active and 'light-active' or 'light') or (active and 'dark-active' or 'dark')
    return art('studio\\'..name..'-'..suffix,x,y,n)
end
local function hover(x,y,w,h)
    if not i.GetMousePos then return false end
    local m,a,b=i.GetMousePos(),pt(x,y),pt(x+w,y+h)
    return m and m.x>=a.x and m.x<b.x and m.y>=a.y and m.y<b.y
end
-- All labels use the current atlas metrics. Crop only as a last resort and expose full value.
local function label(x,y,w,s,c,n,align)
    s=tostring(s or '—')
    n=n or 17
    local str=u(s)
    local size
    while true do
        if fonts[n] then i.PushFont(fonts[n]) end
        size=i.CalcTextSize(str)
        if size.x<=px(w) or n<=15 or not fonts[n] then break end
        i.PopFont()
        n=({[54]=44,[44]=38,[38]=29,[29]=24,[24]=21,[21]=19,[19]=17,[17]=15})[n] or 15
    end
    if size.x>px(w) then
        local lo,hi=0,#s
        while lo<hi do
            local m=math.ceil((lo+hi)/2)
            if i.CalcTextSize(u(s:sub(1,m)..'...')).x<=px(w) then lo=m else hi=m-1 end
        end
        str=u(s:sub(1,lo)..'...');size=i.CalcTextSize(str)
        if hover(x,y-11,w,22) then tip=s end
    end
    local dx=(align=='right' and 1 or align=='center' and .5 or 0)*(w-size.x/S)
    d:AddText(pt(x+dx,y-size.y/(2*S)),color(c or 'ink'),str)
    if fonts[n] then i.PopFont() end
end
local function hit(id,x,y,w,h,hint)
    cursor(x,y)
    local yes=i.InvisibleButton('##'..id,vec(math.max(1,px(w)),math.max(1,px(h))))
    local over=i.IsItemHovered()
    if hint and over then tip=hint end
    return yes,over
end
local function button(id,x,y,w,s,style,h,hint)
    h=h or 36
    local yes,over=false,false
    if style~='off' then yes,over=hit(id,x,y,w,h,hint) end
    local bg=style=='main' and (over and 'butterHover' or 'mark') or style=='bad' and 'danger'
        or over and 'hover' or style=='link' and nil or 'frame'
    if style~='off' then y=y-2*tween('btn'..id,over and 1 or 0) end
    if style~='link' or over then rect(x,y,w,h,bg,11) end
    label(x+6,y+h/2,w-12,s,style=='main' and 'forest' or style=='bad' and 'bad' or style=='link' and 'accent' or style=='off' and 'muted' or 'ink',17,'center')
    return yes
end
local function tabs(id,x,y,w,names,current)
    rect(x,y,w,36,'frame',11)
    local a=(w-6)/#names
    local choice=current
    local sel=x+3+(tween('tab'..id,current)-1)*a
    rect(sel,y+4,a,30,'shadow',9)
    rect(sel,y+3,a,30,'segment',9)
    for j,name in ipairs(names) do
        local xx=x+3+(j-1)*a
        local yes,hot=hit(id..j,xx,y+3,a,30)
        if yes then choice=j end
        if current~=j and hot then rect(xx,y+3,a,30,'hover',9) end
        label(xx+3,y+18,a-6,name,current==j and 'ink' or hot and 'accent' or 'muted',17,'center')
    end
    return choice
end
local function stat(x,y,w,s,val,c,n)
    label(x,y,w,s,'muted',17)
    label(x,y+31,w,val,c or 'ink',n or 24)
end
local function kv(x,y,w,k,val,c,ratio)
    local a=(ratio or .54)*w
    label(x,y,a-5,k,'muted')
    label(x+a,y,w-a,val,c or 'ink',17,'right')
end
local function meter(x,y,w,f,c)
    rect(x,y,w,6,'track',3)
    if f and f>0 then rect(x,y,math.max(3,math.min(1,f)*w),6,c or 'good',3) end
end
local function badge(x,y,w,txt,c)
    local bg=({warn='alert',bad='danger',good='tag'})[c] or 'frame'
    rect(x,y-13,w,26,bg,7);label(x+4,y,w-8,txt,c,15,'center')
end
local function toast(s,c) v.toast=s;v.tone=c or 'good';v.untilAt=os.time()+4 end
local function commit()
    A.persist();A.log('setting');v.results=nil
    if A.db.failed or A.db.readonly then toast('Запись недоступна. Проверьте профиль.','bad')
    else toast('Сохранено') end
end
local function field(id,x,y,w,init)
    local b=v.fields[id]
    if not b then b=i.ImBuffer(64);b.v=init~=nil and tostring(init) or '';v.fields[id]=b end
    cursor(x,y)
    i.PushItemWidth(px(w))
    local changed=i.InputText('##'..id,b)
    i.PopItemWidth()
    if changed then v.results=nil end
    return tostring(b.v),changed
end
local function read(id,init,lo,hi,integer)
    local b=v.fields[id]
    local raw=b and tostring(b.v) or (init~=nil and tostring(init) or '')
    if raw:match('^%s*$') then return nil end
    local z=P.number(raw)
    if not P.finite(z,lo or 0,hi or 1e10) or integer and z%1~=0 then return nil,true end
    return z
end
local function input(id,x,y,w,k,init,lo,hi,integer)
    local fw=math.min(158,math.floor(w*.40))
    field(id,x+w-fw,y-15,fw,init)
    local value,err=read(id,init,lo,hi,integer)
    label(x,y,w-fw-10,k,err and 'bad' or 'ink')
    if err then
        v.invalid=true
        rect(x+w-fw,y+16,fw,2,'bad')
        if hover(x,y-17,w,35) then tip=(integer and 'Целое число' or 'Число')..' от '..fmt(lo or 0,8)..' до '..fmt(hi or 1e10) end
    end
    return value,err
end
local function saveable()
    if v.invalid then toast('Исправьте выделенные поля','bad');return false end
    return true
end
local function pages(id,n,per,x,y,w)
    local count=math.max(1,math.ceil(n/per))
    local k=math.min(count,v.pageAt[id] or 1)
    if button(id..'prev',x+w-164,y,34,'<',k==1 and 'off' or nil,30) and k>1 then k=k-1 end
    if button(id..'next',x+w-34,y,34,'>',k==count and 'off' or nil,30) and k<count then k=k+1 end
    label(x+w-128,y+15,92,k..' / '..count,'muted',17,'center')
    v.pageAt[id]=k
    return (k-1)*per+1,math.min(n,k*per)
end
local function events(days,house,slot,session,archive)
    local cut=A.p.day or 0
    local db=archive or A.db
    local stamp=table.concat({db.key or 'live',days,house or 0,slot or '-',tostring(session),cut,db.revision,A.day(os.time(),cut)},'/')
    v.history=v.history or {}
    if not v.history[stamp] then
        if (v.historyCount or 0)>=10 then v.history={};v.historyCount=0 end
        v.historyCount=(v.historyCount or 0)+1
        v.history[stamp]=A.history(days,house,slot,session,cut,nil,archive)
    end
    return v.history[stamp]
end
local function go(k)
    v.page=k;v.detail=nil;v.edit=nil;v.settings=false;v.entry=false;v.toast=nil;v.confirm=nil
end
local function house(id)
    go(2);v.house=id;v.focusHouse=id;A.scan.selected=id;v.fields.find=nil;v.pageAt.houses=nil
end
local function devices(id)
    go(3);v.cardHouse=id;v.cat=1;v.filter=1;v.pageAt.cards=1;v.card=nil
end
local function ledger(id,slot)
    go(6);v.slot=slot;v.fields.hist=nil;v.hist=id;v.archive=nil;v.files=1;v.group=1;v.pageAt.ledger=1
end
local function getHouse(id)
    for _,r in ipairs(t.rows) do if r.id==id then return r end end
end
local function gross(r) if not t.stale then return M.total(r,'gross') end end
local function factorText(plan)
    return plan.k and ('x'..fmt(plan.k,3)) or 'Нет курса'
end
local function limitText(r)
    if t.stale then return 'Обновите данные' end
    if r.partial then return 'Проверьте снимок' end
    if r.fill then return r.fill==0 and 'Заполнено' or time(r.fill) end
    if r.n==0 then return 'Нет карт' end
    if r.active==0 then return 'Простой' end
    if r.issue then return r.issue end
    if r.powerHours or r.coolHours then return 'Не заполнится' end
    return 'Нужны данные'
end
local function forecastText(r)
    if t.stale then return 'Обновите данные' end
    if r.partial then return 'Неполный снимок' end
    local val=gross(r)
    if val then return money(val) end
    if r.n==0 then return 'Нет карт' end
    if r.btc.count and M.value(r.btc,'gain') then return num(r.btc.gain,' BTC',2) end
    return r.issue or 'Проверьте карты'
end
local function missing()
    if #t.rows~=0 then return false end
    panel(0,0,1060,658)
    art('mining_rack',388,55,284)
    label(0,407,1060,A.snap and (t.partial and 'Не удалось прочитать все дома' or 'В списке нет оборудования') or 'Сначала загрузите фермы','ink',29,'center')
    label(0,450,1060,'Нужна игровая флешка с доступом к домам. Считывание не забирает монеты.','muted',19,'center')
    if button('get',408,497,244,'Загрузить фермы','main',46) then A.scanNow(true) end
    return true
end

-- Charts only consume dated journal entries. No samples are generated at runtime.
local function abbr(z)
    if z>=1e9 then return fmt(z/1e9,1)..' млрд' end
    if z>=1e6 then return fmt(z/1e6,1)..' млн' end
    if z>=10000 then return fmt(z/1000,1)..' тыс' end
    return fmt(z,2)
end
local function plot(x,y,w,h,rows,key,unit,quotes)
    -- Bound DrawList vertices on large journals. Keep both extremes in chronological order.
    if quotes and #rows>240 then
        local reduced={rows[1]}
        for k=1,119 do
            local a=2+math.floor((#rows-2)*(k-1)/119)
            local b=1+math.floor((#rows-2)*k/119)
            local low,high=a,a
            for j=a+1,b do
                if rows[j][key]<rows[low][key] then low=j end
                if rows[j][key]>rows[high][key] then high=j end
            end
            reduced[#reduced+1]=rows[math.min(low,high)]
            if low~=high then reduced[#reduced+1]=rows[math.max(low,high)] end
        end
        reduced[#reduced+1]=rows[#rows];rows=reduced
    end
    local n,hi,lo,count=#rows,0,math.huge,0
    local points={}
    for j,b in ipairs(rows) do
        if b[key] and not (key=='cash' and b.unknown) then
            local z=b[key]
            points[j]=z;hi=math.max(z,hi);lo=math.min(z,lo);count=count+1
        end
    end
    if count==0 then
        local a=math.min(88,h*.55)
        art(quotes and 'coins' or 'history_empty',x+(w-a)/2,y+h*.38-a/2,a)
        label(x,y+h*.77,w,quotes and 'Первый курс появится после проверки' or 'Нет сборов с такими данными','muted',17,'center')
        return
    end
    local base=quotes and lo-math.max(1,(hi-lo)*.15) or 0
    local roof=quotes and hi+math.max(1,(hi-lo)*.15) or math.max(.001,hi*1.08)
    local width=w-68
    local seg=width/math.max(1,n)
    local function Y(z) return y+h-(z-base)*h/(roof-base) end
    for j=0,3 do
        local yy=y+j*h/3
        stroke(x+57,yy,x+w,yy,'border')
        label(x-7,yy,57,abbr(roof-j*(roof-base)/3),'muted',15,'right')
    end
    local pos={}
    local tm=n>0 and rows[1].at or 0
    local dt=n>0 and rows[n].at-tm or 0
    local function X(j)
        if quotes and dt>0 then return x+65+(width-10)*(rows[j].at-tm)/dt end
        return x+61+(j-.5)*seg
    end
    local nearest,dist
    local m=i.GetMousePos and i.GetMousePos()
    local over=m and hover(x+58,y-4,w-56,h+10)
    local bw=math.min(36,seg*.57)
    for j,b in ipairs(rows) do
        local xx=X(j)
        if over then
            local dd=math.abs(m.x-pt(xx,y).x)
            if not dist or dd<dist then dist=dd;nearest=j end
        end
        local z=points[j]
        if z then
            local top=Y(z)
            if quotes then
                if j>1 and points[j-1] then
                    local x0,y0=X(j-1),Y(points[j-1])
                    if d.AddQuadFilled and xx>x0 and n<=500 then
                        for q=0,9 do
                            local a=q/10
                            local btm=y+h
                            d:AddQuadFilled(pt(x0,y0+(btm-y0)*a),pt(xx,top+(btm-top)*a),
                                pt(xx,top+(btm-top)*(a+.1)),pt(x0,y0+(btm-y0)*(a+.1)),mix('panel','bar',.46*(1-a)))
                        end
                    end
                    stroke(x0,y0,xx,top,'good',2.4)
                end
                if n<24 then rect(xx-3,top-3,6,6,'good',3) end
            else
                local len=math.max(2,y+h-top)
                local left=xx-bw/2
                rect(left,top,bw,len,'bar2',math.min(5,len/2))
                local r=math.min(len,5)
                for k=1,16 do
                    local a,b1=top+r+(len-r)*(k-1)/16,top+r+(len-r)*k/16
                    rect(left,a,bw,b1-a,mix('bar2','bar',k/16))
                end
                if j>=3 and points[j-1] and points[j-2] then pos[j]=(points[j-1]+points[j-2]+z)/3 end
            end
        end
    end
    if not quotes then
        for j=3,n do
            if pos[j] and pos[j-1] then stroke(X(j-1),Y(pos[j-1]),X(j),Y(pos[j]),'line',2.7)
            elseif pos[j] and not pos[j+1] then rect(X(j)-3,Y(pos[j])-3,6,6,'line',3) end
        end
    end
    local maxLabels=math.min(n,math.floor(width/62))
    local last=-200
    for k=1,maxLabels do
        local j=math.floor(1+(n-1)*(k-1)/math.max(1,maxLabels-1)+.5)
        local xx=X(j)
        if xx-last>51 then
            label(xx-31,y+h+19,62,ts(rows[j].at,quotes and dt<86400 and '%H:%M' or '%d.%m'),'muted',15,'center')
            last=xx
        end
    end
    if nearest then
        local j=nearest
        local z=points[j]
        stroke(X(j),y,X(j),y+h,'muted',1)
        if z then rect(X(j)-4,Y(z)-4,8,8,'accent',4) end
        tip=ts(rows[j].at,quotes and '%d.%m  %H:%M' or '%d.%m')..'    '..(z and fmt(z,6)..' '..unit or 'Нет данных')
        if pos[j] then tip=tip..'    Среднее за 3 дня  '..fmt(pos[j],4) end
    end
end
local function ring(cx,cy,r,f)
    -- Overlap segments slightly to avoid spokes on D3D9 thick lines.
    local count=96
    local filled=math.floor(math.min(1,f)*count+.5)
    for j=1,count do
        local a,b=(j-1.23)*math.pi*2/count-math.pi*.5,(j+.23)*math.pi*2/count-math.pi*.5
        local c=j>filled and 'track' or mix('accent','good',j/count)
        stroke(cx+r*math.cos(a),cy+r*math.sin(a),cx+r*math.cos(b),cy+r*math.sin(b),c,11)
    end
end
local function status(row)
    if t.stale then return 'Устарело','warn' end
    if row.partial then return 'Проверить','warn' end
    if row.fill==0 then return 'Заполнено','bad' end
    if row.low>0 then return 'Мало ОЖ','warn' end
    if row.active<row.n then return 'Простой','bad' end
    if row.n==0 then return 'Пусто','muted' end
    return 'В работе','good'
end
local function ranked(rows)
    local a={}
    for _,r in ipairs(rows) do a[#a+1]=r end
    local function weight(r)
        return (r.partial and 1000 or 0)+(r.fill==0 and 500 or 0)+r.low*4+(r.n-r.active)*3
    end
    table.sort(a,function(r,b) if weight(r)==weight(b) then return r.id<b.id end return weight(r)>weight(b) end)
    return a
end
-- Daily production and collection scenarios are distinct views of the same model.
local function forecast(hours)
    if t.stale or not A.snap or #t.rows==0 then return nil,{} end
    local stamp=table.concat({A.rev or 0,math.floor(os.time()/15),t.plan.price or '-',t.plan.asc or '-',
        t.plan.k or '-',tostring(t.partial)},'/')
    local c=v.incomeCache
    if not c or c.stamp~=stamp or c.snap~=A.snap then
        c={stamp=stamp,snap=A.snap};v.incomeCache=c
    end
    local key=hours
    if not c[key] then
        local total=M.compute(A.snap.rows,A.p,os.time(),{collect=hours})
        local houses={}
        for _,r in ipairs(total.rows) do houses[r.id]=r end
        c[key]={total=total,houses=houses}
    end
    return c[key].total,c[key].houses
end
local function openCollection(id)
    go(7);v.mode=4;v.collectHouse=id
    v.fields.collectHouse=nil
end
local function coinText(obj,key)
    if not obj then return nil end
    local a,b=M.value(obj.btc,key),M.value(obj.asc,key)
    local left=a~=nil and num(a,' BTC',2)
    local right=b~=nil and num(b,' ASC',2)
    return left and right and (left..'  /  '..right) or left or right
end
local function coinJournal(r)
    if r.count==0 then return 'Нет записей' end
    if (r.asc or 0)>0 then
        local asc=num(r.asc,' ASC',2)
        return (r.btc or 0)>0 and (num(r.btc,' BTC',2)..' / '..asc) or asc
    end
    return num(r.btc,' BTC',2)
end
local function incomeProblem(base,modeled)
    if t.stale then return 'Обновите данные' end
    if base.partial then return 'Неполный снимок' end
    if not modeled or modeled.n==0 then return 'Нет данных по картам' end
    if coinText(modeled,'gain') then return 'Нет полного расчёта в виртах' end
    return modeled.issue or 'Проверьте карты и курс'
end
local function incomeTable(base,modeled)
    if base.partial or t.stale then return incomeProblem(base,modeled) end
    local g=modeled and M.total(modeled,'gross')
    return g and money(g) or (coinText(modeled,'gain') or incomeProblem(base,modeled))
end
local frequencies={0,1,3,6,12}
local function schedulePick(x,y,w)
    local idx=({[1]=2,[3]=3,[6]=4,[12]=5})[A.p.cadence] or 1
    local nextIdx=tabs('pace',x,y,w,{'Вовремя','1 ч','3 ч','6 ч','12 ч'},idx)
    if hover(x,y,w,36) then tip='Только прогноз. Вовремя — освобождать полки до остановки. Для интервалов первый сбор пройдёт через выбранное число часов, снимаются целые монеты.' end
    if nextIdx~=idx then A.p.cadence=frequencies[nextIdx];commit() end
end
local function storagePick(x,y,w)
    local idx=A.p.gpu10Cap==24 and 3 or A.p.gpu10Cap==12 and 2 or 1
    local pick=tabs('gpu10Cap',x,y,w,{'Авто','12 BTC','24 BTC'},idx)
    if hover(x,y,w,36) then tip='Для GPU 10 без данных о хранилище. Авто использует 12 BTC с поправкой на запас. Приоритет у данных игры и настроек конкретной полки или дома.' end
    if pick~=idx then A.p.gpu10Cap=({nil,12,24})[pick];commit() end
end
local function arc(cx,cy,r,f,tone)
    local function point(a)
        return cx+r*math.sin(a*6.283185),cy-r*math.cos(a*6.283185)
    end
    local x,y=point(0)
    local function path(n,c)
        local ax,ay=x,y
        for j=1,math.ceil(n*80) do
            local bx,by=point(math.min(n,j/80))
            stroke(ax-(bx-ax)*.2,ay-(by-ay)*.2,bx+(bx-ax)*.2,by+(by-ay)*.2,c,11)
            ax,ay=bx,by
        end
        if n>0 then
            rect(x-5.5,y-5.5,11,11,c,6)
            rect(ax-5.5,ay-5.5,11,11,c,6)
        end
    end
    path(1,'orbit')
    if f then path(math.min(1,f)*progress(840),tone) end
end
local function sky()
    if not picture('aurora',0,0,1060,232) then rect(0,0,1060,232,'night',23) end
    if not A.saved.still then
        for k=1,26 do
            local phase=(k*.618+clock/(4300+k*90))%1
            local x=411+208*((k*.819)%1)+14*math.sin(phase*6.28)
            local size=math.sin(phase*3.14159)*(k%3+1)
            rect(x,209-187*phase,size,size,'mist',2)
        end
    end
end
local function firstRun()
    sky()
    label(38,52,425,'MININGMAX    /    ARIZONA RP','mist',17)
    label(35,115,542,'Мои фермы','forest',54)
    label(38,180,425,'Доход, запасы и состояние карт','mist',21)
    for k,c in ipairs({'mint','sky','rose'}) do arc(873,116,88-16*(k-1),1,c) end
    icon('cpu',852,95,42,true)
    panel(0,248,1060,151)
    label(30,294,660,'Начни с проверки ферм','ink',29)
    label(30,349,698,'Нужна игровая флешка. Проверка оставит монеты на полках.','muted',19)
    if button('first',779,296,247,'Проверить фермы','main',52) then A.scanNow(true) end
    panel(0,416,643,242)
    panel(659,416,401,242)
    label(28,459,565,'Как часто собираешь монеты?','ink',24)
    schedulePick(28,489,585)
    label(28,565,590,'Интервал меняет только прогноз. «Вовремя» означает,','muted',17)
    label(28,592,590,'что ты освободишь полки до их заполнения.','muted',17)
    label(686,459,348,'Хранилище GPU 10','ink',24)
    storagePick(686,489,347)
    label(686,565,351,'Если игра не укажет лимит,','muted')
    label(686,592,351,'используем выбранное значение.','muted')
end
local function comparison(day)
    local x,y,w,h=24,317,526,88
    local a,b=day.plan.trace,t.plan.trace
    if not (a or b) or t.stale or t.partial then
        rect(x,y-8,625,h+25,'dim',14)
        label(x,y+36,625,incomeProblem(t,day),'warn',21,'center')
        if button('diagnose',x+174,y+51,277,'Открыть сигналы','link') then go(8) end
        return
    end
    local top=math.max(a and a[24] or 0,b and b[24] or 0)
    local function X(hour) return x+w*hour/24 end
    local function Y(val) return y+h-h*val/math.max(top,1) end
    for j=0,3 do
        local yy=y+h*(1-j/3)
        stroke(x,yy,x+w,yy,'border')
        if top>0 or j==0 then label(x+w+7,yy,74,abbr(top*j/3),'muted',15,'right') end
    end
    for hour=0,24,6 do
        local xx=X(hour)
        label(xx-(hour==0 and 0 or 32),y+h+22,64,hour==0 and 'Снимок' or '+'..hour..' ч','muted',15,hour>0 and 'center' or nil)
    end
    local function line(values,tone,lineWidth,shade)
        if not values then return end
        local endAt=24*progress(780)
        local tint=shade and mix('panel',tone,.115)
        local ex,ey=x,y+h
        for k=1,math.ceil(endAt) do
            local q=math.min(endAt,k)
            local xx=X(q)
            local yy=Y(values[k-1]+(values[k]-values[k-1])*(q-k+1))
            if tint and d.AddQuadFilled then
                d:AddQuadFilled(pt(ex,ey),pt(xx,yy),pt(xx,y+h),pt(ex,y+h),tint)
            end
            stroke(ex,ey,xx,yy,tone,lineWidth)
            ex,ey=xx,yy
        end
        rect(ex-7,ey-7,14,14,mix('panel',tone,.3),7)
        rect(ex-4,ey-4,8,8,tone,4)
    end
    line(a,'good',3,true)
    if b and (not a or math.abs(b[24]-a[24])>.01) then line(b,'line',2.4) end
    if hover(x,y-10,w,h+32) then
        local hour=math.max(0,math.min(24,math.floor((i.GetMousePos().x-pt(x,y).x)/S*24/w+.5)))
        local xx=X(hour)
        stroke(xx,y,xx,y+h,'muted',1)
        if a then rect(xx-4,Y(a[hour])-4,8,8,'good',4) end
        if b then rect(xx-4,Y(b[hour])-4,8,8,'line',4) end
        tip='Через '..hour..' ч до расходов\nСо сбором   '..money(a and a[hour])..'\nБез сбора   '..money(b and b[hour])
    end
end
local function breakdown(day)
    local plan=day.plan
    local ref=M.base({kind='GPU',level=10},'btc',A.p)
    local active=day.active
    local labelRate=A.p.gpuRates['10'] and 'Задано вручную' or 'Табличная ставка'
    local bonusNote=day.measured and 'Замер включает все бонусы. Его применяем один раз. Ферм с замером — '..day.measured
        or 'Начисляем каждые '..fmt(plan.step/60)..' мин с учётом дома, питания и ОЖ. Сверить темп можно по двум снимкам.'
    for j,cell in ipairs({
        {'База GPU 10 за час',num(ref,' BTC',6),labelRate},
        {'Коэффициент BTC',factorText(plan),plan.source},
        {'Карт по сценарию',active..' / '..day.n,day.measured and 'Ферм с замером   '..day.measured or 'Курс и бонусы дома'},
        {'Добыча за 24 ч',not t.partial and coinText(day,'gain') or '—','Без текущего запаса'}
    }) do
        local x=24+(j-1)*258
        if j>1 then stroke(x-14,519,x-14,594,'border') end
        label(x,530,235,cell[1],'muted')
        label(x,557,235,cell[2],j==4 and 'good' or 'ink',21)
        label(x,584,235,cell[3],'muted',15)
    end
    stroke(24,602,1035,602,'border')
    label(24,629,750,bonusNote,'muted',15)
    if button('steps',802,611,233,'Разобрать по картам','link') then devices(nil) end
end
local function homeList(day)
    local rows=ranked(t.rows)
    local a,b=1,#rows
    if #rows>3 then a,b=pages('front',#rows,3,830,474,205)
    elseif button('allFarms',870,469,165,'Все фермы  >','link') then go(2) end
    for j=a,b do
        local r=rows[j]
        local w=math.floor(1032/(b-a+1))-9
        local x=18+(w+9)*(j-a)
        local yes,hot=hit('frontFarm'..r.id,x,514,w,131,'Дом #'..r.id..'   /   Без сбора '..incomeTable(r,r)..'   /   До заполнения '..limitText(r))
        local y=517-4*tween('farm'..r.id,hot and 1 or 0)
        rect(x,y,w,124,hot and 'hover' or 'dim',16)
        local _,tone=status(r)
        rect(x+15,y+20,9,9,tone,5)
        label(x+32,y+24,130,'Дом #'..r.id,'ink',17)
        label(x+165,y+24,w-181,r.active..' / '..r.n..' в работе','muted',15,'right')
        label(x+15,y+59,w-30,incomeTable(r,day.byHouse[r.id]),'ink',24)
        local n=math.min(40,#r.cards)
        local step=(w-30)/math.max(1,n)
        for k=1,n do
            local c=r.cards[k]
            local color=not c.active and 'bad' or c.raw.cooling and c.raw.cooling<=A.saved.warningAt and 'warn' or 'good'
            local h=5+16*progress(360,k*12)
            rect(x+15+step*(k-1),y+105-h,step-3,h,color,3)
            if hover(x+15+step*(k-1),y+78,step,32) then
                tip='Карта '..k..'    '..c.raw.kind..' '..c.raw.level..'   /   ОЖ '..num(c.raw.cooling,'%',1)
            end
        end
        if yes then devices(r.id) end
    end
end
local function home()
    if not A.snap then return firstRun() end
    if missing() then return end
    local day=A.income()
    local high,low=M.total(day,'gross'),M.total(t,'gross')
    local journal=A.recent()
    sky()
    label(32,38,413,'ПРОГНОЗ   /   24 ЧАСА ДО РАСХОДОВ','mist',15)
    label(29,91,460,high and money(high) or incomeProblem(t,day),'forest',high and 54 or 21)
    label(33,143,412,not day.partial and coinText(day,'gain') or '—','mint',21)
    label(33,193,393,'Без сбора   '..money(low),'mist',19)
    local held,cap=M.value(t.btc,'held'),M.value(t.btc,'cap')
    local used=held and cap and cap>0 and held/cap or nil
    for j,row in ipairs({{'Работают',t.active..' / '..t.n,t.active/t.n,'mint','allHardware'},
        {'Запас BTC',num(used and used*100,'%',1),used,'sky','quickFull'},
        {'Мин. ОЖ',num(t.cool,'%',1),t.cool and t.cool/100,'rose','coolMin'}}) do
        local y=53+(j-1)*63
        local yes,hot=hit(row[5],831,y-26,214,55)
        arc(733,116,88-(j-1)*16+(hot and 2 or 0),row[3],row[4])
        rect(840,y-13,8,8,row[4],4)
        label(860,y-9,173,row[1],'mist',15)
        label(860,y+16,175,row[2],row[4],21)
        if yes then
            if j==2 and t.fill~=0 then go(2);v.order=3;v.fields.find=nil;v.pageAt.houses=1
            else devices(nil);v.filter=({1,5,3})[j] end
        end
    end
    icon('cpu',712,95,42,true)
    panel(0,245,658,202)
    panel(671,245,389,202)
    schedulePick(216,260,421)
    label(23,278,189,'Режим сбора','ink',19)
    comparison(day)
    if hit('only10',684,253,355,39,'Открыть GPU 10') then devices(nil);v.cat=5 end
    label(693,275,138,'GPU 10    '..t.gpu10,'ink',19)
    label(833,275,205,'От 24 BTC    '..t.large10,'muted',17,'right')
    label(693,309,342,t.auto10>0 and 'Оценка 12 BTC для '..t.auto10..' GPU 10' or 'Если лимит GPU 10 не виден',t.auto10>0 and 'warn' or 'muted',15)
    storagePick(692,327,346)
    if hit('quickRate',686,368,355,37,'Курс и замеры') then go(4) end
    kv(694,388,341,'Курс BTC',money(t.plan.price),'accent')
    kv(694,420,341,'До заполнения',limitText(t),t.fill and t.fill<1 and 'warn' or 'ink')
    panel(0,460,1060,198)
    v.front=tabs('frontTab',18,470,410,{'По домам','Как считается','Выплаты'},v.front or 1)
    if v.front==1 then
        if day.net then label(439,488,380,'После расходов   '..money(day.net),day.net>=0 and 'good' or 'bad',17,'center')
        elseif button('expenses',457,470,330,'Указать расходы','link') then go(9);v.sub=5 end
        homeList(day)
    elseif v.front==2 then
        if button('scenario',799,470,236,'Сценарии сбора  >','link') then openCollection(nil) end
        breakdown(day)
    else
        if button('toLog',819,470,216,'Открыть журнал  >','link') then ledger(nil) end
        stat(26,546,245,'Сбор за 24 ч',coinJournal(journal),'good',24)
        stat(285,546,239,'По курсам при сборе',money(journal.cash),'ink')
        stat(544,546,243,'На полках',not t.partial and coinText(t,'held') or '—','ink')
        stat(803,546,230,'Прогноз после затрат',money(day.net),'accent')
        label(25,622,1006,journal.unpriced and 'У части выплат нет курса на момент сбора.' or 'Журнал учитывает подтверждённые выплаты. В прогноз входит только новая добыча.','muted')
    end
end
local function fields(prefix,obj,defs,x,y,w,step)
    local updates={}
    for j,f in ipairs(defs) do
        updates[f[1]]=input(prefix..f[1],x,y+(j-1)*step,w,f[2],obj[f[1]],f[3],f[4],f[5])
    end
    return function()
        for _,f in ipairs(defs) do obj[f[1]]=updates[f[1]] end
    end
end
local function reset(prefix)
    for k in pairs(v.fields) do if k:sub(1,#prefix)==prefix then v.fields[k]=nil end end
end
local function editFarm(r)
    panel(0,0,1060,658)
    local h=A.db:house(r.id)
    label(26,39,592,'Условия дома #'..r.id,'ink',29)
    if button('back',858,20,174,'Назад к фермам') then v.edit=nil;return end
    local prefix='farm'..r.id..'_'
    local tab=tabs('params',24,83,1012,{'Питание и расходы','Множители','Лимиты и охлаждение'},v.form)
    v.form=tab
    local defs,desc,asset
    if tab==1 then
        local init=h.power==nil and 1 or h.power and 2 or 3
        local mode=tabs('power',26,154,520,{'Неизвестно','Питание есть','Отключено'},init)
        if mode~=init then h.power=({[2]=true,[3]=false})[mode];commit() end
        defs={{'balance','Баланс электричества, $'},{'electric','Свет за сутки, $'},{'fluid','Жидкость за сутки, $'},{'freeBottles','Бесплатные бутылки в сутки',0,10000,true}}
        desc={'Бесплатную жидкость от Zeekr 9X','или из других источников учитываем','по цене бутылки. Оставьте суточную','сумму за жидкость пустой.'}
        asset='coins'
    elseif tab==2 then
        defs={{'speed','Множитель дома',.01,10},{'extra','Личный множитель',.01,10},{'onBonus','Бонус онлайн, %',0,500},
        {'kitOn','Набор онлайн, %',0,500},{'kitOff','Набор офлайн, %',0,500},{'promo','Множитель акции',.01,10}}
        desc={'Множитель из списка домов в приоритете.','Если он уже включает бонус, оставьте','соответствующее поле пустым.','Набор включается в разделе лимитов.'}
        asset='architect'
    else
        local names={'Набор Архитектора','Лимит +50%','GPU 24 BTC'}
        for j,k in ipairs({'architect','stack','upgraded'}) do
            if button('hToggle'..j,26+(j-1)*185,148,177,names[j]..(h[k] and ' / да' or ' / нет'),h[k] and 'main') then h[k]=not h[k];commit() end
        end
        defs={{'drain','Расход охлаждения, п.п./ч',.0001,100},{'GPUbtc','Лимит GPU в BTC',.000001,1e7},
            {'ASCasc','Лимит ASC',.000001,1e7},{'ASICbtc','Лимит ASIC в BTC',.000001,1e7},{'ASICasc','Лимит ASIC в ASC',.000001,1e7}}
        asset='coolant'
        desc={'Приоритет у лимита из игрового окна.','Затем учитываются настройки полки,','условия дома и базовое допущение.','Увеличение на 50% требует набора.'}
    end
    local save=fields(prefix,h,defs,26,tab==2 and 165 or 228,543,51)
    local span
    if tab==2 then
        span=input(prefix..'hours',26,471,543,'Осталось часов акции',h.untilTime and fmt(math.max(0,(h.untilTime-os.time())/3600),3) or nil,0,8760)
    end
    panel(603,145,427,401,'dim')
    art(asset,713,164,203)
    for j,s in ipairs(desc) do label(626,361+j*32,385,s,'muted',19,'center') end
    label(26,552,552,'Переключатели сохраняются сразу. Для чисел нажмите «Сохранить».','muted')
    if button('saveHouse',26,587,544,'Сохранить раздел','main',44) and saveable() then
        if tab==2 and read(prefix..'promo') and not (span and span>0) then
            toast('Укажите, сколько часов осталось до конца акции','warn');return
        end
        save();h.updated=os.time()
        if tab==2 then h.untilTime=span and os.time()+math.floor(span*3600) or nil end
        commit();reset(prefix)
    end
end
local function farms()
    if missing() then return end
    local active=getHouse(v.edit)
    if active then return editFarm(active) end
    panel(0,0,678,658)
    panel(694,0,366,658)
    local day=A.income()
    local modeled=not t.stale and day.byHouse or {}
    label(22,39,310,'Фермы   /   '..#t.rows,'ink',29)
    label(348,39,129,'Номер дома','muted',17,'right')
    local q,changed=field('find',489,23,163)
    if changed then v.pageAt.houses=1;v.focusHouse=nil end
    local o=tabs('sort',22,81,634,{'Номер','Доход','Лимит','Охлаждение','Карт','Статус'},v.order)
    if v.order~=o then v.pageAt.houses=1;v.order=o end
    local list={}
    for _,r in ipairs(t.rows) do if tostring(r.id):find(q,1,true) then list[#list+1]=r end end
    local function key(r) local m=modeled[r.id];return ({r.id,-(m and M.total(m,'gross') or -1e15),r.fill or 1e15,r.cool or 1e15,-r.n,r.active-r.n})[v.order] end
    table.sort(list,function(a,b) if key(a)==key(b) then return a.id<b.id end return key(a)<key(b) end)
    if v.focusHouse then
        for j,r in ipairs(list) do if r.id==v.focusHouse then v.pageAt.houses=math.ceil(j/9);break end end
        v.focusHouse=nil
    end
    local a,b=pages('houses',#list,9,22,607,630)
    local cur=list[a]
    for j=a,b do if list[j].id==v.house then cur=list[j] end end
    for j,item in ipairs({{22,90,'Дом'},{121,85,'Активны'},{215,158,'Прогноз / 24 ч'},{383,110,'Мин. ОЖ'},{500,155,'До лимита'}}) do
        label(item[1],149,item[2],item[3],'muted',15,(j==3 or j==5) and 'right')
    end
    if not cur then label(22,325,630,'Дом не найден','muted',21,'center');return end
    for j=a,b do
        local y,r=191+(j-a)*46,list[j]
        local yes,hot=hit('house'..j,12,y-21,654,42)
        if yes then cur=r;v.house=r.id end
        if r==cur or hot then rect(12,y-21,654,42,r==cur and 'hover' or 'frame',9) end
        label(22,y,95,'#'..r.id,r==cur and 'accent' or 'ink',19)
        label(121,y,85,r.active..' / '..r.n)
        label(215,y,153,incomeTable(r,modeled[r.id]),'accent',17,'right')
        label(383,y,103,num(r.cool,'%',1),r.low>0 and 'warn' or 'ink')
        label(500,y,155,limitText(r),'ink',17,'right')
    end
    label(22,622,475,'За сутки '..day.schedule..' до расходов','muted')
    local r=cur
    local m=not r.partial and modeled[r.id] or nil
    label(718,39,193,'Дом #'..r.id,'ink',24)
    badge(925,39,111,status(r))
    local g=m and M.total(m,'gross')
    label(718,94,320,'Доход за сутки','muted',19)
    label(717,137,319,g and money(g) or incomeProblem(r,m),'accent',g and 38 or 19)
    label(719,181,318,coinText(m,'gain') or 'Добыча: нет данных','ink',21)
    label(719,216,318,'Без сбора за 24 ч   '..money(gross(r)),'muted',15)
    stroke(718,239,1036,239,'border')
    local h=r.profile
    local k=r.input.speed or h.speed or A.utils.defaultHouseSpeed()
    local x=718
    local net=m and m.net
    if net then
        kv(x,267,318,'После расходов',money(net),net<0 and 'bad' or 'good',.47)
        if hover(x,253,318,27) then tip='Свет: '..money(m.electric)..' / жидкость: '..money(m.fluid)..' / без комиссии банка' end
    elseif g then
        if button('costs',x,251,318,'Указать расходы','link',30) then v.edit=r.id;v.form=1 end
    else kv(x,267,318,'После расходов','—','muted') end
    if button('houseSchedule',x,299,318,'Сценарии сбора этого дома  >','link',31) then openCollection(r.id) end
    kv(x,350,318,'На полках',coinText(r,'held') or '—','ink',.31)
    kv(x,384,318,'Сбор сегодня',coinJournal(events(1,r.id)),'good',.50)
    kv(x,418,318,'До порога ОЖ',not t.stale and time(r.service) or '—')
    kv(x,455,318,'Множитель дома',r.input.conflict and 'Конфликт' or mult(k),'accent',.59)
    if hover(x,438,318,32) then tip=r.input.speed and 'Из списка домов' or h.speed and 'Задан вручную в условиях дома' or 'Общая настройка по умолчанию' end
    if button('cards',x,493,318,'Открыть оборудование','main',42) then devices(r.id) end
    if button('edit',x,546,318,'Параметры дома',nil,39) then v.edit=r.id;v.form=1 end
    if button('history',x,596,318,'История дома','link') then ledger(r.id) end
end
local artName={GPU='gpu',ASIC='asic',ASC='asc_gpu'}
local function place(c,idx)
    if c.rack and c.slot and not c.inferred then return 'Стойка '..c.rack..' / полка '..c.slot end
    if c.slot and not c.inferred then return 'Полка '..c.slot end
    return 'Позиция '..idx
end
local function cardStatus(a)
    local z=a.btc or a.asc
    local c=a.raw
    if not z then return 'Нет данных','muted' end
    if c.active==false then return 'Пауза','bad' end
    if z.reason=='Нет питания' then return z.reason,'bad' end
    if c.cooling==0 then return 'Нет ОЖ','bad' end
    if z.fill==0 or a.asc and a.asc.fill==0 then return 'Заполнено','warn' end
    if c.cooling and c.cooling<=A.saved.warningAt then return 'Мало ОЖ','warn' end
    if c.active==nil or not c.cooling then return 'Неизвестно','muted' end
    return 'В работе','good'
end
local function cardDetail(r,a,j)
    local c=a.raw
    panel(0,0,1060,658)
    label(25,41,514,'Дом #'..r.id..'   /   '..place(c,j)..'   /   '..c.kind..' '..c.level,'ink',24)
    if button('back',852,20,182,'Назад к картам') then v.detail=nil;return end
    local code=a.btc and 'btc' or 'asc'
    if a.btc and a.asc then v.stream=tabs('stream',23,77,484,{'BTC','ASC'},v.stream or 1);code=v.stream==1 and 'btc' or 'asc'
    else label(24,93,482,'Расчёт '..code:upper(),'accent',21) end
    local current=A.income()
    local z=a[code]
    if not z then return end
    local dz=current.byHouse[r.id].cards[j][code]
    if not t.stale and not r.partial then
        label(548,41,288,'За сутки  '..money(dz.gross),'good',19,'right')
        if hover(548,21,288,40) then tip='Стоимость новой добычи '..code:upper()..' '..current.schedule..' до расходов' end
    end
    local lines={
        {'Статус расчёта',z.reason},{'Запас на полке',fmt(z.held,6)},{'Лимит',fmt(z.cap)..' / '..z.capSource},
        {'База за час',fmt(z.base,6)},{'Множитель дома',r.input.conflict and 'Конфликт' or mult(z.speed)},
        {z.observed and 'Все бонусы по замеру' or t.plan.method~='game' and 'Курс, оценка' or 'Курсовой множитель',z.observed and mult(z.observed) or code=='btc' and factorText(t.plan) or 'Не применяется'},
        {'Онлайн и набор',z.observed and 'Уже учтены' or mult(z.bonus)},{'Акция / личный',z.observed and 'Уже учтены' or mult(z.promo)..' / '..mult(z.extra)},
        {'Темп без простоев / ч',not t.stale and not r.partial and fmt(z.rate,6) or '—'},
        {'За 24 ч со сбором',not t.stale and not r.partial and fmt(dz.gain,6) or '—'},
        {'За 24 ч без сбора',not t.stale and not r.partial and fmt(z.gain,6) or '—'},
        {'До заполнения',not t.stale and not r.partial and time(z.fill) or '—'}}
    for k,l in ipairs(lines) do kv(25,113+k*35,480,l[1],l[2],k==10 and 'accent' or 'ink',.45) end
    if hover(23,446,481,33) then tip='Прогноз '..current.schedule end
    local old=not c.inferred and c.previous
    if old and old[code] and z.held then
        local diff,dt=z.held-old[code],A.snap.time-old.at
        kv(25,568,480,'Изменение за '..time(dt/3600),fmt(diff,6),'good')
        local ticks=dt/t.plan.step
        if code=='btc' and diff>0 and z.base and z.cap and z.held<z.cap and old.active and c.active and
           not t.stale and not r.partial and old.price and old.price==A.snap.price and old.speed==r.input.speed and
           ticks>=.95 and math.abs(ticks-math.floor(ticks+.5))<=.05 then
            local factor=diff*3600/(math.floor(ticks+.5)*t.plan.step*z.base)
            kv(25,601,480,'Все бонусы за интервал, оценка',mult(factor),'accent',.69)
            if hover(25,582,480,36) then tip='Включает дом, курс и другие бонусы. Для калибровки курса отдельно не подходит.' end
        elseif dt>0 and z.rate and not t.stale and not r.partial then
            kv(25,601,480,'Отклонение от темпа',fmt(diff-z.rate*dt/3600,6))
        end
        label(25,632,480,'Разница снимков может включать сбор.','muted',15)
    else label(25,592,480,'Для сравнения нужен второй снимок той же полки.','muted') end
    panel(529,79,506,552,'dim')
    art(artName[c.kind],550,93,118)
    stat(689,129,310,'Остаток охлаждения',num(c.cooling,'%',2),c.cooling and c.cooling<=A.saved.warningAt and 'warn' or 'good',29)
    meter(689,195,302,c.cooling and c.cooling/100,c.cooling and c.cooling<=A.saved.warningAt and 'warn' or 'good')
    kv(553,237,456,'До порога / до нуля',time(z.service)..' / '..time(z.coolHours),'ink',.43)
    kv(553,269,456,'До отключения питания',time(z.powerHours))
    kv(553,301,456,'Расход за час / замер, п.п.',fmt(z.drain,4)..' / '..fmt(c.measuredDrain,4),'ink',.54)
    local bottles=c.cooling and z.drain and math.max(0,math.ceil((24*z.drain-c.cooling)/50))
    kv(553,330,456,'Доливки по 50 п.п. за сутки',bottles and not t.stale and (fmt(bottles)..' шт. / '..money(A.p.bottle and A.p.bottle*bottles)) or '—','ink',.53)
    local slots=A.db:house(r.id).slots
    local data=slots[c.key] or {}
    local fn=fields('slot'..r.id..'_'..c.key,data,{{'btcCap','Лимит BTC',.000001,1e7},{'ascCap','Лимит ASC',.000001,1e7},{'drain','Расход, п.п./ч',.0001,100}},553,375,456,43)
    label(553,506,456,c.inferred and 'Позиция определена по порядку в списке.' or 'Лимит из игры имеет приоритет над введённым.','muted')
    if button('saveCard',553,551,218,'Сохранить','main',44) and saveable() then fn();slots[c.key]=data;commit() end
    if button('slotLog',783,551,225,'История полки',nil,44) then ledger(r.id,c.key) end
end
local function cards()
    if missing() then return end
    if v.detail then
        local r=getHouse(v.detail.h)
        if r then for j,a in ipairs(r.cards) do if a.raw.key==v.detail.key then return cardDetail(r,a,j) end end end
        v.detail=nil
    end
    panel(0,0,1060,658)
    local r=getHouse(v.cardHouse)
    label(22,42,340,r and 'Дом #'..r.id or 'Все устройства','ink',29)
    if r and button('all',335,23,167,'Все дома','link') then v.cardHouse=nil;r=nil;v.pageAt.cards=1 end
    local cat=tabs('device',524,23,512,{'Все','GPU','ASIC','ASC','GPU 10'},v.cat)
    local fil=tabs('state',22,89,676,{'Все состояния','В работе','Мало ОЖ','Простой','Заполнено'},v.filter)
    if cat~=v.cat or fil~=v.filter then v.pageAt.cards=1 end
    v.cat=cat;v.filter=fil
    local list={}
    for _,h in ipairs(t.rows) do if not r or h==r then
        for j,a in ipairs(h.cards) do
            local c,z=a.raw,a.btc or a.asc
            local ok,tone=cardStatus(a)
            if (cat==1 or c.kind==({'','GPU','ASIC','ASC'})[cat] or cat==5 and c.kind=='GPU' and c.level==10) and (fil==1 or fil==2 and a.active or fil==3 and c.cooling and c.cooling<=A.saved.warningAt or fil==4 and not a.active or fil==5 and (z and z.fill==0 or a.asc and a.asc.fill==0)) then
                list[#list+1]={h,a,j,ok,tone}
            end
        end
    end end
    local view=tabs('layout',736,89,300,{'Полки','Список'},v.layout or 1)
    if view~=v.layout then v.pageAt.cards=1;v.layout=view end
    if view==1 then
        local a,b=pages('cards',#list,20,22,606,1011)
        if b<a then label(25,347,1010,'Устройств с такими условиями нет','muted',21,'center') end
        local day=A.income()
        for k=a,b do
            local h,item,numIn,st,tone=unpack(list[k])
            local c,z=item.raw,item.btc or item.asc
            local x,y=22+(k-a)%5*205,148+math.floor((k-a)/5)*113
            local fc=day.byHouse[h.id].cards[numIn]
            local unit=item.btc and 'BTC' or 'ASC'
            local dz=fc[unit:lower()]
            local overText='Дом #'..h.id..'   /   '..place(c,numIn)..'\n'..st..'   /   ОЖ '..num(c.cooling,'%',2)..'\nЛимит '..fmt(z.cap)..' '..unit..'  /  '..z.capSource
            if dz and not h.partial and not t.stale then overText=overText..'\nЗа сутки '..day.schedule..'   '..num(dz.gain,' '..unit,5) end
            local yes,over=hit('shelf'..k,x,y,193,101,overText)
            local fill=z.cap and z.held and z.held/z.cap
            rect(x,y,193,101,over and 'hover' or tone=='bad' and 'danger' or tone=='warn' and 'alert' or 'dim',13)
            rect(x+12,y+15,8,8,tone,4)
            local loc=c.rack and c.slot and (c.rack..'.'..c.slot) or c.slot or numIn
            label(x+27,y+19,83,'#'..h.id..' / '..loc,'muted',15)
            label(x+110,y+19,71,c.kind..' '..c.level,'ink',15,'right')
            label(x+12,y+46,169,fmt(z.held,3)..' / '..fmt(z.cap,2)..' '..unit,'ink',17)
            meter(x+12,y+62,169,fill,fill and fill>=.85 and 'warn' or 'accent')
            label(x+12,y+83,100,st,tone,15)
            label(x+113,y+83,68,num(c.cooling,'%',1),'muted',15,'right')
            if yes then v.detail={h=h.id,key=c.key};v.stream=1 end
        end
        label(24,622,771,#list..' устройств     /     Дом и полка, запас монет и остаток ОЖ. Нажми для расчёта.','muted',15)
        return
    end

    local a,b=pages('cards',#list,8,22,606,1011)
    for _,col in ipairs({{26,186,'Оборудование'},{211,240,'Расположение'},{454,182,'Запас'},{645,138,'Охлаждение'},{793,130,'Состояние'},{927,104,'Детали'}}) do label(col[1],159,col[2],col[3],'muted',15) end
    if b<a then label(25,347,1010,'Устройств с такими условиями нет','muted',21,'center') end
    for j=a,b do
        local h,item,numIn,st,cTone=unpack(list[j])
        local c=item.raw
        local y=201+(j-a)*52
        local yes,over=hit('card'..j,13,y-25,1034,50)
        if over then rect(13,y-25,1034,50,'frame',9) end
        stroke(23,y-26,1037,y-26,'border')
        art(artName[c.kind],24,y-22,44)
        label(80,y,130,c.kind..'   ур. '..c.level,'ink',19)
        label(211,y-9,220,'Дом #'..h.id)
        label(211,y+11,220,place(c,numIn),'muted',15)
        if item.btc and item.asc then
            label(454,y-10,180,num(c.btc,' BTC'));label(454,y+10,180,num(c.asc,' ASC'),'muted',15)
        else label(454,y,179,num(c.held,' '..(c.coin or ''))) end
        label(645,y-6,124,num(c.cooling,'%',2))
        meter(645,y+10,104,c.cooling and c.cooling/100,c.cooling and c.cooling<=A.saved.warningAt and 'warn' or 'good')
        badge(793,y,109,st,cTone)
        label(927,y,101,'Открыть >','accent')
        if yes then v.detail={h=h.id,key=c.key};v.stream=1 end
    end
    label(24,622,731,'Выберите строку для разбора множителей и прогноза по полке.','muted')
end

local function market()
    panel(0,0,660,384);panel(0,400,660,258)
    local idx=v.ratePeriod or 2
    v.ratePeriod=tabs('quotes',347,19,288,{'7 дней','30 дней','90 дней'},idx)
    local q=events(({7,30,90})[v.ratePeriod]).quote
    local last=A.p.btc or A.p.lastbtc
    if type(last)~='table' then last={} end
    label(26,39,300,'Игровой курс BTC','ink',24)
    label(25,99,340,money(t.plan.price or last.value),t.plan.price and 'ink' or 'muted',38)
    label(312,94,320,t.plan.price and ((last.source=='game' and 'Из игры' or 'Вручную')..'   '..ts(last.time)) or last.value and 'Архив   '..ts(last.time) or 'Нет свежего курса','muted',17,'right')
    plot(24,152,602,178,q,'value','$',true)
    local plan=t.plan
    label(25,439,372,'Скорость добычи BTC','ink',24)
    label(408,439,224,plan.k and 'x'..fmt(plan.k,3) or 'Нужен курс','accent',29,'right')
    kv(25,493,606,'Источник множителя',plan.source,'ink',.48)
    kv(25,530,606,'Прирост к базовой скорости',plan.k and ((plan.k>=1 and '+' or '')..fmt((plan.k-1)*100,1)..'%') or 'Обновите данные','good')
    stroke(25,558,633,558,'border')
    label(25,587,606,'При курсе до $30 000 модель предполагает x2,4.','muted')
    label(25,616,606,'Курс меняет добычу BTC. Для ASC этот множитель не применяется.','muted')
    panel(676,0,384,658)
    v.rateTab=tabs('rt',696,20,343,{'Курсы','Бонус BTC','Замеры'},v.rateTab or 2)
    if v.rateTab==1 then
        for j,k in ipairs({'btc','asc'}) do
            local y=102+(j-1)*223
            local prev=A.p[k] or A.p['last'..k]
            if type(prev)~='table' then prev={} end
            local val=M.price(A.p[k],os.time())
            label(700,y,171,k:upper(),'ink',24)
            label(868,y,168,num(val,' $',6),'good',19,'right')
            label(700,y+34,335,prev.value and ((val and 'Обновлён' or 'Последний')..'   '..ts(prev.time)..'   '..(prev.source=='game' and 'игра' or 'ввод')) or 'Нет замеров','muted')
            local value,err=input('manual'..k,700,y+85,335,'Новый курс, $',nil,.000001,1e10)
            if button('save'..k,700,y+125,335,'Применить курс '..k:upper(),'main',40) then
                if value and not err then A.price(k,value,'manual');commit();v.fields['manual'..k]=nil
                else toast('Введите положительный курс','warn') end
            end
        end
        label(700,544,332,'Курс действует 30 минут. Обновите его','muted')
        label(700,571,332,'вручную или считайте фермы повторно.','muted')
        label(700,609,333,'Старые выплаты не пересчитываются.','muted')
    elseif v.rateTab==2 then
        label(700,107,335,'Авторасчёт','ink',24)
        badge(898,106,135,plan.k and 'Включён' or 'Ждём курс',plan.k and 'good' or 'warn')
        local base=M.base({kind='GPU',level=10},'btc',A.p)
        label(700,156,334,'Пример для одной карты GPU 10','muted',19)
        kv(700,210,335,'База за час',num(base,' BTC',6))
        kv(700,252,335,'По курсу за час',plan.k and num(base*plan.k,' BTC',4) or 'Нужен курс','accent',.48)
        kv(700,294,335,'За '..fmt(plan.step/60,1)..' мин',plan.k and num(base*plan.k*plan.step/3600,' BTC',4) or 'Нужен курс','ink',.45)
        label(700,340,330,'Без бонусов дома и ограничений полки.','muted',15)
        stroke(700,371,1035,371,'border')
        local copy
        if plan.method=='game' then copy={'Игра показала множитель в окне курса.','Замер дома учитывает бонусы сразу.'}
        elseif plan.method=='cap' then copy={'При низком курсе модель использует','оценку x2,4.'}
        elseif plan.k then copy={'Сервер не показал точный множитель.','Используем модель исходного скрипта.','Замеры карт уточняют прогноз дома.'}
        else copy={'Нажмите «Обновить».','Скрипт запросит курс через /call 8828.'} end
        for j,s in ipairs(copy) do label(699,388+j*30,337,s,'muted') end
        if button('learn',700,552,335,'Как уточнить прогноз','main',46) then v.rateTab=3 end
    else
        label(700,99,335,'Замеры по домам','ink',24)
        local list={}
        for _,h in ipairs(t.rows) do if h.measured and not t.stale then list[#list+1]=h end end
        kv(700,150,335,'С замером',#list..' из '..#t.rows,'good')
        if #list==0 then
            label(700,211,335,'Как получить замер','accent',21)
            local n=fmt(t.plan.step/60,2)
            local help={'1. Обновите данные ферм.','2. Через '..n..' мин обновите ещё раз.','3. Между проверками оставьте хотя бы','две GPU в доме работать без сбора.','','Если курс или условия резко изменятся,','останется оценка по курсу.'}
            for j,s in ipairs(help) do label(700,225+j*34,335,s,'muted') end
        else
            local a,b=pages('observed',#list,5,700,460,335)
            for j=a,b do
                local h=list[j];local m=h.input.measure;local y=204+(j-a)*51
                if button('sample'..j,697,y-17,341,'#'..h.id..'     '..m.n..' GPU      x'..fmt(m.factor,4)) then devices(h.id) end
            end
        end
        label(700,524,334,'Замер включает все бонусы дома.','muted')
        label(700,553,334,'Курс повторно не умножается.','muted')
        if button('measureNow',700,590,335,'Обновить данные','main',42) then A.scanNow(true) end
    end
end
local function filters()
    local r=tabs('range',18,17,359,{'День','7 дней','30 дней','90 дней'},v.range)
    if r~=v.range then v.pageAt.ledger=1;v.range=r;v.scope=1 end
    label(382,35,74,'Дом','muted',17,'right')
    local id,changed=field('hist',469,20,107,v.hist)
    local h=id~='' and P.number(id) or nil
    if id~='' and (not h or h%1~=0 or h<1) then v.invalid=true;rect(470,51,106,2,'bad');h=-1 end
    if changed then v.slot=nil;v.pageAt.ledger=1 end
    if button('allHomes',589,17,175,v.slot and 'Снять фильтр полки' or 'Все дома',nil,36) then v.fields.hist=nil;v.hist=nil;v.slot=nil;v.invalid=false;h=nil end
    local profiles=A.profiles or {}
    if button('profile',780,17,259,v.archive and 'Архив   '..tostring(profiles[v.files]) or 'Текущий профиль',#profiles>1 and nil or 'link',36,'Сменить профиль журнала') and #profiles>1 then
        v.files=v.files%#profiles+1;v.archive=nil
        if v.files~=1 then v.archive=A.store.open(A.root,profiles[v.files],os.time()) end
        v.hist=nil;v.fields.hist=nil;v.slot=nil;v.entry=false;v.pageAt.ledger=1;v.invalid=false;h=nil
    end
    local span=({1,7,30,90})[r]
    return events(span,h,v.slot,false,v.archive),span,h
end
local function analytics()
    panel(0,0,1060,70)
    local r,days,h=filters()
    if v.invalid then label(15,210,1030,'Введите целый номер дома или выберите «Все дома».','warn',21,'center');return end
    panel(0,85,674,317)
    if v.archive then v.scope=1;label(23,124,310,'Архив за период','muted')
    else v.scope=tabs('scope',21,106,314,{'За период','За сессию'},v.scope) end
    if v.scope==2 then r=events(1,h,v.slot,true) end
    v.coin=tabs('analytics',410,106,240,{'BTC','ASC','$'},v.coin)
    local key=({'btc','asc','cash'})[v.coin]
    local unit=({'BTC','ASC','$'})[v.coin]
    label(24,183,400,r.count>0 and (key=='cash' and money(r.cash) or num(r[key],' '..unit,6)) or 'Нет выплат','ink',29)
    label(418,181,228,'Выплат   '..r.count,'muted',17,'right')
    if v.scope==2 then
        kv(24,245,620,'Собрано BTC',num(r.btc,' BTC',6))
        kv(24,285,620,'Собрано ASC',num(r.asc,' ASC',6))
        kv(24,325,620,'По курсу при сборе',money(r.cash),'accent')
        label(24,373,622,'Сборы с момента последнего подключения к серверу.','muted')
    else plot(20,224,620,131,r.bars,key,unit) end
    panel(690,85,370,317)
    label(712,119,328,'По журналу','ink',24)
    local net=r.cash and r.hasExpense and r.cash-r.expense
    local total=net and r.hasCapital and net-r.capital
    kv(712,165,326,'Стоимость сборов',money(r.cash))
    kv(712,202,326,'Текущие затраты',money(r.hasExpense and r.expense))
    kv(712,239,326,'Вложения',money(r.hasCapital and r.capital))
    stroke(712,263,1037,263,'border')
    kv(712,290,326,'После затрат',money(net),net and net<0 and 'bad' or 'good')
    kv(712,324,326,'С вложениями',money(total))
    kv(712,362,326,'ROI за период',num(total and r.capital>0 and not v.slot and 100*total/r.capital,'%',2))
    panel(0,418,1060,240)
    label(24,450,631,v.archive and 'Архив операций' or 'Прогноз на 24 ч '..A.income().schedule,'ink',24)
    if button('spend',787,434,248,v.archive and 'Открыть архив' or 'Записать расходы','link') then go(6);v.entry=not v.archive end
    if v.archive then
        label(24,523,998,'Архив доступен для чтения. Прогноз строится только по текущему профилю.','muted',19)
    else
        local day=A.income()
        local obj=h and day.byHouse[h] or day
        if h and not getHouse(h) then obj=nil end
        if not obj or obj.n==0 or t.stale or obj.partial or v.slot then
            label(24,512,1005,v.slot and 'Откройте расчёт отдельной полки в разделе «Карты».' or 'Для прогноза нужен полный свежий снимок выбранных ферм.','warn',19)
        else
            stat(24,501,220,'Прирост BTC',fmt(M.value(obj.btc,'gain'),6))
            stat(249,501,211,'Прирост ASC',fmt(M.value(obj.asc,'gain'),6))
            stat(471,501,260,'До расходов',money(gross(obj)),'accent')
            if obj.net then stat(752,501,283,'После расходов',money(obj.net))
            elseif button('setCosts',751,498,278,'Настроить расходы',nil,41) then go(9);v.sub=5 end
            kv(24,582,410,'Потери от простоев, BTC',fmt(M.value(obj.btc,'loss')))
            kv(488,582,545,'Потери от простоев, ASC',fmt(M.value(obj.asc,'loss')))
        end
    end
    label(24,628,1009,r.unpriced and 'Нет курса на момент части сборов. Сумма в деньгах скрыта.' or net and net>0 and r.capital>0 and not v.slot and v.scope==1 and ('Окупаемость при таком темпе   '..fmt(days*r.capital/net,1)..' дн.') or 'Стоимость сборов рассчитана по игровому курсу. Продажа монет не подтверждена.','muted')
end
local names={join='Вход',leave='Выход',online='Связь',start='Операция',payment='Сбор',quote='Курс',scanError='Сбой проверки',snapshot='Снимок',stop='Остановка',run='Запуск',changed='Смена карты',refill='Доливка',cancel='Отмена',setting='Настройка',review='Возможный повтор',capital='Вложения',electric='Электричество',coolant='Расходники',attempt='Заточка',success='Успех'}
local function finance()
    panel(0,0,1060,70)
    local r,days,h=filters()
    panel(0,85,1060,573)
    if v.invalid then label(24,171,1012,'Проверьте номер дома','bad',21);return end
    if v.entry and not v.archive then
        label(27,133,700,'Добавить расход','ink',29)
        if button('cancel',847,115,187,'Отмена') then v.entry=false end
        v.kind=tabs('costKind',26,199,622,{'Свет','Жидкость','Вложения','Заточка'},v.kind)
        local a=input('expense',27,298,619,'Общая сумма, $',nil,0,1e12)
        if v.kind==4 then v.success=tabs('attempt',27,343,619,{'Неудача','Успех'},v.success) end
        kv(27,418,619,'Привязка',h and ('Дом #'..h..(v.slot and '   '..v.slot or '')) or 'Все фермы')
        label(27,468,616,'Дата записи будет сегодняшней. Вложения учитываются отдельно.','muted')
        if button('record',27,522,619,'Записать в журнал','main',46) then
            if a and saveable() then
                A.log(({'electric','coolant','capital','capital'})[v.kind],{value=a,house=h,slot=v.slot})
                if v.kind==4 then A.log(v.success==2 and 'success' or 'attempt',{house=h,slot=v.slot}) end
                v.fields.expense=nil;v.entry=false;v.group=1;v.pageAt.ledger=1
                if A.db.failed or A.db.readonly then toast('Запись только в памяти','bad') else toast('Запись добавлена') end
            else toast('Введите сумму','warn') end
        end
        art(v.kind==2 and 'coolant' or 'coins',701,198,294);return
    end
    local g=tabs('journal',22,106,586,{'Все','Сборы','Затраты','Фермы','Связь'},v.group)
    if g~=v.group then v.group=g;v.pageAt.ledger=1 end
    if button('entry',844,106,193,'Добавить расход',v.archive and 'off' or 'main') then v.entry=true end
    local list={}
    for _,e in ipairs(r.events) do
        local group=({payment=2,review=2,capital=3,electric=3,coolant=3,success=3,attempt=3,join=5,leave=5,online=5})[e.kind] or 4
        if v.group==1 or group==v.group then list[#list+1]=e end
    end
    if button('export',626,106,201,'Экспорт CSV + JSON',#list==0 and 'off' or nil) then
        if (v.archive or A.db):export(list,os.date('%Y%m%d-%H%M%S')) then toast('Экспорт в config / MiningMAX') else toast('Ошибка экспорта','bad') end
    end
    local a,b=pages('ledger',#list,9,24,608,1010)
    local left={24,196,392,608,832}
    for j,s in ipairs({'Время','Событие','Дом / полка','Значение','По курсу'}) do label(left[j],181,160,s,'muted',15) end
    for j=a,b do
        local e=list[#list-j+1]
        local y=219+(j-a)*43
        stroke(24,y-21,1035,y-21,'border')
        local pay=e.kind=='payment'
        local value=e.value and fmt(e.value,6)..(e.coin and ' '..e.coin or '') or '—'
        if e.kind=='quote' then value=num(e.value,' $ / '..(e.coin or ''),6)
        elseif e.kind=='electric' or e.kind=='coolant' or e.kind=='capital' then value=money(e.value)
        elseif e.kind=='snapshot' then value=value..' карт'
        elseif e.value then if not e.coin then value=value..'%' end end
        label(24,y,164,ts(e.at,'%d.%m %H:%M:%S'),'muted')
        label(196,y,187,names[e.kind] or e.kind,pay and 'good' or e.kind=='review' and 'warn' or 'ink')
        label(392,y,206,(e.house and '#'..e.house or '—')..(e.slot and ' / '..e.slot or ''))
        label(608,y,218,value)
        label(832,y,200,pay and money(e.cash) or e.kind=='review' and 'Не учтено' or '—',pay and 'good' or 'muted')
    end
    if #list==0 then art('history_empty',465,252,131);label(0,432,1060,'За выбранный период записей нет','muted',21,'center') end
    label(24,623,744,'Записей   '..#list..'        Связь по журналу   '..time(r.connected/3600)..(v.slot and '        Фильтр полки   '..v.slot or ''),'muted')
end

local function clone(obj)
    if type(obj)~='table' then return obj end
    local copy={}
    for k,value in pairs(obj) do copy[k]=clone(value) end
    return copy
end
local function upgrade()
    local k=v.upStep or 5
    label(25,126,459,'Какую карту улучшаем?','ink',24)
    if button('downgrade',24,160,50,'<',k==1 and 'off' or nil,40) then k=k-1 end
    if button('upgrade',443,160,50,'>',k==12 and 'off' or nil,40) then k=k+1 end
    v.upStep=k
    local function name(level) return level>10 and 'ASIC '..(level-10) or 'GPU '..level end
    label(79,180,359,'С '..name(k)..' до '..name(k+1),'accent',24,'center')
    local chance=input('chance'..k,24,239,469,'Шанс успеха, %',M.chances[k],.001,100)
    local fee=input('fee'..k,24,286,469,'Плата за попытку, $',fmt(M.fee[k],0))
    local qty=input('qty'..k,24,333,469,'Смазок на попытку',k<10 and 2 or 1,0,100,true)
    local price=A.p.grease
    v.lube=tabs('lube',23,375,471,{'Купить смазку','Скрафтить'},v.lube or 1)
    local cost
    if v.lube==1 then
        cost=input('grease',24,451,469,'Цена одной смазки, $',price and fmt(price,2) or nil)
        local hint=cost and 'Используется введённая цена.' or 'Укажите цену на своём сервере.'
        label(25,490,470,hint,'muted',15)
    else
        local craft=input('craft',24,446,469,'Потрачено на крафт, $',nil)
        local count=input('craftQty',24,492,469,'Получено смазок',nil,1,10000,true)
        cost=craft and count and craft/count
    end
    local other=input('other'..k,24,541,469,k>=10 and 'Карта 1 ур. и прочее, $' or 'Прочие расходы за попытку, $',0)
    label(25,593,468,'Цены и шанс можно заменить значениями из игры.','muted')
    label(25,621,468,'Расчёт обновляется сразу. Предметы не тратятся.','good',15)
    art(k<10 and 'gpu' or 'asic',891,101,132)
    label(560,134,323,'До первого успеха','ink',24)
    local attempt,tries,total
    if not v.invalid and chance and fee and qty and other and (qty==0 or cost) then
        attempt,tries,total=M.upgrade(k,qty==0 and 0 or cost,qty,chance,fee+other)
    end
    if not total then
        label(560,195,327,'Проверьте поля','warn',24)
        label(559,289,476,v.invalid and 'Красным выделены некорректные числа.' or 'Заполните пустые поля слева.','ink',19)
        label(559,327,476,v.lube==2 and 'Для крафта нужны стоимость партии и выход смазок.' or 'Если какой-то расход отсутствует, укажите 0.','muted')
        return
    end
    local extra=k>=10 and other==0
    label(559,186,333,money(total),'accent',38)
    label(560,226,354,extra and 'В среднем, без цены карты 1 ур.' or 'Средние затраты на улучшение','muted')
    stroke(560,263,1033,263,'border')
    kv(560,300,472,'Смазка за попытку',qty..' шт. / '..money(qty*(cost or 0)),'ink',.48)
    kv(560,341,472,'Всего за одну попытку',money(attempt),'ink',.57)
    kv(560,382,472,'Попыток в среднем',fmt(tries,2),'accent')
    local n=chance==100 and 1 or math.ceil(math.log(.1)/math.log(1-chance/100))
    kv(560,423,472,'Попыток для шанса 90%',n,'ink',.65)
    meter(560,455,472,chance/100,'good')
    kv(560,486,472,'Шанс с первой попытки',num(chance,'%',3),'good',.64)
    local ok,logs=0,0
    for _,e in ipairs(events(30).events) do
        if e.kind=='success' then ok=ok+1;logs=logs+1 elseif e.kind=='attempt' then logs=logs+1 end
    end
    kv(560,535,472,'Ваши успехи за 30 дней',logs>0 and ok..' из '..logs or 'Нет записей','ink',.62)
    label(560,592,474,'При неудаче уровень карты сохраняется в модели.','muted')
    label(560,621,474,'Сумма может быть больше или меньше средней.','muted',15)
end

local function computeScenario(current,c,add)
    local rows,original={},{}
    local model=clone(A.p)
    if current then
        if not A.snap or t.stale then return nil,'Обновите данные ферм' end
        if t.partial and not c.id then return nil,'Выберите дом с полным снимком' end
        for _,r in ipairs(t.rows) do
            if not c.id or c.id==r.id then
                if r.partial then return nil,'Нужен повторный снимок дома' end
                original[#original+1]=r.input
                local row=clone(r.input)
                if c.raise and c.raise>0 then
                    for _,z in ipairs(row.cards) do if z.kind=='GPU' then z.level=math.min(10,z.level+c.raise) end end
                end
                rows[#rows+1]=row
            end
        end
        if #rows==0 then return nil,'Дом не найден в снимке' end
    end
    -- Virtual houses only. Keep real slot limits and profiles untouched.
    local houses,free,new=0,0,nil
    for _,z in ipairs(add) do
        local left=z[3]
        while left>0 do
            if free==0 then
                houses=houses+1;free=20
                new={id=-houses,cards={},speed=c.speed or 1}
                rows[#rows+1]=new
            end
            local amount=math.min(free,left)
            local item={kind=z[1],level=z[2],count=amount,active=true,cooling=100,btc=0,asc=0,simulated=true}
            if z[1]=='GPU' then item.btcCap=(c.cap or 12)*(v.kit==3 and 1.5 or 1)
            elseif z[1]=='ASC' then item.ascCap=c.av else item.btcCap=c.bc;item.ascCap=c.ac end
            new.cards[#new.cards+1]=item
            free=free-amount;left=left-amount
        end
    end
    if #rows==0 then return nil,'Добавьте хотя бы одну карту' end
    for _,r in ipairs(rows) do
        local id=tostring(r.id)
        local h=model.houses[id] or {};model.houses[id]=h
        if c.electric then h.electric=c.electric end
        if c.fluid then h.fluid=c.fluid end
        if c.bonus then h.onBonus=c.bonus end
        if c.speed then r.speed=c.speed end
    end
    local opt={price=c.price,asc=c.asc,online=c.online,promo=c.promo,
        ignoreMeasured=c.bonus or c.speed or c.online or v.kit~=1}
    if c.shift then opt.spans={{from=c.shift,price=c.next}} end
    if v.kit>1 then opt.architect=v.kit==3;opt.stack=v.kit==3 end
    local results={}
    local tm=os.time()
    for j,interval in ipairs({0,3,6,12}) do
        local span=interval>0 and interval or nil
        local prev=current and M.compute(original,A.p,tm,{collect=span}) or nil
        opt.collect=span
        local after=M.compute(rows,model,tm,clone(opt))
        results[j]={label=interval==0 and 'Без сбора' or 'Раз в '..interval..' ч',t=after,before=prev}
    end
    return results
end
local function collectionScreen()
    panel(0,87,682,571)
    panel(698,87,362,571)
    label(24,130,620,'Сценарии сбора','ink',29)
    label(25,173,635,'Ручной режим: выберите частоту. Игра ничего не соберёт сама.','muted',17)
    local times={0,1,3,6,12}
    v.collectCase=tabs('collectCase',24,204,634,{'Без сбора','Раз в 1 ч','Раз в 3 ч','Раз в 6 ч','Раз в 12 ч'},v.collectCase or 3)
    local raw=field('collectHouse',870,117,166,v.collectHouse)
    local id=raw~='' and P.number(raw) or nil
    local invalid=raw~='' and not P.finite(id,1,1e9) or (id and id%1~=0)
    label(720,133,141,'Номер дома','muted')
    if button('collectAll',721,164,315,'Все фермы','link',31) then
        v.collectHouse=nil;v.fields.collectHouse=nil;id=nil;invalid=false
    end
    local base=id and getHouse(id) or not id and t
    if invalid or not base then
        label(25,340,631,invalid and 'Введите целый номер дома' or 'Дом не найден в снимке','warn',24)
        return
    end
    label(722,226,308,id and ('Дом #'..id) or 'Все фермы','ink',24)
    local interval=times[v.collectCase]
    local o=base
    if interval>0 then
        local all,byHouse=forecast(interval)
        if id then o=byHouse[id] else o=all end
    end
    if not A.snap or t.stale or base.partial then o=nil end
    local g=o and M.total(o,'gross')
    local noCollect=A.snap and gross(base)
    local gain=coinText(o,'gain')
    label(24,286,632,'Добыча за 24 ч','muted',19)
    label(23,343,635,g and money(g) or incomeProblem(base,o),'ink',g and 44 or 24)
    label(25,391,628,gain or 'Добыча: нет данных','accent',24)
    label(25,431,635,'До расходов и комиссии банка','muted',17)
    stroke(25,463,655,463,'border')
    local net=o and o.net
    kv(25,490,630,'После расходов',net and money(net) or 'Не рассчитано',net and 'good' or 'muted')
    local delta=g and noCollect and g-noCollect
    kv(25,533,630,'Разница с режимом «Без сбора»',delta and money(delta) or '—','accent')
    if not A.snap or t.stale or base.partial then
        if button('collectScan',24,584,632,'Обновить данные','main',39) then A.scanNow(true) end
    else
        label(25,602,631,'Прогноз от текущего заполнения полок.','muted',17)
    end
    kv(721,278,318,'На полках',coinText(base,'held') or '—','ink',.35)
    kv(721,321,318,'Курс BTC',money(t.plan.price),'accent')
    kv(721,363,318,'До первого лимита',limitText(base),'ink',.58)
    kv(721,405,318,'Сегодня собрал',coinJournal(events(1,id)),'good',.49)
    stroke(721,448,1036,448,'border')
    label(721,483,317,'В прогноз не входит запас','muted',17)
    label(721,510,317,'который уже лежит на полках.','muted',17)
    label(721,557,317,'После ручного сбора карты','muted',17)
    label(721,584,317,'должны продолжить работу.','muted',17)
end
local function calculator()
    panel(0,0,1060,71)
    local mode=tabs('calcType',20,18,776,{'Новая ферма','Сравнить с моими','Заточка карты','Сценарии сбора'},v.mode)
    if mode~=v.mode then v.mode=mode;v.results=nil;v.step=1 end
    if mode==4 then return collectionScreen() end
    if button('reset',838,18,202,'Сбросить сценарий') then
        reset('sc');v.results=nil;v.kit=1;v.gear=1;v.lube=1;v.upStep=5;v.interval=1;v.step=1
        for _,key in ipairs({'qty','fee','chance','grease','other','craft'}) do reset(key) end
    end
    panel(0,87,519,571);panel(535,87,525,571)
    if mode==3 then return upgrade() end
    local current=mode==2
    v.step=tabs('stepTab',20,107,478,{'Оборудование','Курс и бонусы','Лимиты и цены'},v.step or 1)
    local prefix='sc'..mode..'_'
    local config,err={},nil
    local function get(tab,j,key,name,init,lo,hi,int)
        local a,b
        if v.step==tab then a,b=input(prefix..key,23,145+j*43,471,name,init,lo,hi,int)
        else a,b=read(prefix..key,init,lo,hi,int) end
        if b then err=name end
        config[key]=a
        return a
    end
    local c,add,amount=config,{},0
    if current then
        get(1,1,'id','Номер дома  /  пусто = все',nil,1,1e9,true)
        get(1,2,'qty','Сколько GPU добавить',1,0,5000,true)
        get(1,3,'lv','Уровень новых GPU',10,1,10,true)
        get(1,4,'raise','Прибавить уровней старым GPU',0,0,9,true)
        if (c.qty or 0)>0 then
            if c.lv then add[1]={'GPU',c.lv,c.qty};amount=c.qty else err='Уровень новых GPU' end
        end
        if v.step==1 then
            local target=c.id and getHouse(c.id) or t
            panel(21,354,475,196,'dim')
            label(41,392,428,'Что изменится','ink',21)
            local n=(c.id and not getHouse(c.id)) and 0 or target.n
            kv(41,430,432,'Карт до и после',n..'  /  '..(n+amount),'accent',.65)
            kv(41,469,432,'Новых домов по 20 мест',math.ceil(amount/20),'ink',.68)
            label(41,514,433,'Для новых GPU считаем отдельные дома.','muted')
            label(24,582,471,'Новые карты начинают с пустых полок.','muted')
        end
    else
        if v.step==1 then v.gear=tabs('gear',22,163,473,{'GPU','ASIC','ASC'},v.gear) end
        for idx,kind in ipairs({'GPU','ASIC','ASC'}) do
            for lv=1,(kind=='ASIC' and 3 or 10) do
                local init=(idx==1 and lv==5) and 1 or 0
                local id=prefix..kind..lv
                local qty,b
                if v.step==1 and idx==v.gear then
                    qty,b=input(id,22+math.floor((lv-1)/5)*246,240+(lv-1)%5*54,223,'Уровень '..lv,init,0,5000,true)
                else qty,b=read(id,init,0,5000,true) end
                if b then err=kind..' '..lv end
                if qty and qty>0 then add[#add+1]={kind,lv,qty};amount=amount+qty end
            end
        end
        if v.step==1 then
            kv(23,516,469,'Всего устройств',amount,'accent')
            label(23,565,469,'В сумме учитываются GPU, ASIC и ASC.','muted')
        end
    end
    get(2,1,'price','Свой курс BTC, $',nil,.000001,1e10)
    get(2,2,'asc','Свой курс ASC, $',nil,.000001,1e10)
    get(2,3,'speed','Множитель дома',nil,.01,10)
    get(2,4,'online','Часов онлайн',nil,0,24)
    get(2,5,'bonus','Бонус онлайн, %',nil,0,500)
    get(2,6,'promo','Множитель акции',nil,.01,10)
    get(2,7,'shift','Смена курса через, ч',nil,.01,23.99)
    get(2,8,'next','Новый курс BTC, $',nil,.000001,1e10)
    if v.step==2 then
        local pr=c.price or t.plan.price
        local k=M.market(pr,A.p)
        kv(24,538,470,'Курс и автобонус BTC',pr and (money(pr)..' / x'..fmt(k,3)) or 'Обновите данные','accent',.47)
        label(24,578,470,'Пустые поля сохраняют текущие условия ферм.','muted')
    end
    get(3,1,'cap','Лимит новой GPU в BTC',12,.000001,1e6)
    get(3,2,'bc','Лимит ASIC в BTC',nil,.000001,1e6)
    get(3,3,'ac','Лимит ASIC в ASC',nil,.000001,1e6)
    get(3,4,'av','Лимит Arizona Video Card',nil,.000001,1e6)
    get(3,5,'electric','Свет на дом в сутки, $',nil,0,1e12)
    get(3,6,'fluid','Жидкость на дом в сутки, $',nil,0,1e12)
    if v.step==3 then
        local kit=tabs('kit',22,445,473,{'Как сейчас','Без набора','Набор +50%'},v.kit)
        if kit~=v.kit then v.results=nil;v.kit=kit end
        label(22,524,468,'Цены действуют на каждый дом в сценарии.','muted')
        label(22,560,468,'Для расчёта без затрат укажите 0 в обоих полях.','muted')
    end
    label(24,623,471,'Авторасчёт   /   игровые команды не отправляются','good',15)
    local key=table.concat({mode,A.rev,t.plan.price or 0,t.plan.asc or 0,tostring(t.stale),tostring(t.partial),v.kit},'/')
    if key~=v.resultKey or v.resultAt and os.time()-v.resultAt>1800 then v.results=nil end
    if (c.shift or c.next) and not (c.shift and c.next) then err='Время и новый курс' end
    if err then v.results=nil;v.calcIssue='Проверьте поле «'..err..'»'
    elseif not v.results then
        v.results,v.calcIssue=computeScenario(current,c,add)
        v.resultKey=key;v.resultAt=os.time()
    end
    if not v.results then
        art('analytics',701,170,180)
        label(555,420,485,v.calcIssue or 'Проверьте параметры','warn',21,'center')
        if current and (not A.snap or t.stale) and button('calcScan',636,487,325,'Загрузить фермы','main',44) then A.scanNow(true) end
        return
    end
    v.interval=v.interval or 1
    local result=v.results[v.interval]
    local o,b=result.t,result.before
    local now,thenAmt=b and M.total(b,'gross'),M.total(o,'gross')
    local delta=thenAmt and (not b or now) and thenAmt-(now or 0)
    local function signed(n,fn) return (n>0 and '+' or '')..fn(n) end
    local function coins(z,code)
        if not z then return 0 end
        if not z[code].count then return 0 end
        return M.value(z[code],'gain')
    end
    local coin=o.btc.count and 'btc' or 'asc'
    local n0,n1=coins(b,coin),coins(o,coin)
    label(558,126,479,current and 'Разница за сутки' or 'Добыча за сутки','ink',24)
    label(837,126,196,result.label,'accent',17,'right')
    local detail=current and 'Изменение до расходов' or 'До расходов'
    if delta then
        label(557,180,478,current and signed(delta,money) or money(delta),delta<0 and 'bad' or 'good',38)
    elseif n0 and n1 then
        label(557,180,478,num(n1-n0,' '..coin:upper(),4),'good',29)
    else label(557,180,478,o.issue or b and b.issue or 'Нужны данные по картам','warn',21) end
    if delta and n0 and n1 then detail=detail..'   /   '..signed(n1-n0,function(x)return num(x,' '..coin:upper(),3) end)
    elseif not delta then detail=o.issue or b and b.issue or 'Проверьте курс, лимиты и ставки' end
    label(559,224,475,detail,'muted')
    stroke(559,254,1035,254,'border')
    label(561,284,114,'Сбор','muted',15)
    label(677,284,164,current and 'Сейчас' or 'Монеты','muted',15,'right')
    label(851,284,181,current and 'С изменениями' or 'До расходов','muted',15,'right')
    local function amountText(z)
        local g=M.total(z,'gross')
        if g then return money(g) end
        local a=coins(z,coin)
        return a and num(a,' '..coin:upper(),2) or z.issue or 'Нужны данные'
    end
    for j,r in ipairs(v.results) do
        local y=328+(j-1)*47
        local yes,over=hit('interval'..j,549,y-21,495,42)
        if yes then v.interval=j end
        if v.interval==j or over then rect(549,y-21,495,42,v.interval==j and 'hover' or 'frame',8) end
        label(561,y,115,r.label,v.interval==j and 'accent' or 'ink')
        local a=coins(r.t,coin)
        label(677,y,164,current and amountText(r.before) or a and num(a,' '..coin:upper(),3) or 'Проверьте лимит','ink',17,'right')
        label(850,y,182,amountText(r.t),'ink',17,'right')
    end
    label(559,518,476,'Выберите строку, чтобы сравнить частоту сбора.','muted',15)
    stroke(558,548,1036,548,'border')
    if o.net then kv(560,579,472,'Чистыми по сценарию',money(o.net),'accent')
    elseif not thenAmt then label(560,579,472,o.issue or 'Проверьте параметры карт','warn')
    elseif button('calcCosts',554,560,482,'Учесть расходы в расчёте','link',37) then v.step=3 end
    label(560,618,473,'Курс BTC   '..(o.plan.price and money(o.plan.price)..'   /   '..factorText(o.plan)..'   /   '..o.plan.source or 'обновите данные'),'muted',15)
end

local function notices()
    local items={}
    local function add(c,s,txt,fn,btn)
        items[#items+1]={c,s,txt,fn,btn}
    end
    if A.db.failed or A.db.readonly or A.cfgWarning or A.db.bad>0 or A.db.truncated then
        add('bad','Проверить хранилище','Часть истории может быть недоступна.',function() go(9);v.sub=4 end,'Диагностика')
    end
    if A.scan.error or t.stale or t.partial then
        local msg=A.scan.error or (not A.snap and 'Первое считывание покажет запасы и состояние карт.' or t.stale and 'Прошло более 30 минут или изменилось состояние ферм.' or 'Часть домов или множителей не распознана.')
        add('warn','Нужен новый снимок',msg,function() A.scanNow(true) end,'Считать')
    end
    if A.snap and A.snap.phoneWarning then
        add('warn','Проверьте телефон','Игра не подтвердила закрытие меню.',function() go(9);v.sub=4 end,'Диагностика')
    end
    if A.snap and A.snap.unknown>0 then
        add('warn','Не все дома ответили','Номера домов   #'..table.concat(A.snap.ids.unknown,', #'),function() go(9);v.sub=4 end,'Диагностика')
    end
    if t.issue and t.issue~='Нужен курс BTC' and t.issue~='Нужен курс ASC' then
        local rate=t.issue=='Нет ставки'
        add('warn',t.issue,rate and 'Для обычных карт ASC введите добычу в час по уровням.' or 'Проверьте статус, охлаждение и лимиты полок.',function()
            if rate then go(9);v.sub=3 else devices(nil) end
        end,rate and 'Ставки ASC' or 'К картам')
    end
    if t.btc.count and not t.plan.k then
        add('warn','Нет множителя BTC',t.plan.source,function() go(4);v.rateTab=2 end,'Настроить')
    end
    if t.asc.count and not t.plan.asc then add('warn','Нет курса ASC','Сумма в деньгах недоступна для части карт.',function() go(4);v.rateTab=1 end,'Указать курс') end
    if not t.stale then
        for _,h in ipairs(ranked(t.rows)) do
            local r=h
            local why={}
            if r.partial then why[#why+1]='Неполный снимок' end
            if r.fill==0 then why[#why+1]='Достигнут лимит' end
            if r.low>0 then why[#why+1]='Мало ОЖ у '..r.low..' из '..r.n end
            if r.active<r.n then why[#why+1]='Простой карт   '..(r.n-r.active) end
            if #why>0 then add(r.active<r.n and 'bad' or 'warn','Дом #'..r.id,table.concat(why,'   /   '),function()
                devices(r.id)
                if r.fill==0 then v.filter=5 elseif r.low>0 then v.filter=3 elseif r.active<r.n then v.filter=4 end
            end,'К картам') end
        end
    end
    if t.costPartial then add('warn','Расходы не заполнены','Для чистой прибыли укажите общие расходы один раз.',function() go(9);v.sub=5 end,'К расходам') end
    return items
end
local function alerts()
    local items=notices()
    panel(0,0,1060,658)
    label(26,41,750,'Требуют внимания   /   '..#items,'ink',29)
    label(26,86,973,'Проверка по последнему снимку. Выберите проблему, чтобы перейти к её источнику.','muted')
    local a,b=pages('alerts',#items,6,24,605,1010)
    if #items==0 then
        art('mining_rack',419,161,222)
        label(20,442,1020,'По этому снимку предупреждений нет','good',24,'center')
    end
    for j=a,b do
        local r,y=items[j],153+(j-a)*79
        stroke(24,y-36,1036,y-36,'border')
        badge(25,y,125,r[1]=='bad' and 'Проверить' or 'Внимание',r[1])
        label(174,y-12,642,r[2],'ink',21);label(174,y+14,642,r[3],'muted')
        if button('issue'..j,845,y-19,188,r[5],nil,38) then r[4]() end
    end
end
local function settings()
    panel(0,0,1060,658)
    v.sub=tabs('sub',22,21,1016,{'Интерфейс','Майнинг','Ставки','Диагностика','Расходы'},v.sub)
    if v.sub==1 then
        label(28,114,570,'Оформление','ink',29)
        local mode=tabs('theme',26,157,515,{'Тёмная','Светлая'},A.cfg.theme)
        if mode~=A.cfg.theme then A.theme(mode) end
        label(26,251,513,'Размер окна','ink',21)
        local zoom=tabs('scale',26,284,515,{'90%','100%','110%','125%'},A.saved.zoom or 2)
        if zoom~=(A.saved.zoom or 2) then A.saved.zoom=zoom;A.save() end
        label(27,362,517,'Если окно не помещается, масштаб подстроится под экран.','muted')
        if button('compact',26,414,515,A.saved.compact and 'Компактное окно включено' or 'Компактное окно выключено') then A.saved.compact=not A.saved.compact;A.save() end
        label(26,558,518,'MiningMAX    7.0','accent',21)
        label(26,598,518,'Авторы исходной версии   JustFedot, @exquown','muted')
        panel(571,94,460,526,'dim')
        label(597,137,410,'Быстрые команды','ink',24)
        local cmds={{'Панель','/mmax'},{'Статистика в чате','/mstats'},{'Включить и выключить','/mon    /moff'},{'Обновить панель','Ctrl + R'},{'Выбор раздела','Ctrl + 1-9'},{'Выбрать карту','Вверх / вниз'},{'Открыть карту','Enter'},{'Назад или отмена','Esc'}}
        for j,r in ipairs(cmds) do kv(598,143+53*j,407,r[1],r[2],'accent',.65) end
    elseif v.sub==2 then
        label(29,115,465,'Множитель дома','ink',24)
        label(29,153,487,'Резервное значение, если в списке нет множителя.','muted')
        local k=tabs('base',28,191,468,{'x1','x1,5','x2','x3'},A.cfg.multiply)
        if k~=A.cfg.multiply then A.cfg.multiply=k;A.save();A.log('setting') end
        label(28,290,478,'Начало суток по часам ПК','ink',21)
        local cut=tabs('cut',28,326,468,{'00:00','05:00'},A.p.day==5 and 2 or 1)
        if (cut==2 and 5 or 0)~=A.p.day then A.p.day=cut==2 and 5 or 0;commit() end
        label(28,431,478,'Курс и коэффициент BTC','ink',21)
        if A.scan.open.v and button('rates',28,468,468,'Курс и автоматический бонус') then go(4) end
        label(28,573,479,'Расходы, питание и бонусы задаются в каждом доме.','muted')
        panel(526,90,507,535,'dim')
        label(551,134,446,'Прогноз и обслуживание','ink',24)
        local warning=input('warningAt',551,185,456,'Предупреждать при уровне, %',A.saved.warningAt,1,99,true)
        local threshold=input('cool',551,229,456,'Заправлять при уровне до, %',A.cfg.coolantPercents,1,99,true)
        local save=fields('profile',A.p,{{'online','Часов онлайн в начале суток',0,24},{'minutes','Интервал начисления, мин',1,120},{'first','До первого начисления, с',1,7200},
          {'grease','Цена смазки, $'},{'bottle','Цена жидкости, $'}},551,273,456,45)
        if button('saveGeneral',551,537,456,'Сохранить параметры','main',45) and saveable() then
            local minutes=read('profileminutes') or 10
            if not warning or not threshold or (read('profilefirst') or 0)>minutes*60 then toast('Проверьте порог и время первого начисления','bad')
            else
                A.saved.warningAt=warning;A.cfg.coolantPercents=threshold;save();v.fields.sharedB=nil;v.fields.grease=nil
                local ok=A.save();commit();if not ok then toast('Не удалось сохранить конфигурацию','bad') end
            end
        end
    elseif v.sub==3 then
        v.rateKind=tabs('rateKind',24,88,1012,{'Arizona Card / ASC','GPU / BTC','ASIC / BTC','ASIC / ASC'},v.rateKind or 1)
        local k=v.rateKind
        local fieldName=({'ascRates','gpuRates','asicBtcRates','asicAscRates'})[k]
        local unit=(k==2 or k==3) and 'BTC' or 'ASC'
        local prefix='base_'..fieldName..'_'
        label(25,166,1002,'Базовая добыча за час без бонусов дома, онлайна и множителя курса','ink',21)
        local saved={}
        for j=1,k<3 and 10 or 3 do
            local base=k==2 and M.gpu[j] or k>2 and M.asic[j][k-2] or nil
            local txt='Уровень '..j..(base and '    /    база '..fmt(base,6) or '    /    ASC в час')
            saved[tostring(j)]=input(prefix..j,25+math.floor((j-1)/5)*522,229+(j-1)%5*54,484,txt,A.p[fieldName][tostring(j)],.0000001,1e4)
        end
        label(26,504,1006,k==1 and 'Для ASC укажите свои ставки. Пустое поле оставляет уровень без прогноза.' or
            'Пустое поле использует ставку слева из исходной модели. Для замены введите '..unit..' в час.','muted')
        if button('saveRate',25,557,484,'Сохранить ставки','main',46) and saveable() then
            A.p[fieldName]=saved;A.p.ratesUpdated=os.time()
            A.p.ratesVersion=(A.p.ratesVersion or 0)+1
            commit()
        end
        kv(546,579,485,'Изменены ставки',ts(A.p.ratesUpdated or A.p.ascUpdated))
    elseif v.sub==5 then
        label(27,110,990,'Расходы по умолчанию','ink',29)
        label(28,154,990,'Скрипт использует эти значения для домов, где нет своих данных.','muted',19)
        local electric=input('sharedE',28,232,482,'Свет на один дом за сутки, $',A.p.defaultElectric,0,1e12)
        local fluid=input('sharedF',28,291,482,'Жидкость на дом за сутки, $',A.p.defaultFluid,0,1e12)
        local bottle=input('sharedB',28,350,482,'Одна бутылка жидкости, $',A.p.bottle,0,1e12)
        label(28,408,486,'Для автоматического расчёта расхода жидкости укажите','muted')
        label(28,436,486,'цену бутылки и оставьте суточную сумму пустой.','muted')
        label(28,490,486,'Укажите 0, если за что-то платить не нужно.','muted')
        if button('saveDefaults',27,553,482,'Сохранить для всех домов','main',46) and saveable() then
            A.p.defaultElectric=electric;A.p.defaultFluid=fluid;A.p.bottle=bottle
            v.fields.profilebottle=nil;commit()
        end
        panel(548,194,484,402,'dim')
        art('coolant',719,214,132)
        label(575,378,432,'Что входит в прибыль','ink',21,'center')
        local text={'Сначала берём расходы из параметров дома.','Если их нет, ищем суточную плату за свет','в окне игры, затем берём суммы слева.','Расход жидкости зависит от времени работы.','Одна бутылка восполняет 50 п.п. охлаждения.'}
        for j,s in ipairs(text) do label(573,398+j*31,432,s,'muted',17,'center') end
    else
        label(26,109,770,'Проверка данных','ink',24)
        local info={{'Профиль',A.key},{'Снимок ферм',A.snap and ts(A.snap.time) or '—'},{'Распознано карт',t.n},
            {'Игровой курс BTC',money(t.plan.price)},{'Множитель BTC',factorText(t.plan)..' / '..t.plan.source},
            {'Начисление каждые',t.plan.step..' с'},{'Повреждённых записей',A.db.bad},{'Запись истории',A.db.readonly and 'Только чтение' or A.db.failed and 'Сбой' or 'Доступна'}}
        for j,r in ipairs(info) do kv(26,115+50*j,519,r[1],r[2],'ink',.46) end
        panel(570,94,460,428,'dim')
        local snap=A.snap
        label(596,137,408,'Последняя проверка','ink',24)
        if snap then
            kv(596,195,408,'С оборудованием',#snap.rows,'good',.7)
            kv(596,237,408,'Без подвала',snap.basement,'ink',.7)
            kv(596,279,408,'Без оборудования',snap.empty,'ink',.7)
            kv(596,321,408,'Без ответа',snap.unknown,snap.unknown>0 and 'warn' or 'ink',.7)
            stroke(596,350,1004,350,'border')
            for n,key in ipairs({'basement','empty','unknown'}) do
                local list=snap.ids[key]
                if #list>0 then
                    label(596,356+37*n,409,({'Подвал','Пусто','Без данных'})[n]..'   #'..table.concat(list,', #'),'muted',15)
                end
            end
        else label(595,286,408,'Запустите проверку ферм','muted',19,'center') end
        if A.db.truncated or A.cfgWarning or A.db.failed or A.db.readonly then
            label(24,536,1006,A.db.truncated and 'Открыты последние 8 МБ журнала.' or 'Проверьте файлы профиля и копии .bak.','warn')
        end
        if button('copy',24,564,519,'Скопировать отчёт без данных аккаунта','main',45) then
            local day=A.income()
            local lines={'MiningMAX 7.0','cards='..t.n,'active='..t.active,'gpu10='..t.gpu10,'cap24plus='..t.large10,'assumed10='..t.assumed10,
                'quote='..fmt(t.plan.price),'k='..fmt(t.plan.k,8),'source='..t.plan.method,'measured='..(day.measured or 0),'stepSec='..t.plan.step,
                'collectHours='..(day.cadence==0 and 'before-full' or day.cadence),'daily='..money(M.total(day,'gross')),
                'without='..money(M.total(t,'gross')),'net='..money(day.net),'partial='..tostring(t.partial),'invalid='..A.db.bad}
            for j,h in ipairs(day.rows) do
                lines[#lines+1]='farm'..j..'='..h.active..'/'..h.n..',GPU10='..h.gpu10..',BTC='..fmt(M.value(h.btc,'gain'),6)..',x'..fmt(h.input.speed or h.profile.speed or A.p.fallback)
            end
            local report=table.concat(lines,' | ')
            local fn=setClipboardText or i.SetClipboardText
            if fn and pcall(fn,report) then toast('Отчёт скопирован') else print(report);toast('Отчёт в moonloader.log','warn') end
        end
        if button('debug',569,564,462,A.saved.debug and 'Подробный журнал включён' or 'Включить подробный журнал',nil,45) then A.saved.debug=not A.saved.debug;A.save() end
    end
end
local function farm()
    if v.settings then
        if button('return',0,0,107,'Назад') then v.settings=false end
        ox=222;settings();return
    end
    local r,dlg=A.localRow,A.dialog
    if not r then label(22,62,750,'Список устарел. Откройте игровую стойку заново.','warn',21);return end
    if v.opened~=r then v.opened=r;v.confirm=nil;v.pageAt.localCards=1;v.lastSelect=nil end
    panel(0,0,681,658);panel(696,0,488,658)
    label(22,39,415,r.id>0 and 'Дом #'..r.id or 'Стойка','ink',29)
    if button('tools',494,20,164,'Настройки',A.work.on and 'off' or nil) then v.settings=true;v.confirm=nil end
    label(22,87,631,'Стрелки для выбора, Enter или двойной щелчок для открытия.','muted')
    local h=A.view(A.localList,'local')
    if v.lastSelect~=dlg.selectedVideocard then
        for j,f in ipairs(dlg.videocards) do if f[1]==dlg.selectedVideocard then v.pageAt.localCards=math.ceil(j/8);break end end
        v.lastSelect=dlg.selectedVideocard
    end
    local a,b=pages('localCards',#dlg.videocards,8,22,601,637)
    if #dlg.videocards==0 then label(0,325,681,'На стойке нет карт','muted',24,'center') end
    for j=a,b do
        local f,c=dlg.videocards[j],r.lookup[j]
        local y=144+(j-a)*57
        local yes,hot=hit('local'..j,15,y-26,650,52)
        if not A.work.on then
            if yes then dlg.selectedVideocard=f[1] end
            if hot and i.IsMouseDoubleClicked and i.IsMouseDoubleClicked(0) then A.choose(f[1]) end
        end
        if f[1]==dlg.selectedVideocard or hot then rect(15,y-26,650,52,f[1]==dlg.selectedVideocard and 'hover' or 'frame',9) end
        if c then
            art(artName[c.kind],24,y-21,42)
            label(83,y,128,c.kind..'   ур. '..c.level,'ink',19)
            label(217,y,195,num(c.held,' '..(c.coin or ''),6),'accent')
            label(411,y,112,num(c.cooling,'%',1))
            badge(531,y,116,cardStatus({raw=c,btc={fill=c.cap and c.held and c.held>=c.cap and 0 or nil}}))
        else label(29,y,603,P.clean(f[2]),'muted') end
    end
    if button('choose',23,594,217,'Открыть в игре',(A.work.on or dlg.selectedVideocard<0) and 'off' or 'main',43) then A.choose(dlg.selectedVideocard) end
    if button('seeAll',254,594,213,'К списку ферм',A.work.on and 'off' or nil,43) then go(2);A.scanNow(true) end
    label(720,42,430,'Управление','ink',29)
    kv(720,94,437,'Работают',h.active..' из '..h.n,'good')
    meter(720,116,437,h.n>0 and h.active/h.n)
    for j,code in ipairs({'btc','asc'}) do
        local total=0
        for _,c in ipairs(r.cards) do total=total+math.floor(c[code] or 0) end
        local held=M.value(h[code],'held')
        kv(720,151+(j-1)*39,437,code:upper()..' / целых к снятию',held and fmt(held)..' / '..total or '—','accent')
    end
    kv(720,228,437,'Мало жидкости',h.low,h.low>0 and 'warn' or 'ink')
    kv(720,266,437,'До заправки',time(h.service))
    if A.work.on then
        label(720,345,439,'Выполняется операция','accent',21)
        if A.work.mode==1 then kv(720,414,437,'Подтверждено',fmt(A.sum.btc)..' BTC / '..fmt(A.sum.asc)..' ASC') end
        if button('stop',720,472,437,'Остановить','bad',44) then A.cancel('Операция отменена.') end
        return
    end
    if button('pay',720,308,437,'Забрать прибыль','main',44) then A.actions(1) end
    if button('start',720,364,214,'Включить карты') then A.actions(3) end
    if button('pause',944,364,213,'Выключить карты') then A.actions(4) end
    if r.id==0 then
        if button('refill',720,412,437,'Заправить охлаждение') then A.actions(2) end
    else label(720,433,437,'Заправка доступна у стойки.','muted') end
    stroke(720,474,1157,474,'border')
    if r.id==0 then
        label(720,523,437,'Для действий со всеми домами','muted')
        label(720,554,437,'откройте ферму через /flashminer.','muted')
        return
    end
    label(720,506,437,'Все дома','ink',21)
    if v.confirm and os.time()>(v.confirmUntil or 0) then v.confirm=nil end
    for j,mode in ipairs({3,1}) do
        local btn=j==1 and 'Запустить все карты' or 'Собрать со всех домов'
        if button('batch'..j,720,486+j*50,437,v.confirm==mode and 'Подтвердить  /  '..btn or btn,v.confirm==mode and 'main' or nil,40) then
            if v.confirm==mode then v.confirm=nil;A.actions(mode,true) else v.confirm=mode;v.confirmUntil=os.time()+6 end
        end
    end
end

local tabsList={'Обзор','Фермы','Карты','Курс BTC','Аналитика','Финансы','Расчёт','Сигналы','Настройки'}
local icons={'layout-dashboard','house','cpu','bitcoin','chart-no-axes-combined','clock','calculator','droplets','settings'}
local screens={home,farms,cards,market,analytics,finance,calculator,alerts,settings}
function U.key(msg,k)
    if not (A.scan.open.v or A.windows.dialog.v) or sampIsChatInputActive() or sampIsDialogActive() or isPauseMenuActive() then return false end
    v=state()
    if A.scan.stage or A.scan.requested or A.work.on then return false end
    if msg==0x101 and k==27 and (v.settings or v.detail or v.edit or v.entry or v.confirm) then
        v.settings=false;v.detail=nil;v.edit=nil;v.entry=false;v.confirm=nil
        consumeWindowMessage(true,false);return true
    end
    if A.scan.open.v and msg==0x101 and k==82 and isKeyDown and isKeyDown(0x11) then
        A.scanNow(true);consumeWindowMessage(true,false);return true
    end
    if A.scan.open.v and msg==0x100 and k>=49 and k<=57 and isKeyDown and isKeyDown(0x11) then
        go(k-48);consumeWindowMessage(true,false);return true
    end
    if A.windows.dialog.v and v.settings and (k==13 or k==38 or k==40) then return true end
    return false
end
local function navigation()
    panel(16,16,88,724)
    rect(36,35,48,48,'mark',15)
    for k=0,2 do rect(47+10*k,57-6*k,6,14+6*k,'forest',3) end
    local targets=#notices()
    local function pos(j) return 106+(j-1)*53+(j>=4 and 16 or 0)+(j>=8 and 16 or 0) end
    local yy=tween('dock',pos(v.page))
    rect(29,yy,62,47,'special',16)
    rect(17,yy+13,4,21,'accent',2)
    for j,txt in ipairs(tabsList) do
        local y=pos(j)
        if j==4 or j==8 then stroke(35,y-11,85,y-11,'border') end
        local yes,hot=hit('nav'..j,26,y,68,46,txt..'   Ctrl+'..j)
        if yes then go(j) end
        local size=25+5*tween('nav'..j,hot and 1 or 0)
        icon(icons[j],60-size/2,y+23-size/2,size,v.page==j)
        if j==8 and targets>0 then rect(73,y+3,10,10,'warn',5) end
    end
    if button('motion',27,631,66,A.saved.still and 'Выкл' or 'FX','link',39,'Эффекты движения') then A.saved.still=not A.saved.still;A.save() end
    if button('themeFlip',25,684,70,A.cfg.theme==1 and 'Свет' or 'Тьма',nil,36,'Сменить тему') then A.theme(3-A.cfg.theme) end
end
local function drawInner(dash)
    local busy=A.scan.stage or A.scan.requested
    if A.db then t=A.summary() else t=nil end
    local wide=dash and A.db and not busy
    if wide then navigation() end
    local x=wide and 126 or 58
    label(x,41,261,wide and tabsList[v.page] or busy and 'Проверка ферм' or 'Управление','ink',29)
    label(x+271,42,265,A.server or 'Arizona RP','muted',17)
    local stateText=not A.snap and 'Нет снимка' or t and t.stale and 'Снимок устарел' or t and t.partial and 'Неполный снимок' or 'Обновлено'
    if A.snap then stateText=stateText..'   '..ts(A.snap.time,'%H:%M:%S') end
    if A.db and (A.db.failed or A.db.readonly or A.cfgWarning) then stateText='Проверьте хранилище' end
    local tone=stateText:find('^Обновлено') and 'muted' or 'warn'
    local shift=dash and 100 or 0
    label(782-shift,42,260,stateText,tone,15,'right')
    ox=-shift
    if wide then
        if button('refresh',1067,22,155,'Обновить','main',39,'Проверить фермы   Ctrl+R') then A.scanNow(true);return end
    elseif not dash then label(1059,41,165,'Игровое окно','muted',17,'center') end
    local dismiss,over=hit('close',1239,21,42,42,'Закрыть   Esc')
    rect(1242,23,36,36,over and 'danger' or 'frame',18)
    stroke(1255,36,1265,46,over and 'bad' or 'muted',2)
    stroke(1265,36,1255,46,over and 'bad' or 'muted',2)
    ox=0
    if dismiss then
        if A.work.on or busy then A.cancel('Операция отменена.')
        elseif dash then A.scan.open.v=false else v.settings=false;A.close() end
        return
    end
    if not A.db then label(0,366,W,'Ожидание подключения к серверу','warn',24,'center');return end
    v.invalid=false
    if dash then
        local key=tostring(v.page)..tostring(busy)..tostring(v.detail)..tostring(A.snap)..tostring(v.edit)
        if key~=v.scene or not v.lastDraw or clock-v.lastDraw>400 or clock<v.lastDraw then v.scene=key;v.enter=clock end
        v.lastDraw=clock;elapsed=clock-v.enter
        ox=122;oy=82+9*(1-progress(260))
        if busy then
            ox=70
            panel(0,0,1060,658)
            local s=A.scan
            local done=#s.rows+(s.empty or 0)+(s.basement or 0)+(s.unknown or 0)
            local stages={requestQuote='Завершаю обход',quote='Проверяю курс BTC',closeQuote='Закрываю окно курса',closing='Закрываю телефон',recoverList='Возвращаюсь к списку'}
            local msg=s.requested and 'Готовлю проверку' or stages[s.stage] or s.current and 'Проверяю дом #'..s.current.id or 'Читаю список домов'
            ring(530,163,74,(s.total or 0)>0 and done/s.total or 0)
            label(446,163,168,(s.total or 0)>0 and (done..' / '..s.total) or '...','ink',29,'center')
            label(20,303,1020,msg,'ink',29,'center')
            label(20,360,1020,'Ферм   '..#s.rows..'       Без подвала   '..(s.basement or 0)..'       Пустых   '..(s.empty or 0)..'       Без ответа   '..(s.unknown or 0),'accent',19,'center')
            label(30,430,1000,'Дождитесь окончания проверки, прежде чем открывать другие игровые окна.','muted',17,'center')
            if button('cancelScan',411,502,238,'Отменить проверку','bad',42) then A.cancel('Проверка отменена.') end
        else
            if A.scan.error and v.error~=A.scan.error then v.error=A.scan.error;toast(A.scan.error,'bad') end
            if not A.scan.error then v.error=nil end
            screens[v.page]()
        end
    else ox=58;oy=82;farm() end
    ox=0;oy=0
    if v.toast and os.time()<v.untilAt then
        rect(309,15,640,50,'border',12);rect(310,16,638,48,'frame',11)
        label(320,38,618,v.toast,v.tone,17,'center')
    end
    if tip and i.BeginTooltip and i.PushTextWrapPos and i.TextUnformatted and i.PopTextWrapPos and i.EndTooltip then
        i.BeginTooltip();i.PushTextWrapPos(px(420));i.TextUnformatted(u(tip));i.PopTextWrapPos();i.EndTooltip()
    end
end
function U.draw()
    v=state();p=appearance(A.cfg.theme);tip=nil;colors={}
    clock=getGameTimer()
    W=A.scan.open.v and 1200 or 1300
    local sw,sh=getScreenResolution()
    local z=({.9,1,1.1,1.25})[A.saved.zoom or 2] or 1
    S=math.max(.15,math.min(z*(A.saved.compact and .88 or 1),(sw-12)/W,(sh-12)/H))
    local width,height=px(W),px(H)
    local st=i.GetStyle()
    st.WindowPadding=vec(0,0);st.ItemSpacing=vec(0,0);st.FramePadding=vec(px(9),px(6))
    i.SetNextWindowSize(vec(width,height))
    local serial=sw..'/'..sh..'/'..width
    if v.serial~=serial then
        i.SetNextWindowPos(vec(math.floor((sw-width)/2),math.floor((sh-height)/2)))
        v.serial=serial
    end
    local f=i.WindowFlags
    local dash=A.scan.open.v
    local nativeCount=nativeTheme()
    i.Begin('##MiningMAX7',dash and A.scan.open or A.windows.dialog,f.NoTitleBar+f.NoResize+f.NoCollapse+(f.NoScrollbar or 0)+(f.NoScrollWithMouse or 0))
    if i.SetWindowFontScale then i.SetWindowFontScale(S) end
    if fonts[17] then i.PushFont(fonts[17]) end
    ox=0;oy=0;cursor(0,0)
    origin=i.GetCursorScreenPos();d=i.GetWindowDrawList();ox=0;oy=0
    local ok,err=xpcall(function() drawInner(dash) end,debug.traceback)
    if fonts[17] then i.PopFont() end
    i.End()
    if nativeCount>0 then i.PopStyleColor(nativeCount) end
    if not ok then
        print('[MiningMAX 7 / UI] '..tostring(err))
        if dash then A.scan.open.v=false else A.close() end
        A.say('Ошибка панели. Подробности в moonloader.log.')
    end
end
return U
end
