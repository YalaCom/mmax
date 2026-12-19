script_author('JustFedot')
script_name('MiningMAX')
script_version('6.0.0')
-- Original author: JustFedot. Interface revision: @exquown.

-- Load the native dependencies once. Keep the error visible even before spawning.
local function bootFailure(part,err)
    print('[MiningMAX 6 / load] '..part..' - '..tostring(err))
    function main()
        if not (isSampAvailable and sampAddChatMessage) then return end
        repeat wait(200) until isSampAvailable()
        sampAddChatMessage('{FFF0B3}MiningMAX 6 {FFFFFF}Не загружен. Проверьте '..part..' и moonloader.log.',-1)
    end
end
local ok,err=pcall(require,'moonloader')
if not ok then bootFailure('moonloader',err);return end
-- Keep installed modules first and use the bundled library only if missing.
package.path=package.path..';'..getWorkingDirectory()..'\\MiningMAX\\vendor\\?.lua'
local api,sampev=pcall(require,'samp.events')
if not api then bootFailure('samp.events',sampev);return end
local hasUI,imgui=pcall(require,'imgui')
-- The game's strings are CP1251. Do not change global encoding defaults.
local u8
do
    local points={
        1026,1027,8218,1107,8222,8230,8224,8225,8364,8240,1033,8249,1034,1036,1035,1039,
        1106,8216,8217,8220,8221,8226,8211,8212,65533,8482,1113,8250,1114,1116,1115,1119,
        160,1038,1118,1032,164,1168,166,167,1025,169,1028,171,172,173,174,1031,
        176,177,1030,1110,1169,181,182,183,1105,8470,1108,187,1112,1029,1109,1111
    }
    local map={}
    for b=128,255 do
        local n=b>=192 and b+848 or points[b-127]
        map[string.char(b)]=n<2048 and string.char(192+math.floor(n/64),128+n%64)
            or string.char(224+math.floor(n/4096),128+math.floor(n/64)%64,128+n%64)
    end
    u8=function(text) return (text:gsub('[\128-\255]',map)) end
end
hasUI=hasUI and imgui.ImBool and imgui.SwitchContext and true or false
if not hasUI then imgui={ImBool=function(b) return {v=b} end} end
local loaded={}
for _,name in ipairs({'storage','calculations','parsers','engine','scan','ui','dkjson'}) do
    local file,err=loadfile(getWorkingDirectory()..'\\MiningMAX\\'..name..'.lua')
    if not file then bootFailure('MiningMAX/'..name..'.lua',err);return end
    loaded[name]=file
end

-- MiningStats compatibility bridge.
local __msStatsLockPath = getWorkingDirectory() .. '\\MiningStatsInterop.lock'
local __msBusyLockPath = getWorkingDirectory() .. '\\MiningToolFixed_AllHouses.busy'
local __msBusyWritten = false
local __msBusySecond = -1

local function __msReadFreshLock(path, ttl)
    local f = io.open(path, 'r')
    if not f then return false end
    local stamp = tonumber(f:read('*l') or '')
    f:close()
    if not stamp then
        pcall(os.remove, path)
        return false
    end
    local age = os.time() - stamp
    if age >= 0 and age <= (ttl or 4) then return true end
    pcall(os.remove, path)
    return false
end

local function __msStatsBusy()
    return __msReadFreshLock(__msStatsLockPath, 4)
end

local function __msClearBusyLock()
    pcall(os.remove, __msBusyLockPath)
    __msBusyWritten = false
    __msBusySecond = -1
end

local function __msUpdateBusyLock(active, force)
    if not active then
        if __msBusyWritten then __msClearBusyLock() end
        return
    end
    local now = os.time()
    if not force and __msBusyWritten and __msBusySecond == now then return end
    local f = io.open(__msBusyLockPath, 'w')
    if f then
        f:write(tostring(now), '\n')
        f:close()
        __msBusyWritten = true
        __msBusySecond = now
    end
end

local A={root=getWorkingDirectory()..'\\config\\MiningMAX\\',empty={},rev=0}
A.dir=getWorkingDirectory()..'\\MiningMAX\\'
local function moduleFile(name)
    local file=assert(loaded[name])
    loaded[name]=nil
    return file()
end
A.store=moduleFile('storage')(moduleFile('dkjson'))
A.math=moduleFile('calculations')
A.parse=moduleFile('parsers')
local P=A.parse

if hasUI then
    imgui.SwitchContext()
    local st=imgui.GetStyle()
    st.WindowRounding=21;st.FrameRounding=9
    st.WindowPadding=imgui.ImVec2(0,0)
    st.ItemSpacing=imgui.ImVec2(0,0)
end

local cfg = {
    on = true,
    coolantPercents = 50,
    multiply = 1,
    theme = 1
}
local legacy=getWorkingDirectory()..'\\config\\[JF, F] Mining Tools [Fixed]\\config.json'
local configPath=getWorkingDirectory()..'\\config\\MiningMAX\\config.json'

local old,configStatus=A.store.load(configPath)
if configStatus=='missing' and doesFileExist(legacy) then old,configStatus=A.store.load(legacy) end
A.saved=old
if not P.finite(old.zoom,1,4) or old.zoom%1~=0 then old.zoom=2 end
old.debug=old.debug==true;old.compact=old.compact==true
for k in pairs(cfg) do if old[k]~=nil then cfg[k]=old[k] end end
A.cfg=cfg
A.cfgWarning=configStatus=='backup' or configStatus=='damaged'
if not doesDirectoryExist(getWorkingDirectory()..'\\config') then pcall(createDirectory,getWorkingDirectory()..'\\config') end
if not doesDirectoryExist(A.root:sub(1,-2)) then pcall(createDirectory,A.root:sub(1,-2)) end
cfg.on=cfg.on~=false
cfg.coolantPercents=math.max(1,math.min(99,math.floor(tonumber(cfg.coolantPercents) or 50)))
cfg.multiply=math.max(1,math.min(4,math.floor(tonumber(cfg.multiply) or 1)))
cfg.theme=tonumber(cfg.theme)==2 and 2 or 1
-- Notification threshold is separate from the user's existing refill action.
A.saved.warningAt=P.finite(A.saved.warningAt,1,99) and A.saved.warningAt or 30
local function save()
    for k,v in pairs(cfg) do A.saved[k]=v end
    A.saved.miningMaxVersion=6
    local ok,wrote=pcall(A.store.save,configPath,A.saved)
    if not ok or not wrote then
        A.cfgWarning=true
        print('[MiningMAX] config write failed: '..tostring(wrote))
    end
    if A.changed then A.changed() end
    return ok and wrote
end
A.save=save
function A.theme(n)
    cfg.theme=n;save()
end
local utils={}
function utils.addChat(s)
    if type(s)~='string' then return end
    -- SA-MP chat buffers are byte-limited. Split at words before sending locally.
    local prefix='{B5ACFF}MiningMAX  {F5F5F7}'
    local limit=143-#prefix
    while #s>limit do
        local head=s:sub(1,limit)
        local k=head:match('^.*()  |  ') or head:match('^.*() ') or limit+1
        if k<2 then k=limit+1 end
        sampAddChatMessage(prefix..s:sub(1,k-1),-1)
        s=s:sub(k):gsub('^%s*|?%s*','')
    end
    if #s>0 then sampAddChatMessage(prefix..s,-1) end
end
function utils.defaultHouseSpeed()
    return ({1,1.5,2,3})[cfg.multiply] or 1
end
local work = {
    on = false,
    mode = 1,
    needSkip = false,
    videocardMode = ""
}

local imgui_windows = {dialog=imgui.ImBool(false)}

local json_timer = {false, 0, 0, 0, 0, ''}
local scan={stage=nil,rows={},open=imgui.ImBool(false),requested=false,selected=nil,last=nil}
local tickScan, requestScan, setEnabled, tickHouseRecovery
local sampSendDialogResponsed, __closeWindow
local leaveListUntil=0

A.utils=utils;A.say=utils.addChat;A.work=work;A.scan=scan;A.windows=imgui_windows
A.imgui=imgui;A.u8=u8;A.busy=__msUpdateBusyLock
moduleFile('engine')(A)
moduleFile('scan')(A,sampev)
local function refreshRuntime()
    if not cfg.on then return end
    A.online()
    if A.uiState and A.uiState.saveAt and getGameTimer()-A.uiState.saveAt>250 then A.uiState.saveAt=nil;save() end
    if not sampIsLocalPlayerSpawned() then
        if work.on or scan.stage or json_timer[1] then A.cancel('Нет подключения',true) end
        return
    end
    if work.on and A.deadline and getGameTimer()-A.deadline>35000 then A.cancel('Операция остановлена по таймауту.');return end
    if (scan.stage or work.on or json_timer[1]) and (not A.busyChecked or getGameTimer()-A.busyChecked>=120) then
        A.busyChecked=getGameTimer()
        if __msStatsBusy() then A.cancel('Диалоги заняты MiningStats.',true);return end
    end
    tickScan(); tickHouseRecovery()
end
function main()
    repeat wait(0) until isSampAvailable()
    __msClearBusyLock()

    sampRegisterChatCommand('mon',function() setEnabled(true) end)
    sampRegisterChatCommand('moff',function() setEnabled(false) end)
    sampRegisterChatCommand('mstats',function() requestScan(false) end)

    sampRegisterChatCommand('mmax',function()
        if not hasUI then utils.addChat('Для панели нужен классический imgui. Сводка доступна по /mstats.');return end
        if not cfg.on then utils.addChat('Скрипт отключен. Введите /mon.');return end
        if work.on or json_timer[1] or scan.stage or scan.requested or imgui_windows.dialog.v or sampIsDialogActive() or not sampIsLocalPlayerSpawned() then
            utils.addChat('Закройте игровой диалог или завершите операцию.');return
        end
        A.online(true)
        scan.open.v=not scan.open.v
    end)
    utils.addChat(cfg.on and (hasUI and '/mstats  Сводка    /mmax  Панель' or '/mstats  Сводка    Для панели нужен классический imgui.') or 'Выключен. /mon - включить')
    if A.cfgWarning then utils.addChat('Предупреждение при восстановлении настроек. Сохранена резервная версия, если она доступна.') end
    while true do wait(0)
        local ok,err=pcall(refreshRuntime)
        if not ok then
            if not A.lastError or os.time()-A.lastError>5 then print('[MiningMAX] '..tostring(err)); A.lastError=os.time() end
            A.cancel('Ошибка обработки. Подробности в moonloader.log.',true)
        end
        __msUpdateBusyLock(cfg.on and (work.on or scan.stage~=nil), false)
        imgui.Process = cfg.on and (imgui_windows.dialog.v or scan.open.v)
        
        if cfg.on and json_timer[1] then
            if getGameTimer()-json_timer[2]>=125 then
                json_timer[2] = getGameTimer()
                json_timer[1] = false
                if json_timer[7] then
                    A.markPayment(A.allHouses.active and 'houses' or 'farm',A.paymentHouse,A.paymentSlot)
                end
                A.sending=true
                local sent,res=pcall(sampSendDialogResponse,json_timer[3], json_timer[4], json_timer[5] or 0, json_timer[6] or "")
                A.sending=false
                if not sent or res==false then A.cancel('Не удалось ответить на диалог.') end
            end
        end
    end
end

local __imDialogData = {
    id = 25565,
    title = "Dialog",
    videocards = {},
    selectedVideocard = -1
}

local allHouses = {
    active = false,
    mode = 0,
    currentHouse = nil,
    awaitingHouseList = false,
    visited = {}
}

local getHouseNumber, finishAllHouses, goToHouseList
local cryptoAnalysys
A.dialog=__imDialogData;A.allHouses=allHouses
local plain=P.clean
local function checkerStatus(s,mode)
    local low=P.lower(s)
    if mode==3 then return low:find('на паузе',1,true) and (P.cool(s) or 0)>0 end
    return low:find('работает',1,true) and not low:find('не работает',1,true)
end
local workLauncher = (function()
    local self = {}

    local checkers = {
        [1]=function(v) return checkerStatus(v[2],work.mode) end,
        [2]=function(v) return P.canCollect(v[2]) end,
        [3]=function(v) return (P.cool(v[2]) or 101)<=cfg.coolantPercents end
    }
    function self.handleVideocardAction(mode, checkFunction, successMessage)
        if work.on or scan.stage or scan.requested or json_timer[1] or __msStatsBusy() then
            if allHouses.active and not work.on then allHouses.active=false end
            return
        end
        A.previousDialog=nil; A.repeatDialog=0; A.steps=0; A.newOperation(mode)
        work.on = true
        __msUpdateBusyLock(true, true)
        work.mode = mode
        work.needSkip = false
        for k, v in ipairs(__imDialogData.videocards) do
            if checkers[checkFunction](v) then
                sampSendDialogResponsed(__imDialogData.id, 1, v[1])
                return
            end
        end
        if allHouses.active and allHouses.mode == mode then
            goToHouseList(__imDialogData.id, __imDialogData.title)
            return
        end
        work.on = false
        utils.addChat(successMessage)
    end

    return self
end)()
local emptyFarmNotice=P.absence
local function startAll(mode)
    allHouses.active=true; allHouses.mode=mode; allHouses.currentHouse=getHouseNumber(__imDialogData.title)
    allHouses.awaitingHouseList=false; allHouses.visited={}
    if allHouses.currentHouse then allHouses.visited[allHouses.currentHouse]=true end
    if mode==1 then cryptoAnalysys.btc=0; cryptoAnalysys.asc=0 end
    workLauncher.handleVideocardAction(mode,mode==1 and 2 or 1,'Операция завершена.')
end
A.actions=function(mode,all)
    if work.on or scan.stage or scan.requested or json_timer[1] or __msStatsBusy() then return end
    if all then
        if not P.house(__imDialogData.title) then utils.addChat('Откройте дом через /flashminer для обхода всех домов.');return end
        return startAll(mode)
    end
    if mode==2 and P.house(__imDialogData.title) then return end
    local names={'Нечего забирать.','Охлаждение не требуется.','Все карты включены или нет жидкости.','Все карты выключены.'}
    workLauncher.handleVideocardAction(mode,({2,3,1,1})[mode],names[mode])
end
A.choose=function(id)
    if id and id>=0 and not work.on and not json_timer[1] then
        sampSendDialogResponsed(__imDialogData.id,1,id);imgui_windows.dialog.v=false
    end
end
A.close=function() if not work.on then __closeWindow(true) end end
A.scanNow=function(show) requestScan(show) end
if hasUI then
    local okUI,ui=pcall(moduleFile('ui'),A)
    if okUI then A.ui=ui else hasUI=false;print('[MiningMAX] '..tostring(ui)) end
end
function imgui.OnDrawFrame()
    if not hasUI or not cfg.on or not (scan.open.v or imgui_windows.dialog.v) then return end
    A.ui.draw()
end
function __closeWindow(bool)
    sampSendDialogResponsed(__imDialogData.id, 0)
    imgui_windows.dialog.v = false

end

local needReturnToMainWindow = false
cryptoAnalysys = {
    btc = 0,
    asc = 0
}

A.sum=cryptoAnalysys
getHouseNumber=P.house
function A.cancel(reason,silent)
    local active=work.on or scan.stage or scan.requested
    work.on=false;work.needSkip=false;work.videocardMode=''
    json_timer[1]=false
    A.scanStop(not silent or reason==nil,not silent)
    scan.open.v=false;imgui_windows.dialog.v=false
    needReturnToMainWindow=false;leaveListUntil=0
    A.pending=nil;A.manualPay=nil;A.paymentSlot=nil;A.paymentHouse=nil
    cryptoAnalysys.btc=0;cryptoAnalysys.asc=0
    A.deadline=nil
    if A.resetHouses then A.resetHouses() end
    __msClearBusyLock()
    if active and reason then A.log('cancel'); if not silent then utils.addChat(reason) end end
end
local function resetAllHouses()
    allHouses.active = false
    allHouses.mode = 0
    allHouses.currentHouse = nil
    allHouses.awaitingHouseList = false
    allHouses.visited = {}
    allHouses.waitingCard=nil; allHouses.reopenAt=nil; allHouses.reopenDeadline=nil
end
A.resetHouses=resetAllHouses
finishAllHouses = function()
    local mode = allHouses.mode
    resetAllHouses()
    work.on = false
    imgui_windows.dialog.v = false

    if mode == 1 then
        if cryptoAnalysys.btc > 0 or cryptoAnalysys.asc > 0 then
            utils.addChat("Забрали: {99ff99}"..cryptoAnalysys.btc.." BTC {ffffff}| {FFF0B3}"..cryptoAnalysys.asc..' ASC{ffffff}.')
            cryptoAnalysys.btc = 0
            cryptoAnalysys.asc = 0
        else utils.addChat('Обход завершён. Подтверждённых сборов нет.') end
    elseif mode == 3 then
        utils.addChat('Обход завершён. Обновите сводку командой /mstats.')
    end
end

goToHouseList = function(dialogId, title)
    local house = getHouseNumber(title)
    if house then
        allHouses.currentHouse = house
        allHouses.visited[house] = true
    end
    allHouses.awaitingHouseList = true
    allHouses.waitingCard=nil; allHouses.reopenAt=nil; allHouses.reopenDeadline=nil
    allHouses.reopenAt=getGameTimer();allHouses.reopenDeadline=os.time()+10
    imgui_windows.dialog.v = false
    sampSendDialogResponsed(dialogId, 0)
end

requestScan=function(show)
    if not cfg.on then utils.addChat('Скрипт отключен. Введите /mon.'); return end
    if work.on or allHouses.active or json_timer[1] then utils.addChat('Дождитесь окончания операции.'); return end
    if scan.stage or scan.requested then utils.addChat('Проверка уже идёт. Esc для отмены.');return end
    if not sampIsLocalPlayerSpawned() then utils.addChat('Дождитесь появления персонажа.');return end
    if sampIsDialogActive() then utils.addChat('Сначала закройте игровой диалог.');return end
    A.online(true)
    if show then scan.open.v=true end
    if imgui_windows.dialog.v then
        local house=getHouseNumber(__imDialogData.title)
        __closeWindow(false)
        if house then leaveListUntil=os.time()+3 end
    end
    scan.requested=true; scan.requestDeadline=os.time()+20; scan.error=nil
    if not show then utils.addChat('Проверяю фермы...  Esc для отмены.') end
end
setEnabled=function(enabled)
    if cfg.on~=enabled then
        -- Cancel queued responses before disabling. Never send new actions while disabled.
        local wasDialog=imgui_windows.dialog.v and not work.on and not scan.stage
        if wasDialog and not json_timer[1] then sampSendDialogResponse(__imDialogData.id,0,0,'') end
        A.cancel(nil,true)
        if A.db then A.log(enabled and 'join' or 'leave') end
        A.check=nil
        cfg.on=enabled
        A.snap=nil;scan.last=nil;A.localRow=nil; A.uiState=nil
        if A.p then A.p.btc=nil;A.p.asc=nil end
        save()
    end
    utils.addChat(enabled and 'Скрипт включён.' or 'Скрипт отключён.')
end
tickScan=function()
    if scan.stage then A.tickScan();return end
    if not scan.requested then return end
    if os.time()>scan.requestDeadline then A.abortScan('Закройте игровые окна и повторите /mstats.');return end
    if not sampIsLocalPlayerSpawned() or work.on or allHouses.active or json_timer[1] or leaveListUntil>os.time()
        or imgui_windows.dialog.v or sampIsDialogActive() or sampIsChatInputActive() or isPauseMenuActive() or __msStatsBusy() then return end
    A.beginScan()
end
tickHouseRecovery=function()
    if not allHouses.active then return end
    if allHouses.waitingCard and os.time()>allHouses.waitingCard then
        allHouses.waitingCard=nil; allHouses.awaitingHouseList=true
        allHouses.reopenAt=getGameTimer(); allHouses.reopenDeadline=os.time()+8
        utils.addChat('Дом '..tostring(allHouses.currentHouse)..': нет ответа, пропускаю.')
    end
    if allHouses.reopenAt then
        if os.time()>allHouses.reopenDeadline then
            resetAllHouses(); work.on=false; utils.addChat('Обход остановлен: список домов не открылся.'); return
        end
        if getGameTimer()-allHouses.reopenAt>=900 and not sampIsDialogActive() and not sampIsChatInputActive() and not isPauseMenuActive() and not json_timer[1] then
            allHouses.reopenAt=nil; allHouses.reopenDeadline=os.time()+15; sampSendChat('/flashminer')
        end
    elseif allHouses.awaitingHouseList and allHouses.reopenDeadline and os.time()>allHouses.reopenDeadline then
        resetAllHouses(); work.on=false; utils.addChat('Обход остановлен: список домов не открылся.')
    end
end

function sampev.onShowDialog(id, style, title, button1, button2, text, placeholder)
    if not cfg.on or type(title)~='string' or type(text)~='string' then return end
    if not sampIsLocalPlayerSpawned() then return end
    if json_timer[1] and not work.on then
        json_timer[1]=false
        if scan.requested then A.abortScan('Открыт другой диалог.') end
    end
    if not A.db and sampIsLocalPlayerSpawned() then A.online(true) end
    if scan.stage then
        local ok,handled=pcall(A.scanDialog,id,style,title,button1,button2,text)
        if not ok then
            print('[MiningMAX] '..tostring(handled))
            A.abortScan('Ошибка чтения диалога. Подробности в moonloader.log.')
        elseif handled then return false end
        return
    end
    if not hasUI then return end
    if leaveListUntil>os.time() and id==7238 then
        leaveListUntil=0; sampSendDialogResponsed(id,0); return false
    end
    if __msStatsBusy() then
        if work.on then A.cancel('Управление передано MiningStats.'); return end
        json_timer[1] = false
        imgui_windows.dialog.v = false
        needReturnToMainWindow = false
        return
    end

    
    title=plain(title)
    if A.db and not work.on and P.quoteWindow(title,text) then
        local price=P.price(title,text)
        if price then A.price('btc',price,'game',P.marketFactor(title,text)) end
    end
    local isCards=P.cardsTitle(title)
    local isShelf=title:gsub('%-',''):find('Стойка №%d+ | Полка №%d+')
    local isFluid=title:find('Выберите тип жидкости',1,true)
    local isPay=title:find('Вывод прибыли видеокарты',1,true)
    A.manualPay=isPay and not work.on and id or nil
    if isShelf then
        local r,s=P.slot(title)
        A.paymentSlot=(r or 'u')..'-'..(s or 'u')
        if A.localRow then
            for _,c in ipairs(A.localRow.cards) do
                if c.slot==s and c.rack==r then A.paymentSlot=c.key;break end
            end
        end
    end
    if isCards then A.paymentHouse=P.house(title);A.paymentSlot=nil end
    if not isCards and not isShelf and not isPay and not isFluid and not work.on then A.paymentHouse=nil;A.paymentSlot=nil end
    if not work.on and scan.open.v then scan.open.v=false end
    if work.on and json_timer[1] then
        if id==json_timer[3] and A.previousDialog==tostring(id)..':'..title..':'..text then return false end
        A.cancel('Появилось новое окно до отправки ответа. Операция отменена.');return
    end
    if work.on then
        A.steps=(A.steps or 0)+1
        if A.steps>3000 then A.cancel('Превышено число переходов. Проверьте состояние фермы.');return end
        A.touch()
        local signature=tostring(id)..':'..title..':'..text
        if A.previousDialog==signature then A.repeatDialog=(A.repeatDialog or 0)+1 else A.repeatDialog=0 end
        A.previousDialog=signature
        if A.repeatDialog>2 then A.cancel('Повтор одного окна. Проверьте состояние в игре.');return end
    end
    if allHouses.active and allHouses.waitingCard then
        if id==7238 then
            allHouses.waitingCard=nil; allHouses.awaitingHouseList=true
        elseif not isCards and emptyFarmNotice(title..' '..text) then
            goToHouseList(id,nil); allHouses.reopenAt=getGameTimer(); allHouses.reopenDeadline=os.time()+8; return false
        end
    end
    if work.on and not (isCards or isShelf or (isFluid and work.mode==2) or (isPay and work.mode==1)
        or (id==7238 and allHouses.active and allHouses.awaitingHouseList)) then
        A.cancel('Операция отменена. Открыто другое игровое окно.');return
    end
    if isCards and allHouses.active and allHouses.currentHouse and P.house(title)~=allHouses.currentHouse then
        A.cancel('Операция отменена. Изменился номер дома.');return
    end
    if needReturnToMainWindow then
        local a = title:gsub("%-","")
        if a:find("Стойка №%d+ | Полка №%d+") or a:find("Выберите тип жидкости") then
            sampSendDialogResponsed(id, 0)
            return false
        end
    end

    if isCards then
        needReturnToMainWindow = false
        if not cfg.on then return end
        __imDialogData.id = id
        __imDialogData.title = title
        if allHouses.active then
            allHouses.waitingCard=nil; allHouses.reopenAt=nil; allHouses.reopenDeadline=nil
            local house = getHouseNumber(title)
            if house then
                allHouses.currentHouse = house
                allHouses.visited[house] = true
            end
            allHouses.awaitingHouseList = false
        end
        __imDialogData.videocards = {}
        __imDialogData.selectedVideocard = -1

        local listboxId=style==5 and -1 or 0
        for line in text:gmatch('[^\r\n]+') do
            local lower=P.lower(line)
            if listboxId>=0 and (lower:find('^%s*полка') or lower:find('^%s*стойка%s*№?%s*%d+.-полка')) then
                table.insert(__imDialogData.videocards,{listboxId,line})
                if __imDialogData.selectedVideocard==-1 then __imDialogData.selectedVideocard=listboxId end
            end
            listboxId=listboxId+1
        end
        A.localFarm(title,__imDialogData.videocards)
        if #__imDialogData.videocards==0 and not emptyFarmNotice(text) and not allHouses.active then
            A.cancel('Список карт не распознан. Оставлено игровое окно.');return
        end
        if allHouses.active and #__imDialogData.videocards==0 then
            if not emptyFarmNotice(text) then utils.addChat('Дом '..tostring(allHouses.currentHouse)..' не распознан, пропускаю.') end
            goToHouseList(id,title); allHouses.reopenAt=getGameTimer(); allHouses.reopenDeadline=os.time()+8; return false
        end
        imgui_windows.dialog.v = true

        if not work.on then
            return false
        end
    else
        if not work.on then imgui_windows.dialog.v = false end
    end

    if allHouses.active and allHouses.awaitingHouseList and id==7238 then
        allHouses.waitingCard=nil; allHouses.reopenAt=nil; allHouses.reopenDeadline=nil
        local entries=P.houseEntries(text,style)
        if #entries==0 then
            A.cancel('Не удалось распознать дома. Проверьте игровой список.');return
        end
        local nextRow
        for _,entry in ipairs(entries) do
            if entry.skip then allHouses.visited[entry.id]=true
            elseif not allHouses.visited[entry.id] and not nextRow then nextRow=entry end
        end
        if nextRow then
            allHouses.currentHouse=nextRow.id
            allHouses.visited[nextRow.id]=true
            allHouses.awaitingHouseList=false
            allHouses.waitingCard=os.time()+8
            sampSendDialogResponsed(id,1,nextRow.index,nextRow.raw)
        else
            sampSendDialogResponsed(id,0)
            finishAllHouses()
        end
        return false
    end

    if not work.on then return end

    local function deactivateScript(message, needOff)
        if needOff then imgui_windows.dialog.v = false end
        if allHouses.active then resetAllHouses() end
        work.on = false
        utils.addChat(message)
    end

    local function findLineAndRespond(pattern, checkFunc, listboxId)
        for line in string.gmatch(text, "[^\r\n]+") do
            if listboxId>=0 and plain(line):find(pattern) and checkFunc(plain(line)) then
                sampSendDialogResponsed(id, 1, listboxId, line)
                return true
            end
            listboxId = listboxId + 1
        end
        return false
    end

    if work.mode == 1 then
        if isCards then
            if not findLineAndRespond('.',function(line)
                return P.lower(line):find('полка') and P.canCollect(line)
            end,style==5 and -1 or 0) then
                if allHouses.active and allHouses.mode == 1 then
                    goToHouseList(id, title)
                    return false
                end
                work.on=false
                if cryptoAnalysys.btc==0 and cryptoAnalysys.asc==0 then utils.addChat('Нет целых монет для сбора.') end
                if cryptoAnalysys.btc > 0 or cryptoAnalysys.asc > 0 then
                    utils.addChat("Забрали: {99ff99}"..cryptoAnalysys.btc.." BTC {ffffff}| {FFF0B3}"..cryptoAnalysys.asc..' ASC{ffffff}.')
                    cryptoAnalysys.btc = 0
                    cryptoAnalysys.asc = 0
                end
            end
    
        elseif title:gsub("%-",""):find("Стойка №%d+ | Полка №%d+") then
            if not findLineAndRespond('.',function(line)
                local x=P.lower(line)
                return (x:find('выве') or x:find('вывод') or x:find('забрать') or x:find('снять') or x:find('собрать')) and P.canCollect(line)
            end,style==5 and -1 or 0) then
                sampSendDialogResponsed(id, 0)
            end
        elseif title:find('Вывод прибыли видеокарты') then
            sampSendDialogResponsed(id,1,nil,nil,true)
        end

    elseif work.mode == 2 then

        if isCards then
            if title:find('%(дом') then 
                deactivateScript("Режим охлаждения работает только в ручном режиме. Не в /flashminer. Скрипт деактивирован.", true) 
                return 
            end            

            if not findLineAndRespond('.',function(line)
                return P.lower(line):find('полка') and (P.cool(line) or 101)<=cfg.coolantPercents
            end,style==5 and -1 or 0) then
                deactivateScript("Охлаждение не требуется.")
            end

        elseif title:gsub("%-",""):find("Стойка №%d+ | Полка №%d+") then
            if work.needSkip then
                sampSendDialogResponsed(id, 0)
                work.needSkip = false
                return false
            end

            if not findLineAndRespond('Залить охлаждающую жидкость', function() return true end, 0) then
                sampSendDialogResponsed(id, 0)
            else
                work.videocardMode = ""
                if text:find("BTC") then
                    work.videocardMode = "btc"
                elseif text:find("ASC") then
                    work.videocardMode = "asc"
                end
            end

        elseif title:find('Выберите тип жидкости') then
            local fluidType = "None"
            if work.videocardMode == 'btc' then
                fluidType = "для видеокарты"
            elseif work.videocardMode == 'asc' then
                fluidType = "Охлаждающая жидкость для Arizona Video Card"
            end
            if not findLineAndRespond(fluidType, function(line) -- Охлаждающая жидкость для видеокарты	{CCCCCC}[ 15 ]
                return (tonumber(line:match("%[ (%d+) %]")) or 0) > 0
            end, style==5 and -1 or 0) then
                deactivateScript("Скрипт деактивирован. Нет охлаждающей жидкости.", false)
                sampSendDialogResponsed(id, 0)
                needReturnToMainWindow = true
            end
            work.needSkip = true
        end

    elseif work.mode == 3 or work.mode == 4 then

        if isCards then           

            if not findLineAndRespond('.',function(line)
                return P.lower(line):find('полка') and checkerStatus(line,work.mode)
            end,style==5 and -1 or 0) then
                if allHouses.active and allHouses.mode == 3 then
                    goToHouseList(id, title)
                    return false
                end
                deactivateScript("Работа не требуется, или в видеокартах нет охл. жидкости.")
            end

        elseif title:gsub("%-",""):find("Стойка №%d+ | Полка №%d+") then
            if not findLineAndRespond(work.mode==3 and "Запустить видеокарту" or "Остановить видеокарту", function() return true end, 0) then
                sampSendDialogResponsed(id, 0)
            end
        end
    end
    if json_timer[1] or isCards then return false end
end

function onScriptTerminate(script,quitGame)
    if script==thisScript() then
        if scan.stage and not quitGame then pcall(A.scanStop,true) end
        if A.uiState and A.uiState.saveAt then save() end
        __msClearBusyLock()
        if A.db and cfg.on then A.log('leave') end
        if A.ui then pcall(A.ui.release) end
    end
end
function sampev.onSendDialogResponse(id,button,listboxId,input)
    if cfg.on and not work.on and not scan.stage and id==A.manualPay and button==1 and not A.sending then
        A.markPayment('manual',A.paymentHouse,A.paymentSlot)
        A.manualPay=nil
    end
end

function sampev.onServerMessage(color,text)
    if not cfg.on or type(text)~='string' then return end
    if scan.stage then A.scanMessage(text) end
    if allHouses.active and allHouses.waitingCard and not json_timer[1] and emptyFarmNotice(text)
        and (not P.house(text) or P.house(text)==allHouses.currentHouse) then
        allHouses.waitingCard=nil; allHouses.awaitingHouseList=true
        allHouses.reopenAt=getGameTimer(); allHouses.reopenDeadline=os.time()+8
        return
    end
    local coin,amount=P.withdrawal(text)
    if coin then
        local accepted=A.payment(coin,amount)
        if work.on and work.mode==1 and accepted and A.pending then return false end
        return
    end
    if not work.on then return end
    if text:find('^Вам был добавлен предмет') and work.mode==1 and (text:find('BTC') or text:find('ASC')) then
        return false
    elseif text:find("^%[Ошибка%] {ffffff}Чтобы запустить видеокарту в работу") then
        if allHouses.active then resetAllHouses() end
        work.on = false
        lua_thread.create(function() wait(0) __closeWindow(true) end)
    end
end

sampSendDialogResponsed=function(dialogId,button,list,text,payment)
    if not cfg.on then return end
    if json_timer[1] then
        if json_timer[3]==dialogId and json_timer[4]==button and json_timer[5]==(list or 0) then return end
        A.cancel('Операция отменена из-за конфликта диалогов.'); return
    end
    text=text or ''
    if #text>255 then text=plain(text:match('^[^\t]*')):sub(1,255) end
    json_timer={true,getGameTimer(),dialogId,button,list or 0,text,payment}
end
local function findCardIndexById(videocards, id)
    for index, card in ipairs(videocards) do
        if card[1] == id then
            return index
        end
    end
    return nil
end
function onWindowMessage(msg, wparam, lparam)
    if not cfg.on then return end
    if A.ui and A.ui.key(msg,wparam) then return end
    if sampIsChatInputActive() or isPauseMenuActive() then return end
    if msg==0x101 and wparam==0x1B and (work.on or scan.stage or scan.requested) then
        consumeWindowMessage(true,false); A.cancel('Операция отменена.'); return
    end
    if sampIsChatInputActive() or sampIsDialogActive() then return end
    if scan.open.v then
        if msg==0x101 and wparam==0x1B then consumeWindowMessage(true,false); scan.open.v=false end
        return
    end
    if not work.on and imgui_windows.dialog.v and not json_timer[1] and not isPauseMenuActive() then
        if msg == 0x101 or msg == 0x100 then 
            if msg == 0x101 and wparam == 0x1B then
                consumeWindowMessage(true, false)
                __closeWindow(false)
            elseif msg == 0x101 and wparam == 0x0D and __imDialogData.selectedVideocard>=0 then
                consumeWindowMessage(true, false)
                sampSendDialogResponsed(__imDialogData.id, 1, __imDialogData.selectedVideocard)
                imgui_windows.dialog.v = false
            end
            if msg == 0x100 and (wparam == 0x26 or wparam == 0x28) then
                consumeWindowMessage(true, false)
                if wparam == 0x26 then
                    local currentIndex = findCardIndexById(__imDialogData.videocards, __imDialogData.selectedVideocard)
                    if currentIndex then
                        currentIndex = currentIndex - 1
                        if currentIndex < 1 then
                            currentIndex = #__imDialogData.videocards
                        end
                        __imDialogData.selectedVideocard = __imDialogData.videocards[currentIndex][1]
                    end
                elseif wparam == 0x28 then
                    local currentIndex = findCardIndexById(__imDialogData.videocards, __imDialogData.selectedVideocard)
                    if currentIndex then
                        currentIndex = currentIndex + 1
                        if currentIndex > #__imDialogData.videocards then
                            currentIndex = 1
                        end
                        __imDialogData.selectedVideocard = __imDialogData.videocards[currentIndex][1]
                    end
                end               
            end
        end
    end
end
