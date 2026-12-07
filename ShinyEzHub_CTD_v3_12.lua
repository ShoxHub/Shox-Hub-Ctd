-- ShinyEz Hub | Cameraman TD + Toilet TD + Smart Learn | v3.12
pcall(function() getgenv().ShinyEzOff() end)
local HS,UIS,TS,RS=game:GetService("HttpService"),game:GetService("UserInputService"),game:GetService("TweenService"),game:GetService("RunService")
local lp=game:GetService("Players").LocalPlayer
local G=getgenv()
local DIR="ShinyEzHub"
local GAME={sub="MACRO SUITE",foot="Macro Suite  |  v3.12"} -- wird nach dem Start anhand des Spielnamens gesetzt (nur Anzeige)
local MDIR=DIR.."/music" -- Intro-Datei (.mp3/.ogg) hier oder direkt in ShinyEzHub/ ablegen
pcall(makefolder,DIR)
pcall(makefolder,MDIR)
-- Einmalige Uebernahme aus dem alten Ordner (Slots, Einstellungen, gelernte Remotes, Intro-Musik)
pcall(function()
  local OLD="Shox".."Hub"
  if isfolder(OLD) and not isfile(DIR.."/.migrated") then
    for _,pair in ipairs({{OLD,DIR},{OLD.."/music",MDIR}}) do
      if isfolder(pair[1]) then
        for _,f in ipairs(listfiles(pair[1])) do
          local n=f:match("[^/\\]+$")
          if n and isfile(f) and not isfile(pair[2].."/"..n) then writefile(pair[2].."/"..n,readfile(f)) end
        end
      end
    end
    writefile(DIR.."/.migrated","1")
  end
end)
-- Intro-Song wird beim ersten Start automatisch geladen und in ShinyEzHub/music/ gespeichert (nur einmal, danach lokal).
local K={
  IGNORE={}, -- nie aufnehmen: K.IGNORE["RemoteName"]=true
  SKIPB={"towerui","slots","jumpbutton"}, -- beim Abspielen ueberspringen
  DEDUP=0.05,
  ADDS={TowerAdd=true}, -- Platzier-Remotes (weitere Namen fuer andere Spiele hier eintragen)
  USE={TowerUpgrade=true,TowerSell=true},
  NEAR=12,
  GP="^%x+%-%x+%-%x+%-%x+%-%x+$",
  LRN={add={},use={}}, -- live gelernte Remote-Namen (Smart Learn), pro Game gespeichert
  TRY={},
  TC=nil, -- gelernter Tower-Container (Pfad), wenn die Tower-Ids keine GUIDs sind
  pend=0 -- laufende Tower-Id-Suchen (Record-Stop wartet darauf)
}
-- Remoter: laeuft still im Hintergrund (immer an, ohne Menue/Fenster), lernt Remotes automatisch, pro Game gespeichert (ShinyEzHub/remoter_<GameId>.json)
local RM={on=true,map=setmetatable({},{__mode="k"}),byKey={},list={},nlist=0,busy=0,calls=0,last=0,sdirty=false}
local SCALES,SNAME,TRANS={0.85,1,1.2},{"S","M","L"},{0,0.2,0.4}
K.VOLS={0.3,0.6,1} -- Intro-Lautstaerke
local cfg={ver=0,theme="Turkey",scale=2,trans=1,intro=true,lag=false,slot=1,ap=false,dev=false,names={},st={runs=0,time=0,rt=0}}
do
  local ok,j=pcall(function() return HS:JSONDecode(readfile(DIR.."/settings.json")) end)
  if ok and type(j)=="table" then for k,v in pairs(j) do cfg[k]=v end end
  cfg.gap,cfg.moves,cfg.vol=nil,nil,nil
  cfg.theme=({Schwarz="Black",["Weiß"]="White"})[cfg.theme] or cfg.theme
  if cfg.ver~=22 then cfg.ver=22 cfg.theme="Turkey" end -- v3.0: Turkey wird einmalig als Standard gesetzt
  if not SCALES[cfg.scale] then cfg.scale=2 end
  if not TRANS[cfg.trans] then cfg.trans=1 end
  cfg.intro=cfg.intro~=false
  if cfg.introM~=1 and cfg.introM~=2 and cfg.introM~=3 then cfg.introM=cfg.intro and 1 or 3 end -- 1=On, 2=Once (nur beim ersten Start pro Executor-Session), 3=Off
  cfg.intro=cfg.introM~=3
  if cfg.ivol~=1 and cfg.ivol~=2 and cfg.ivol~=3 then cfg.ivol=2 end
  cfg.lag=cfg.lag==true
  cfg.ap=cfg.ap==true
  cfg.dev=cfg.dev==true
  if cfg.mode~="claude" then cfg.mode="shiny" end -- Look-Modus: shiny = ShinyEz Mode, claude = Claude Mode
  cfg.ctheme=({Clay="Sonnet 5.5",Ink="Opus 5.5",Paper="Haiku 5.5",Sand="Ivory",Moss="Fable 5.2",Dusk="Mythos"})[cfg.ctheme] or cfg.ctheme -- alte Namen -> neue Namen
  if type(cfg.ctheme)~="string" then cfg.ctheme="Sonnet 5.5" end -- gewaehltes Theme im Claude Mode
  cfg.auto=nil
  if type(cfg.names)~="table" then cfg.names={} end
  if type(cfg.st)~="table" then cfg.st={} end
  cfg.st.runs=tonumber(cfg.st.runs) or 0
  cfg.st.time=tonumber(cfg.st.time) or 0
  cfg.st.rt=tonumber(cfg.st.rt) or cfg.st.time -- rt = Zeit nur der fertigen Runs (fuer den Durchschnitt)
  if type(cfg.slot)~="number" or cfg.slot<1 or cfg.slot>5 or cfg.slot%1~=0 then cfg.slot=1 end
end
local function saveCfg() pcall(function() writefile(DIR.."/settings.json",HS:JSONEncode(cfg)) end) end -- JSONEncode MUSS in der pcall stehen (NaN/ungueltige Werte)
K.GID=(game.GameId~=0 and game.GameId) or game.PlaceId
K.LFILE=DIR.."/learned_"..tostring(K.GID)..".json"
function K.saveLrn()
  local a,u={},{}
  for n in pairs(K.LRN.add) do a[#a+1]=n end
  for n in pairs(K.LRN.use) do u[#u+1]=n end
  pcall(function() writefile(K.LFILE,HS:JSONEncode({add=a,use=u,tc=K.TC})) end)
end
K.BFILE=DIR.."/learned_"..tostring(K.GID)..".bak.json"
function K.bakN() -- Anzahl gesicherter gelernter Remotes + Inhalt
  local ok,j=pcall(function() return HS:JSONDecode(readfile(K.BFILE)) end)
  if ok and type(j)=="table" then return (type(j.add)=="table" and #j.add or 0)+(type(j.use)=="table" and #j.use or 0),j end
  return 0
end
function K.lrnCount()
  local n=0
  for _ in pairs(K.LRN.add) do n+=1 end
  for _ in pairs(K.LRN.use) do n+=1 end
  return n
end
K.bn=K.bakN()
do
  local ok,j=pcall(function() return HS:JSONDecode(readfile(K.LFILE)) end)
  if ok and type(j)=="table" then
    if type(j.add)=="table" then for _,n in ipairs(j.add) do if type(n)=="string" then K.ADDS[n]=true K.LRN.add[n]=true end end end
    if type(j.use)=="table" then for _,n in ipairs(j.use) do if type(n)=="string" then K.USE[n]=true K.LRN.use[n]=true end end end
    if type(j.tc)=="table" and #j.tc>1 then K.TC=j.tc end -- {"Workspace"} (1 Eintrag) waere der ganze Workspace -> verwerfen
  end
end
local function sname(n) return cfg.names[tostring(n)] or "" end
function K.cut(s,n) local c=utf8.len(s) and utf8.offset(s,n+1) return s:sub(1,c and c-1 or n) end
local rec,play,t0,steps,miss,slot,rlog=false,false,0,{},0,cfg.slot,{}
local lastK,lastT=nil,0
local idmap={}
local idloc
local alive,gen=true,0
local runI,runT0,runTot=0,nil,0
local waitEnd=false
local filled={}
local conns={}
local bconns={} -- Button-Verbindungen (hookBtn): werden beim Entfernen des Buttons getrennt
local introS,introG
local function on(sig,fn) local c=sig:Connect(fn) conns[#conns+1]=c return c end
local function mmss(x) x=math.floor(x) return string.format("%d:%02d",x//60,x%60) end
local function isIn(i) return i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 end
-- gehoert dieses Input-Ende zum Input, der den Drag gestartet hat? (Touch: exakt dasselbe Input-Objekt, sonst beendet jeder andere Finger den Drag)
local function sameIn(i,d)
  if i==d then return true end
  return d.UserInputType~=Enum.UserInputType.Touch and i.UserInputType==d.UserInputType
end
local function rname() local t={} for i=1,10 do t[i]=string.char(math.random(97,122)) end return table.concat(t) end

-- Anti-AFK (fest eingebaut): Idled-Verbindungen aus + VirtualUser-Klick + echte Input-Events (Maus + Taste ueber VirtualInputManager, nur ohne Touchscreen)
-- + Mini-Bewegung des Charakters (Sprung und kurzer Schritt hin und zurueck) alle ca. 18-28 s
pcall(function() for _,c in pairs(getconnections(lp.Idled)) do c:Disable() end end)
local VU=game:GetService("VirtualUser")
local VIM
pcall(function() VIM=game:GetService("VirtualInputManager") end)
local function nudge()
  pcall(function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end)
  if VIM and not UIS.TouchEnabled then -- am Handy wuerde Maus/Taste den Joystick ausblenden
    pcall(function()
      local v=workspace.CurrentCamera.ViewportSize
      VIM:SendMouseMoveEvent(v.X/2+math.random(-6,6),v.Y/2+math.random(-6,6),game)
      VIM:SendKeyEvent(true,Enum.KeyCode.RightControl,false,game)
      task.wait(0.05)
      VIM:SendKeyEvent(false,Enum.KeyCode.RightControl,false,game)
    end)
  end
  pcall(function()
    local ch=lp.Character
    local h=ch and ch:FindFirstChildOfClass("Humanoid")
    local r=ch and ch:FindFirstChild("HumanoidRootPart")
    if h and r and h.Health>0 and not h.SeatPart then
      -- Move()/Jump werden vom Roblox-ControlModule jeden Frame ueberschrieben -> echter Sprung ueber State + kleiner Schritt per CFrame
      pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end)
      r.CFrame=r.CFrame*CFrame.new(0.8,0,0)
      task.wait(0.15)
      if r.Parent then r.CFrame=r.CFrame*CFrame.new(-0.8,0,0) end -- relativ zurueck: kein Rubberband
    end
  end)
end
on(lp.Idled,nudge)
K.inT=os.clock() -- letzte echte Eingabe: waehrend du selbst spielst, keine Zufalls-Spruenge/-Schritte
on(UIS.InputBegan,function() K.inT=os.clock() end)
task.spawn(function()
  while alive do
    task.wait(18+math.random()*10)
    if not alive then break end
    if os.clock()-K.inT>=12 then nudge() end
  end
end)

-- Anti-Kick (fest eingebaut): blockt lp:Kick() vom Client aus (Namecall-Hook + hookfunction)
-- Serverseitige Kicks/Bans (Anti-Cheat des Spiels) kann kein Client-Skript verhindern.
G.ShinyEzAK=true
if not G.ShinyEzKF then
  G.ShinyEzKF=pcall(function()
    local k
    k=hookfunction(lp.Kick,newcclosure(function(s,...)
      if G.ShinyEzAK and s==lp then
        local f=G.ShinyEzKick
        if f then pcall(f,"Kick() geblockt",...) end
        return
      end
      return k(s,...)
    end))
  end)
end
-- Kick-Logger (unsichtbar): geblockte Kicks + Roblox-Disconnect-Meldungen mit Run/Laufzeit -> Copy Log (ganz unten) + ShinyEzHub/kicklog.txt
K.KL={}
do
  local ok,d=pcall(readfile,DIR.."/kicklog.txt")
  if ok and type(d)=="string" then
    for l in d:gmatch("[^\n]+") do K.KL[#K.KL+1]=l end
    while #K.KL>30 do table.remove(K.KL,1) end
  end
end
G.ShinyEzKick=function(why,...)
  local a=table.pack(...)
  local m={}
  for i=1,a.n do m[i]=tostring(a[i]) end
  local l=string.format("%s | %s | run=%s t=%s | %s",os.date("%d.%m %H:%M:%S"),why,tostring(runI),runT0 and (math.floor(os.clock()-runT0).."s") or "-",(table.concat(m," "):sub(1,200):gsub("[\r\n]+"," ")))
  K.KL[#K.KL+1]=l
  local n=0
  for i=#K.KL,1,-1 do
    if K.KL[i]:find("| Play |",1,true) or K.KL[i]:find("| Load |",1,true) then n+=1 if n>6 then table.remove(K.KL,i) end end
  end
  while #K.KL>30 do table.remove(K.KL,1) end
  pcall(writefile,DIR.."/kicklog.txt",table.concat(K.KL,"\n"))
end
pcall(function()
  local GSv=game:GetService("GuiService")
  on(GSv.ErrorMessageChanged,function()
    local m=""
    pcall(function() m=GSv:GetErrorMessage() end)
    if m~="" then
      G.ShinyEzKick("Roblox-Fehler",m)
      -- Auto-Rejoin: nur wenn Auto-Play an ist (der Stop-Button schaltet es aus), nicht im Private Server, max. 1x pro 90 s
      if cfg.ap and alive and not m:find("ClientInitiated") and game.PrivateServerId=="" and os.clock()-(G.ShinyEzRJ or -1000)>90 then
        G.ShinyEzRJ=os.clock()
        G.ShinyEzKick("Auto-Rejoin in 4 s")
        task.spawn(function()
          task.wait(4)
          pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId,lp) end)
        end)
      end
    end
  end)
end)

-- Pfade
local function path(i)
  local p={}
  while i and i~=game do
    local n,par=i.Name,i.Parent
    if par then
      local k,c=0,0
      for _,x in ipairs(par:GetChildren()) do
        if x.Name==n then c+=1 if x==i then k=c end end
      end
      if c>1 then n=n.."\1"..k end
    end
    table.insert(p,1,n)
    i=par
  end
  return p
end
local function find(p)
  local o=game
  for pi,n0 in ipairs(p) do
    local n=n0
    if pi==2 and p[1]=="Players" then n=lp.Name end -- Pfade von anderen Spielern (Export/Import) auf den eigenen Namen umbiegen
    if not o then return nil end
    local name,k=n:match("^(.*)\1(%d+)$")
    if name then
      local c,r=0,nil
      for _,x in ipairs(o:GetChildren()) do
        if x.Name==name then c+=1 if c==tonumber(k) then r=x break end end
      end
      o=r
    else o=o:FindFirstChild(n) end
  end
  return o
end
local function pv(x)
  if not x:IsA("PVInstance") then return nil end
  local ok,c=pcall(function() return x:GetPivot().Position end)
  return ok and c or nil
end
local function pvOf(x)
  local c=pv(x)
  if c then return c end
  local m=x:FindFirstAncestorWhichIsA("Model")
  return m and pv(m)
end
local function resolve(o)
  local r=find(o.p)
  if not o.q then return r end
  local q=Vector3.new(table.unpack(o.q))
  local c=r and pv(r)
  if c and (c-q).Magnitude<3 then return r end
  local par=find({table.unpack(o.p,1,#o.p-1)})
  if par then
    local name=(o.p[#o.p]:gsub("\1%d+$",""))
    local best,bd=nil,4
    for _,x in ipairs(par:GetChildren()) do
      local cx=x.Name==name and pv(x)
      local d=cx and ((cx-q)*Vector3.new(1,0,1)).Magnitude -- Hoehe egal (Tower wachsen beim Upgrade)
      if d and d<bd then best,bd=x,d end
    end
    if best then return best end
    if K.TC and par==find(K.TC) then return nil end -- lieber nichts als den falschen Tower upgraden/verkaufen
  end
  return r
end

-- Serialisierung
local function enc(v,d)
  d=d or 0
  local t=typeof(v)
  if t=="number" then
    if v~=v or math.abs(v)==math.huge then return {t="N",s=tostring(v)} end
    return v
  elseif t=="string" or t=="boolean" then return v
  elseif t=="nil" then return {t="nil"}
  elseif t=="Vector3" then return {t="V3",v={v.X,v.Y,v.Z}}
  elseif t=="Vector2" then return {t="V2",v={v.X,v.Y}}
  elseif t=="CFrame" then return {t="CF",v={v:GetComponents()}}
  elseif t=="Color3" then return {t="C3",v={v.R,v.G,v.B}}
  elseif t=="EnumItem" then return {t="E",e=(tostring(v.EnumType):gsub("^Enum%.","")),n=v.Name}
  elseif t=="BrickColor" then return {t="BC",n=v.Name}
  elseif t=="UDim2" then return {t="U2",v={v.X.Scale,v.X.Offset,v.Y.Scale,v.Y.Offset}}
  elseif t=="Instance" then
    local c=pv(v)
    return {t="I",p=path(v),q=c and {c.X,c.Y,c.Z} or nil}
  elseif t=="table" and d<4 then
    local o={}
    for k,x in pairs(v) do o[#o+1]={enc(k,d+1),enc(x,d+1)} end
    return {t="T",v=o}
  end
  return {t="S",s=tostring(v)}
end
local function dec(o)
  if type(o)~="table" then return (type(o)=="string" and idmap[o]) or o end
  local t=o.t
  if t=="V3" then return Vector3.new(table.unpack(o.v))
  elseif t=="V2" then return Vector2.new(table.unpack(o.v))
  elseif t=="CF" then return CFrame.new(table.unpack(o.v))
  elseif t=="C3" then return Color3.new(table.unpack(o.v))
  elseif t=="I" then local r=resolve(o) if not r then miss+=1 end return r
  elseif t=="N" then
    local x=tonumber(o.s)
    if x then return x end
    if tostring(o.s):find("nan",1,true) then return 0/0 end
    return tostring(o.s):find("-",1,true) and -math.huge or math.huge
  elseif t=="E" then
    local ok,r=pcall(function() return Enum[o.e][o.n] end)
    return ok and r or nil
  elseif t=="BC" then return BrickColor.new(o.n)
  elseif t=="U2" then return UDim2.new(table.unpack(o.v))
  elseif t=="S" then return o.s
  elseif t=="T" then
    local r={}
    for _,kv in ipairs(o.v) do
      local k=dec(kv[1])
      if k~=nil then r[k]=dec(kv[2]) end
    end
    return r
  end
end
local function decArgs(s)
  local a,bad
  for try=1,50 do -- bis ca. 10 s auf fehlende Objekte warten
    local b=miss
    a={}
    for i=1,s.n do a[i]=dec(s.a[i]) end
    bad=miss>b
    if not bad or try==50 or not play then break end
    miss=b
    task.wait(0.2)
  end
  return a,bad
end

-- Tower-Id Erkennung
local function tkey(s,key)
  local a=s.a and s.a[1]
  if type(a)=="table" and a.t=="T" then
    for _,kv in ipairs(a.v) do if kv[1]==key then return kv[2] end end
  end
end
-- erste Position (Vector3/CFrame) in den Argumenten eines Schritts (fuer unbekannte Spiele)
function K.posOf(s)
  local function f(o,d)
    if type(o)~="table" or d>4 then return nil end
    if (o.t=="V3" or o.t=="CF") and type(o.v)=="table" then return Vector3.new(o.v[1],o.v[2],o.v[3]) end
    if o.t=="T" and type(o.v)=="table" then
      for _,kv in ipairs(o.v) do
        local r=f(kv[2],d+1)
        if r then return r end
      end
    end
  end
  for i=1,s.n do
    local r=f(s.a[i],1)
    if r then return r end
  end
end
-- Tower-Id eines Upgrade/Sell-Schritts: Key "Id" (Cameraman) oder irgendein String-Argument, das eine bekannte Tower-Id ist
function K.uidOf(s)
  local id=tkey(s,"Id")
  if type(id)=="string" then return id end
  local function f(o,d)
    if type(o)=="string" then
      if (K.TIDS and K.TIDS[o]) or o:match(K.GP) then return o end
      return nil
    end
    if type(o)=="table" and o.t=="T" and d<4 and type(o.v)=="table" then
      for _,kv in ipairs(o.v) do
        local r=f(kv[2],d+1)
        if r then return r end
      end
    end
  end
  for i=1,s.n do
    local r=f(s.a[i],1)
    if r then return r end
  end
end
-- Eindeutige Tower-Ids: gleiche Namen (z.B. mehrmals "GingerbreadHouse") bekommen je eine eigene Seriennummer
K.SER=setmetatable({},{__mode="k"})
K.SN=0
function K.sid(x)
  local v=K.SER[x]
  if not v then K.SN+=1 v="T"..K.SN K.SER[x]=v end
  return v
end
-- nur echte Ids (GUID oder Seriennummer) duerfen Argumente ersetzen, sonst wuerde z.B. der Einheitenname "GingerbreadHouse" im Platzier-Aufruf ersetzt
function K.okId(x) return type(x)=="string" and (x:match(K.GP)~=nil or x:match("^T%d+$")~=nil) end
-- Aktions-Code eines Aufrufs (erster String in den Argumenten): ein Remote (z.B. DataRemote) kann mehrere Aktionen tragen
function K.code(s)
  local function f(o,d)
    if type(o)=="string" then return o end
    if type(o)=="table" and o.t=="T" and d<5 and type(o.v)=="table" then
      for _,kv in ipairs(o.v) do
        local r=f(kv[2],d+1)
        if r then return r end
      end
    end
  end
  for i=1,s.n do
    local r=f(s.a[i],1)
    if r then return r end
  end
end
function K.hasInst(s)
  local function f(o,d)
    if type(o)=="table" and o.t=="I" then return true end
    if type(o)=="table" and o.t=="T" and d<5 and type(o.v)=="table" then
      for _,kv in ipairs(o.v) do if f(kv[2],d+1) then return true end end
    end
  end
  for i=1,s.n do if f(s.a[i],1) then return true end end
  return false
end
-- Art eines Schritts pro Aufruf (nicht pro Remote-Name): add = Platzieren, use = Upgrade/Sell
function K.kind(name,s)
  if K.ADDS[name] and (not K.LRN.add[name] or K.posOf(s)) then return "add" end
  if K.USE[name] and (not K.LRN.use[name] or K.hasInst(s) or K.uidOf(s)) then return "use" end
end
local function gather()
  local r={}
  do -- gelernter Container (Smart Learn): jedes direkte Kind ist ein Tower, die Id ist eine Seriennummer (K.sid), weil Namen nicht eindeutig sind
    local tc=K.TC and find(K.TC)
    if tc then
      for _,x in ipairs(tc:GetChildren()) do
        r[K.sid(x)]=x
        if x.Name:match(K.GP) then r[x.Name]=x end -- Name ist selbst die Tower-Id (GUID): echte Id hat Vorrang (top-Treffer in newId)
        if x:IsA("Model") then
          for _,v in pairs(x:GetAttributes()) do
            if type(v)=="string" and v:match(K.GP) then r[v]=r[v] or x end
          end
        end
      end
      return r
    end
  end
  local g=workspace:FindFirstChild("Game")
  local tf=g and g:FindFirstChild("Towers")
  if tf then -- Tower-Ids sind die Namen der direkten Kinder: kein Durchsuchen aller Unterteile mehr
    for _,x in ipairs(tf:GetChildren()) do
      local n=x.Name
      if n:match(K.GP) then r[n]=x end
      if x:IsA("Model") then
        for _,v in pairs(x:GetAttributes()) do
          if type(v)=="string" and v:match(K.GP) then r[v]=r[v] or x end
        end
      end
    end
    return r
  end
  local nowc=os.clock()
  if K.gc and nowc-K.gct<0.2 then -- Vollscan nur alle 0.2 s
    local c={}
    for k,v in pairs(K.gc) do c[k]=v end
    return c
  end
  local root=workspace
  for _,x in ipairs(root:GetDescendants()) do
    local n=x.Name
    if n:match(K.GP) then r[n]=x end
    if x:IsA("Model") then
      for _,v in pairs(x:GetAttributes()) do
        if type(v)=="string" and v:match(K.GP) then r[v]=r[v] or x end
      end
    end
  end
  K.gc,K.gct=r,os.clock()
  local c={}
  for k,v in pairs(r) do c[k]=v end
  return c
end
-- used (optional, nur beim Abspielen): Ids, die schon einem anderen Tower zugeordnet wurden
local function newId(before,s,used,maxTry)
  local uid=tkey(s,"UnitId")
  local pp=tkey(s,"Pos")
  local pos=(type(pp)=="table" and pp.t=="V3" and pp.v and Vector3.new(table.unpack(pp.v))) or K.posOf(s)
  local n=0
  for i=1,maxTry or 12 do
    task.wait(0.25)
    local c={}
    for g,x in pairs(gather()) do
      if not before[g] and g~=uid and not (used and used[g]) then
        local px=pos and pvOf(x)
        c[#c+1]={g=g,d=px and (px-pos).Magnitude,top=(x.Name==g)}
      end
    end
    n=#c
    if n>0 then
      local best
      for _,e in ipairs(c) do
        if e.d and e.d<=K.NEAR and (not best or (e.top and not best.top) or (e.top==best.top and e.d<best.d)) then best=e end
      end
      if best then return best.g,n end
      if n==1 and not c[1].d then return c[1].g,n end
    end
  end
  return nil,n
end
local function locate(id)
  if type(id)~="string" then return "?" end
  local r={}
  for _,x in ipairs(workspace:GetDescendants()) do
    if x.Name==id then r[#r+1]=x:GetFullName():sub(1,80).." (Name)" end
    for k,v in pairs(x:GetAttributes()) do
      if v==id then r[#r+1]=x.ClassName..":"..x:GetFullName():sub(1,60).." @"..k end
    end
    if #r>=3 then break end
  end
  return #r>0 and table.concat(r," | ") or "nicht im Workspace"
end

-- Themes: Black, White, Frost, Natural, Lava, Turkey, Gold (kein Lila, kein Pink)
local function C(r,g,b) return Color3.fromRGB(r,g,b) end
local W=C(255,255,255)
local THEMES={
  {"Turkey",{bg=C(26,13,6),btn=C(68,36,15),btxt=C(255,236,204),acc=C(240,136,30),sub=C(214,166,112),rec=C(158,64,16),play=C(184,102,22),del=C(98,44,18),ctxt=W,ron=C(240,112,24),pon=C(255,196,64),onT=C(30,14,0)}},
  {"Black",{bg=C(8,8,8),btn=C(26,26,28),btxt=C(235,235,235),acc=C(255,255,255),sub=C(125,125,130),rec=C(38,38,40),play=C(38,38,40),del=C(26,26,28),ctxt=C(245,245,245),ron=C(255,255,255),pon=C(255,255,255),onT=C(0,0,0)}},
  {"White",{bg=C(250,250,252),btn=C(233,233,237),btxt=C(22,22,24),acc=C(10,10,12),sub=C(115,115,122),rec=C(214,214,220),play=C(214,214,220),del=C(233,233,237),ctxt=C(22,22,24),ron=C(10,10,12),pon=C(10,10,12),onT=C(255,255,255)}},
  {"Frost",{bg=C(10,22,40),btn=C(24,48,80),btxt=C(225,242,255),acc=C(120,200,255),sub=C(170,205,235),rec=C(50,100,160),play=C(60,130,200),del=C(40,70,110),ctxt=W,ron=C(30,140,230),pon=C(30,160,190),onT=W}},
  {"Natural",{bg=C(10,24,14),btn=C(24,52,30),btxt=C(225,245,225),acc=C(90,200,90),sub=C(170,210,170),rec=C(120,80,35),play=C(50,140,70),del=C(90,50,30),ctxt=W,ron=C(200,80,40),pon=C(120,190,60),onT=W}},
  {"Lava",{bg=C(20,8,6),btn=C(52,22,14),btxt=C(255,225,200),acc=C(255,100,20),sub=C(255,190,150),rec=C(150,30,10),play=C(190,65,10),del=C(105,25,15),ctxt=W,ron=C(255,50,20),pon=C(230,140,0),onT=W}},
  {"Gold",{bg=C(16,13,6),btn=C(44,36,14),btxt=C(255,240,205),acc=C(255,200,60),sub=C(210,185,130),rec=C(140,100,10),play=C(170,130,20),del=C(80,62,16),ctxt=W,ron=C(255,180,0),pon=C(255,215,80),onT=C(20,14,0)}},
  {"Toxic",{bg=C(6,14,8),btn=C(16,40,22),btxt=C(210,255,220),acc=C(60,255,110),sub=C(120,200,140),rec=C(20,110,50),play=C(30,160,70),del=C(20,60,30),ctxt=W,ron=C(40,230,90),pon=C(190,255,60),onT=C(0,20,6)}},
  {"Crystal",{bg=C(3,8,18),btn=C(9,28,60),btxt=C(215,240,255),acc=C(70,200,255),sub=C(120,172,218),rec=C(18,66,150),play=C(28,108,205),del=C(10,32,68),ctxt=W,ron=C(40,150,255),pon=C(150,235,255),onT=C(0,10,24)}},
  {"Blood",{bg=C(14,4,4),btn=C(44,14,14),btxt=C(255,215,215),acc=C(255,50,50),sub=C(210,130,130),rec=C(140,20,20),play=C(190,40,30),del=C(80,20,20),ctxt=W,ron=C(255,60,40),pon=C(255,150,40),onT=W}},
}
local TM={}
for _,t in ipairs(THEMES) do TM[t[1]]=t[2] end
local T,themeName=TM.Turkey,"Turkey"
local themed={}

-- GUI
local QI=Enum.EasingStyle.Quint
local function tw(o,pr,t,s) TS:Create(o,TweenInfo.new(t or .2,s or QI,Enum.EasingDirection.Out),pr):Play() end
local function mk(c,pr,par) local o=Instance.new(c) for k,v in pairs(pr) do o[k]=v end o.Parent=par return o end
local function reg(o,prop,fn) themed[#themed+1]={o,prop,fn} o[prop]=fn(T) return o end
local F,Z={},{}
Z.bl,Z.cb,Z.ll={},{},{} -- Skin-Listen (Buttons, Karten, Labels) fuer den Claude Mode
Z.cl=cfg.mode=="claude" -- true = Claude Mode (nur Look)
Z.CTH={ -- Claude-Mode-Themes: ruhig, flach, warm
  {"Sonnet 5.5",{bg=C(30,29,27),btn=C(52,50,46),btxt=C(250,249,245),acc=C(217,119,87),sub=C(176,171,160),rec=C(176,86,58),play=C(98,125,100),del=C(66,56,52),ctxt=C(250,249,245),ron=C(217,119,87),pon=C(232,184,120),onT=C(30,20,12)}},
  {"Opus 5.5",{bg=C(20,20,19),btn=C(41,40,37),btxt=C(245,243,236),acc=C(212,162,127),sub=C(150,146,136),rec=C(150,96,64),play=C(88,112,92),del=C(58,50,44),ctxt=C(250,249,245),ron=C(224,140,92),pon=C(232,196,140),onT=C(24,18,10)}},
  {"Mythos",{bg=C(24,28,34),btn=C(42,50,60),btxt=C(235,240,246),acc=C(106,155,204),sub=C(150,166,184),rec=C(70,106,150),play=C(84,128,116),del=C(52,62,76),ctxt=W,ron=C(106,155,204),pon=C(150,200,170),onT=C(10,18,26)}},
  {"Fable 5.2",{bg=C(24,28,22),btn=C(44,52,40),btxt=C(238,242,230),acc=C(140,168,104),sub=C(156,170,140),rec=C(128,88,60),play=C(84,120,70),del=C(62,52,40),ctxt=W,ron=C(214,120,80),pon=C(170,200,110),onT=C(14,22,8)}},
  {"Haiku 5.5",{bg=C(250,249,245),btn=C(236,233,224),btxt=C(32,31,29),acc=C(204,102,70),sub=C(120,116,106),rec=C(232,196,176),play=C(200,214,196),del=C(228,222,210),ctxt=C(40,36,32),ron=C(204,102,70),pon=C(96,140,104),onT=W}},
  {"Ivory",{bg=C(244,240,230),btn=C(228,222,206),btxt=C(38,34,28),acc=C(150,110,60),sub=C(126,118,102),rec=C(226,190,150),play=C(196,208,176),del=C(222,214,198),ctxt=C(38,34,28),ron=C(180,100,50),pon=C(110,140,70),onT=W}},
}
for _,t in ipairs(Z.CTH) do TM[t[1]]=t[2] end
F.Bg=function(t) return t.bg end
F.Acc=function(t) return t.acc end
F.Sub=function(t) return t.sub end
F.Btn=function(t) return t.btn end
F.Btxt=function(t) return t.btxt end
F.Del=function(t) return t.del end
F.Ctxt=function(t) return t.ctxt end
F.Line=function(t) return t.btn:Lerp(t.acc,0.3) end
F.Card=function(t) return t.btn:Lerp(t.bg,0.5) end
-- Glanz-Verlauf: Grundfarbe -> fast Weiss -> Grundfarbe (wandert ueber Text, die Textfarbe selbst ist Weiss)
local function shineSeq(t)
  local a=t.acc
  local hi=a:Lerp(W,0.88)
  return ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(0.38,a),ColorSequenceKeypoint.new(0.5,hi),ColorSequenceKeypoint.new(0.62,a),ColorSequenceKeypoint.new(1,a)})
end
-- GUI-Container: zufaelliger Name, in gethui()/CoreGui wenn moeglich (nicht im PlayerGui sichtbar)
local function guiParent()
  local ok,h=pcall(function() return gethui and gethui() end)
  if ok and h then return h end
  local ok2,cg=pcall(function() return game:GetService("CoreGui") end)
  if ok2 and cg then return cg end
  return lp:WaitForChild("PlayerGui")
end
local gui=mk("ScreenGui",{ResetOnSpawn=false,IgnoreGuiInset=true,Name=rname()},guiParent())
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
local WIN_W,WIN_H=236,360
local DEFPOS=UDim2.new(0,10,0.08,0)
local main=mk("Frame",{Size=UDim2.fromOffset(WIN_W,0),Position=DEFPOS,ClipsDescendants=true,BorderSizePixel=0,BackgroundTransparency=1},gui)
reg(main,"BackgroundColor3",F.Bg)
Z.mg=mk("UIGradient",{Rotation=90,Color=ColorSequence.new(C(255,255,255),C(175,175,175))},main) -- Tiefen-Verlauf
Z.bg=mk("CanvasGroup",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0},main) -- Hintergrund-Effekte: schneidet auch gedrehte Teile an den runden Ecken ab
Z.bgC=mk("UICorner",{CornerRadius=UDim.new(0,18)},Z.bg)
Z.hg=mk("Frame",{Size=UDim2.new(1,0,0,90),BackgroundTransparency=0.74,BorderSizePixel=0},Z.bg) -- Glow hinter dem Header
reg(Z.hg,"BackgroundColor3",F.Acc)
mk("UIGradient",{Rotation=90,Transparency=NumberSequence.new(0,1)},Z.hg)
local fx=mk("Frame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0},Z.bg) -- aufsteigende Funken im Hintergrund
Z.em={}
for i=1,16 do
  local e=mk("Frame",{Size=UDim2.fromOffset(math.random(2,4),math.random(2,4)),BorderSizePixel=0,BackgroundTransparency=0.5},fx)
  reg(e,"BackgroundColor3",F.Acc)
  Z.em[i]={e,math.random(),math.random(),0.05+math.random()*0.1}
end
-- Crystal-Theme: schimmernde Eis-Kristalle (Facetten) + wandernder Glanzstreifen, nur sichtbar bei Theme "Crystal"
Z.cry=mk("Frame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,ClipsDescendants=true,Visible=false},Z.bg)
Z.crs={}
for i=1,14 do
  local sz=math.random(24,90)
  local d=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(math.random(),math.random()),Size=UDim2.fromOffset(sz,sz),Rotation=45,BackgroundColor3=Color3.fromRGB(150,225,255),BackgroundTransparency=0.85,BorderSizePixel=0},Z.cry)
  mk("UIGradient",{Rotation=math.random(0,180),Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(255,255,255)),ColorSequenceKeypoint.new(0.5,Color3.fromRGB(90,190,255)),ColorSequenceKeypoint.new(1,Color3.fromRGB(10,70,170))})},d)
  mk("UIStroke",{Thickness=1,Color=Color3.fromRGB(190,240,255),Transparency=0.5},d)
  Z.crs[i]={d,math.random()*6.28,0.6+math.random()*1.4,math.random(),math.random()}
end
Z.crSweep=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Size=UDim2.new(0,54,1.7,0),Rotation=18,BackgroundColor3=Color3.fromRGB(255,255,255),BackgroundTransparency=0.78,BorderSizePixel=0},Z.cry)
mk("UIGradient",{Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.5,0),NumberSequenceKeypoint.new(1,1)})},Z.crSweep)
local uis=mk("UIScale",{Scale=SCALES[cfg.scale]},main)
Z.mC=mk("UICorner",{CornerRadius=UDim.new(0,18)},main)
Z.gS=mk("UIStroke",{Thickness=7,Transparency=0.9},main)
reg(Z.gS,"Color",F.Acc) -- weicher Aussen-Glow
-- Rahmen mit rotierendem Farbverlauf
Z.mStroke=mk("UIStroke",{Thickness=2,Color=W},main)
local mGrad=mk("UIGradient",{Rotation=0},Z.mStroke)
if type(cfg.pos)=="table" and #cfg.pos==4 then
  pcall(function() main.Position=UDim2.new(cfg.pos[1],cfg.pos[2],cfg.pos[3],cfg.pos[4]) end)
end
Z.hdr=mk("Frame",{Size=UDim2.new(1,-76,0,34),BackgroundTransparency=1},main)
-- Titel: Textfarbe Weiss, der Verlauf (Shiny Text) faerbt ihn ein und ein Glanzstreifen wandert drueber
local title=mk("TextLabel",{Position=UDim2.fromOffset(14,3),Size=UDim2.fromOffset(120,30),Text="SHINYEZ HUB",TextColor3=W,TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,Font=Enum.Font.GothamBlack,TextSize=19},Z.hdr)
Z.titleG=mk("UIGradient",{Color=shineSeq(T)},title)
Z.titleS=mk("UIStroke",{Thickness=1.4,Transparency=0.8},title)
reg(Z.titleS,"Color",F.Acc)
Z.eq={} -- Mini-Equalizer neben dem Titel: tanzt bei Record/Play
for i=1,4 do
  Z.eq[i]=mk("Frame",{AnchorPoint=Vector2.new(0,1),Position=UDim2.fromOffset(138+(i-1)*5,26),Size=UDim2.fromOffset(3,4),BorderSizePixel=0},Z.hdr)
  mk("UICorner",{CornerRadius=UDim.new(1,0)},Z.eq[i])
  reg(Z.eq[i],"BackgroundColor3",F.Acc)
end
-- Status-Pille: Punkt (ruhig / Record / Play) + Text
local pill=mk("Frame",{Position=UDim2.fromOffset(14,38),Size=UDim2.new(1,-28,0,20),BorderSizePixel=0},main)
mk("UICorner",{CornerRadius=UDim.new(1,0)},pill)
reg(pill,"BackgroundColor3",F.Card)
reg(mk("UIStroke",{Thickness=1,Transparency=0.6},pill),"Color",F.Line)
Z.dot=mk("Frame",{AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,8,.5,0),Size=UDim2.fromOffset(7,7),BorderSizePixel=0},pill)
mk("UICorner",{CornerRadius=UDim.new(1,0)},Z.dot)
local status=mk("TextLabel",{Position=UDim2.fromOffset(22,0),Size=UDim2.new(1,-30,1,0),Text="Ready | Anti-AFK on",TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,Font=Enum.Font.GothamMedium,TextSize=11,TextTruncate=Enum.TextTruncate.AtEnd},pill)
reg(status,"TextColor3",F.Sub)
Z.dragH=mk("TextButton",{Size=UDim2.new(1,-76,0,60),BackgroundTransparency=1,Text="",AutoButtonColor=false,Active=true,ZIndex=2},main)
local div=mk("Frame",{Position=UDim2.fromOffset(14,62),Size=UDim2.new(1,-28,0,2),BorderSizePixel=0},main)
reg(div,"BackgroundColor3",F.Acc)
-- wandernder Lichtstreifen auf der Trennlinie
Z.divG=mk("UIGradient",{Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.5,0),NumberSequenceKeypoint.new(1,1)})},div)
local body=mk("ScrollingFrame",{Position=UDim2.fromOffset(0,68),Size=UDim2.new(1,0,1,-68),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=2,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollingDirection=Enum.ScrollingDirection.Y},main)
reg(body,"ScrollBarImageColor3",F.Acc)
Z.bodyL=mk("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},body)
mk("UIPadding",{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12),PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,14)},body)
local ord,card=0,nil
local function row(h) ord+=1 return mk("Frame",{Size=UDim2.new(1,0,0,h),BackgroundTransparency=1,BorderSizePixel=0,LayoutOrder=ord},card or body) end
-- Karte: rundes Panel, waechst mit dem Inhalt; row() legt danach in die Karte
local function newCard()
  ord+=1
  local c=mk("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=0.25,BorderSizePixel=0,LayoutOrder=ord},body)
  local cco=mk("UICorner",{CornerRadius=UDim.new(0,13)},c)
  reg(c,"BackgroundColor3",F.Card)
  local cgr=mk("UIGradient",{Rotation=90,Color=ColorSequence.new(W,C(205,205,205))},c)
  Z.cb[#Z.cb+1]={cco,cgr}
  reg(mk("UIStroke",{Thickness=1,Transparency=0.5},c),"Color",F.Line)
  mk("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},c)
  mk("UIPadding",{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),PaddingTop=UDim.new(0,8),PaddingBottom=UDim.new(0,8)},c)
  card=c
end
local function lbl(t)
  card=nil
  local r=row(16)
  local bar=mk("Frame",{Size=UDim2.fromOffset(3,10),Position=UDim2.fromOffset(0,3),BorderSizePixel=0},r)
  mk("UICorner",{CornerRadius=UDim.new(1,0)},bar)
  reg(bar,"BackgroundColor3",F.Acc)
  local lt=mk("TextLabel",{Position=UDim2.fromOffset(9,0),Size=UDim2.new(0,200,1,0),BackgroundTransparency=1,Text=t,TextXAlignment=Enum.TextXAlignment.Left,Font=Enum.Font.GothamBold,TextSize=10},r)
  reg(lt,"TextColor3",F.Sub)
  Z.ll[#Z.ll+1]=lt
  local okw,sz=pcall(function() return game:GetService("TextService"):GetTextSize(t,10,Enum.Font.GothamBold,Vector2.new(300,16)) end)
  local x=9+(okw and sz.X or #t*7)+8
  local ln=mk("Frame",{AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,x,.5,0),Size=UDim2.new(1,-x,0,1),BorderSizePixel=0,BackgroundTransparency=0.45},r)
  reg(ln,"BackgroundColor3",F.Line)
  return r
end
-- Klick-Welle
local function ripple(b,x)
  local s=uis.Scale
  local px=(x.Position.X-b.AbsolutePosition.X)/s
  local py=(x.Position.Y-b.AbsolutePosition.Y)/s
  local d=math.max(b.AbsoluteSize.X,b.AbsoluteSize.Y)/s*2.2
  local r=mk("Frame",{BackgroundColor3=T.acc,BackgroundTransparency=0.7,BorderSizePixel=0,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(px,py),Size=UDim2.fromOffset(0,0),ZIndex=3},b)
  mk("UICorner",{CornerRadius=UDim.new(1,0)},r)
  tw(r,{Size=UDim2.fromOffset(d,d),BackgroundTransparency=1},.55)
  task.delay(.6,function() r:Destroy() end)
end
local scl,skm={},{}
local function btn(par,txt,i,n,bgf,txf,ts)
  local g=6
  local b=mk("TextButton",{Text=txt,Position=UDim2.new((i-1)/n,(i-1)*g/n,0,0),Size=UDim2.new(1/n,-(n-1)*g/n,1,0),Font=Enum.Font.GothamBold,TextSize=ts or 13,TextScaled=true,AutoButtonColor=false,BorderSizePixel=0,ClipsDescendants=true},par)
  local bcr=mk("UICorner",{CornerRadius=UDim.new(0,10)},b)
  mk("UITextSizeConstraint",{MaxTextSize=ts or 13,MinTextSize=8},b)
  mk("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4)},b)
  local bgr=mk("UIGradient",{Rotation=90,Color=ColorSequence.new(W,C(200,200,200))},b) -- Glanz von oben nach unten
  local sc=mk("UIScale",{Scale=1},b)
  local sk=mk("UIStroke",{Thickness=1,Transparency=0.55,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},b)
  reg(sk,"Color",F.Line)
  local bgl=mk("Frame",{Size=UDim2.new(1,-16,0,1),Position=UDim2.fromOffset(8,2),BackgroundColor3=W,BackgroundTransparency=0.78,BorderSizePixel=0,ZIndex=2},b) -- Glanzkante
  Z.bl[#Z.bl+1]={b,bcr,bgr,bgl}
  on(b.MouseEnter,function() tw(sk,{Transparency=0.2},.15) end)
  on(b.MouseLeave,function() tw(sk,{Transparency=0.55},.25) end)
  scl[b],skm[b]=sc,sk
  if bgf then reg(b,"BackgroundColor3",bgf) end
  if txf then reg(b,"TextColor3",txf) end
  on(b.InputBegan,function(x)
    if not isIn(x) then return end
    tw(sc,{Scale=0.93},.08)
    tw(sk,{Color=T.acc,Thickness=2,Transparency=0},.08)
    ripple(b,x)
  end)
  on(b.InputEnded,function(x)
    if not isIn(x) then return end
    tw(sc,{Scale=1},.35,Enum.EasingStyle.Back)
    tw(sk,{Color=F.Line(T),Thickness=1,Transparency=0.55},.45)
  end)
  return b
end
-- Schalter-Punkt links im Button (leuchtet bei "On"), Farbe setzt optTxt
Z.tg={}
local function tgl(b,get)
  local d=mk("Frame",{AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,5,.5,0),Size=UDim2.fromOffset(6,6),BorderSizePixel=0,ZIndex=3},b)
  mk("UICorner",{CornerRadius=UDim.new(1,0)},d)
  b:FindFirstChildOfClass("UIPadding").PaddingLeft=UDim.new(0,14)
  Z.tg[#Z.tg+1]={d,get}
end
lbl("MACRO") newCard()
local rp=row(50)
Z.bRec=btn(rp,"REC",1,2,nil,nil,17)
Z.bPlay=btn(rp,"PLAY",2,2,nil,nil,17)
Z.sRow=row(30)
Z.sb={}
for i=1,5 do Z.sb[i]=btn(Z.sRow,tostring(i),i,5,nil,nil,14) end
-- Slot-Name (gehoert zum gewaehlten Slot)
Z.nBox=mk("TextBox",{Size=UDim2.new(1,0,0,28),Text="",PlaceholderText="Slot name...",ClearTextOnFocus=false,MaxVisibleGraphemes=-1,Font=Enum.Font.GothamBold,TextSize=12,BorderSizePixel=0,TextTruncate=Enum.TextTruncate.AtEnd,LayoutOrder=0},row(28))
mk("UICorner",{CornerRadius=UDim.new(0,10)},Z.nBox)
mk("UIPadding",{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)},Z.nBox)
reg(Z.nBox,"BackgroundColor3",F.Btn) reg(Z.nBox,"TextColor3",F.Btxt) reg(Z.nBox,"PlaceholderColor3",F.Sub)
local function showName() Z.nBox.Text=sname(slot) end
-- Versteckte Reihen (Copy Log, Export/Import): 10 schnelle Taps auf den Header (ShinyEz Hub) schalten sie um (wird gespeichert)
Z.cRow=row(28)
Z.bCopy=btn(Z.cRow,"Copy Log",1,1,function(t) return t.acc:Lerp(t.bg,0.4) end,F.Ctxt,12)
Z.eRow=row(28)
Z.bExp=btn(Z.eRow,"Export Slot",1,2,function(t) return t.acc:Lerp(t.bg,0.4) end,F.Ctxt,12)
Z.bImp=btn(Z.eRow,"Import Slot",2,2,function(t) return t.acc:Lerp(t.bg,0.4) end,F.Ctxt,12)
Z.pRow=row(28)
Z.pBox=mk("TextBox",{Size=UDim2.new(1,0,1,0),Text="",PlaceholderText="Paste slot code here...",ClearTextOnFocus=true,Font=Enum.Font.GothamBold,TextSize=12,BorderSizePixel=0,TextTruncate=Enum.TextTruncate.AtEnd,TextXAlignment=Enum.TextXAlignment.Left},Z.pRow)
mk("UICorner",{CornerRadius=UDim.new(0,10)},Z.pBox)
mk("UIPadding",{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)},Z.pBox)
reg(Z.pBox,"BackgroundColor3",F.Btn) reg(Z.pBox,"TextColor3",F.Btxt) reg(Z.pBox,"PlaceholderColor3",F.Sub)
local function showCopy()
  Z.cRow.Visible=cfg.dev
  Z.eRow.Visible=cfg.dev
  Z.pRow.Visible=cfg.dev
end
Z.dRow=row(28)
Z.bDelCur=btn(Z.dRow,"Delete Current",1,2,F.Del,F.Ctxt,12)
Z.bDelSlot=btn(Z.dRow,"Delete Slot",2,2,F.Del,F.Ctxt,12)
lbl("STATS") newCard()
Z.stLbl=mk("TextLabel",{BackgroundTransparency=1,Text="",RichText=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,Font=Enum.Font.GothamMedium,TextSize=12,TextWrapped=true},row(36))
Z.stLbl.Size=UDim2.fromScale(1,1)
reg(Z.stLbl,"TextColor3",F.Btxt)
Z.bStR=btn(row(26),"Reset Stats",1,1,F.Del,F.Ctxt,12)
function Z.hms(x) x=math.floor(x) return string.format("%d:%02d:%02d",x//3600,(x%3600)//60,x%60) end
local function statsTxt()
  local s,h=cfg.st,T.acc:ToHex()
  local function b(v) return '<font color="#'..h..'"><b>'..v..'</b></font>' end
  Z.stLbl.Text=b(s.runs).." runs   "..b(mmss(s.runs>0 and s.rt/s.runs or 0)).." avg\n"..b(Z.hms(s.time)).." total"
end
lbl("OPTIONS") newCard()
Z.o1=row(28)
Z.bRuns=btn(Z.o1,"",1,2,F.Btn,F.Btxt,12)
Z.bSize=btn(Z.o1,"",2,2,F.Btn,F.Btxt,12)
Z.o2=row(28)
Z.bTheme=btn(Z.o2,"",1,2,F.Btn,F.Btxt,12)
Z.bMode=btn(Z.o2,"",2,2,F.Btn,F.Btxt,12)
Z.o3=row(28)
Z.bLag=btn(Z.o3,"",1,2,F.Btn,F.Btxt,12)
Z.bIntro=btn(Z.o3,"",2,2,F.Btn,F.Btxt,12)
Z.o4=row(28)
Z.bForget=btn(Z.o4,"Forget Learned",1,1,F.Del,F.Ctxt,12)
Z.o5=row(28)
Z.bTrans=btn(Z.o5,"",1,2,F.Btn,F.Btxt,12)
Z.bVol=btn(Z.o5,"",2,2,F.Btn,F.Btxt,12)
tgl(Z.bRuns,function() return cfg.ap end)
tgl(Z.bLag,function() return cfg.lag end)
tgl(Z.bIntro,function() return cfg.intro end)
Z.DDROWS=math.ceil(#THEMES/2)
Z.DDH=Z.DDROWS*32-6+8
local ddRow=row(0)
ddRow.ClipsDescendants=true
mk("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4),PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)},ddRow)
Z.mdRow=row(0)
Z.mdRow.ClipsDescendants=true
mk("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4),PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)},Z.mdRow)
Z.MDH=26+8
card=nil
Z.foot=row(14)
Z.footL=mk("TextLabel",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,Text=GAME.foot,TextXAlignment=Enum.TextXAlignment.Center,Font=Enum.Font.GothamBold,TextSize=10},Z.foot)
reg(Z.footL,"TextColor3",F.Sub)
Z.foot2=row(14)
reg(mk("TextLabel",{Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,Text="ShinyEz Hub | Anti-AFK on",TextXAlignment=Enum.TextXAlignment.Center,Font=Enum.Font.Gotham,TextSize=10},Z.foot2),"TextColor3",F.Sub)
-- Spielerkennung (nur Anzeige: Footer, Intro, Copy Log). Aendert keine Remotes und kein Verhalten.
task.spawn(function()
  pcall(function()
    local ok,i=pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
    local n=(ok and type(i)=="table" and tostring(i.Name or "")) or ""
    if n=="" then n=tostring(game.Name) end
    GAME.full=n
    local l=n:lower()
    local tag,short
    if l:find("cameraman",1,true) then tag,short="CAMERAMAN TD","Cameraman TD"
    elseif l:find("toilet",1,true) then tag,short="TOILET TD","Toilet TD"
    else
      local c=n:gsub("%b[]",""):gsub("%b()",""):gsub("[^%w%s%-:'!&%.]",""):gsub("%s+"," ")
      c=c:gsub("^%s+",""):gsub("%s+$","")
      if c~="" then
        short=c:sub(1,22)
        tag=c:upper():sub(1,20)
      end
    end
    if tag then
      GAME.sub=tag.."  ·  MACRO SUITE"
      GAME.foot=short.."  |  v3.12"
      pcall(function() if alive then Z.footL.Text=GAME.foot end end)
    end
  end)
  GAME.done=true
end)

-- Status: animiert nur bei echter Aenderung; stq = ohne Animation (Ticker)
local function st(t)
  if status.Text==t then return end
  status.Text=t
  status.TextTransparency=0.7
  status.TextColor3=T.acc
  tw(status,{TextTransparency=0,TextColor3=T.sub},.5)
end
local function stq(t) status.Text=t end
local function recTxt() return "STOP  "..mmss(os.clock()-t0).."  ("..#steps..")" end
local function updateSlots()
  for n=1,5 do
    local b=Z.sb[n]
    local sel=n==slot
    tw(b,{BackgroundColor3=sel and T.acc or T.btn,TextColor3=sel and T.bg or (filled[n] and T.btxt or T.sub)},.25)
  end
end
local function ui()
  Z.bRec.Text=rec and recTxt() or "REC"
  tw(Z.bRec,{BackgroundColor3=rec and T.ron or T.rec,TextColor3=rec and T.onT or T.ctxt},.3)
  Z.bPlay.Text=play and "STOP" or "PLAY"
  tw(Z.bPlay,{BackgroundColor3=play and T.pon or T.play,TextColor3=play and T.onT or T.ctxt},.3)
  updateSlots()
end
local function optTxt()
  Z.bRuns.Text="Auto S"..slot..": "..(cfg.ap and "On" or "Off")
  Z.bSize.Text="Size: "..SNAME[cfg.scale]
  Z.bTrans.Text="Opacity: "..math.floor((1-TRANS[cfg.trans])*100+0.5).."%"
  Z.bTheme.Text="Theme: "..themeName
  Z.bMode.Text="Mode: "..(Z.cl and "Claude" or "ShinyEz")
  Z.bLag.Text="Anti-Lag: "..(cfg.lag and "On" or "Off")
  Z.bIntro.Text="Intro: "..({"On","Once","Off"})[cfg.introM]
  local lc=K.lrnCount()
  Z.bForget.Text=((K.bn or 0)>lc) and ("Restore Learned ("..K.bn..")") or "Forget Learned"
  Z.bVol.Text="Intro Vol: "..math.floor(K.VOLS[cfg.ivol]*100+0.5).."%"
  for _,e in ipairs(Z.tg) do e[1].BackgroundColor3=e[2]() and T.pon or T.sub end
end

-- Drag + Minimize
local bnd,clampMain
do
local dIn,dStart,dPos,dLast,dBase
local tapN,tapLast,tapT=0,0,0
-- AbsolutePosition rechnet ohne die Roblox-Leiste oben (GuiInset): Fenster darf bis zum echten Bildschirmrand hoch
local GS=game:GetService("GuiService")
function bnd()
  local v=workspace.CurrentCamera.ViewportSize
  local ok,ti=pcall(function() return GS:GetGuiInset() end)
  local ins=ok and typeof(ti)=="Vector2" and math.clamp(ti.Y,0,100) or 0
  return v,-ins,v.Y-ins-40
end
function clampMain()
  pcall(function()
    local v,minY,maxY=bnd()
    local sz,ap=main.AbsoluteSize,main.AbsolutePosition
    local x=math.clamp(ap.X,-sz.X+90,v.X-90)
    local y=math.clamp(ap.Y,minY,maxY)
    if x~=ap.X or y~=ap.Y then
      local p=main.Position
      main.Position=UDim2.new(p.X.Scale,p.X.Offset+(x-ap.X),p.Y.Scale,p.Y.Offset+(y-ap.Y))
    end
  end)
end
on(Z.dragH.InputBegan,function(i)
  if isIn(i) then dIn,dStart,dPos,dLast,dBase=i,i.Position,main.AbsolutePosition,i.Position,main.Position tapT=os.clock() end
end)
on(UIS.InputChanged,function(i)
  if not dIn then return end
  if dIn.UserInputState==Enum.UserInputState.End or dIn.UserInputState==Enum.UserInputState.Cancel then dIn=nil return end -- haengende Eingabe (verpasstes Ende) verwerfen
  local ok=i==dIn or i.UserInputType==Enum.UserInputType.MouseMovement
  if not ok and i.UserInputType==Enum.UserInputType.Touch and dIn.UserInputType==Enum.UserInputType.Touch and (i.Position-dLast).Magnitude<120 then ok=true end
  if not ok then return end
  dLast=i.Position
  local d=i.Position-dStart
  local v,minY,maxY=bnd()
  local sz=main.AbsoluteSize
  local dx=math.clamp(dPos.X+d.X,-sz.X+90,v.X-90)-dPos.X
  local dy=math.clamp(dPos.Y+d.Y,minY,maxY)-dPos.Y
  main.Position=UDim2.new(dBase.X.Scale,dBase.X.Offset+dx,dBase.Y.Scale,dBase.Y.Offset+dy)
end)
on(UIS.InputEnded,function(i)
  if dIn and isIn(i) and sameIn(i,dIn) then
    dIn=nil
    local p=main.Position
    cfg.pos={p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset}
    -- 10 schnelle Taps (kaum Bewegung, kurz gedrueckt) auf den Header: versteckte Reihen ein/aus
    if (i.Position-dStart).Magnitude<12 and os.clock()-tapT<0.6 then
      if os.clock()-tapLast>1.5 then tapN=0 end
      tapLast=os.clock()
      tapN+=1
      if tapN>=10 then
        tapN=0
        cfg.dev=not cfg.dev
        showCopy()
      end
    end
    saveCfg()
  end
end)
pcall(function() on(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"),clampMain) end)
end
Z.bMin=mk("TextButton",{Text="-",Position=UDim2.new(1,-64,0,6),Size=UDim2.fromOffset(24,24),Font=Enum.Font.GothamBold,TextSize=16,AutoButtonColor=false,BorderSizePixel=0},main)
mk("UICorner",{CornerRadius=UDim.new(1,0)},Z.bMin)
Z.minSc=mk("UIScale",{Scale=1},Z.bMin)
reg(Z.bMin,"BackgroundColor3",F.Btn) reg(Z.bMin,"TextColor3",F.Btxt)
on(Z.bMin.InputBegan,function(x) if isIn(x) then tw(Z.minSc,{Scale=0.85},.08) end end)
on(Z.bMin.InputEnded,function(x) if isIn(x) then tw(Z.minSc,{Scale=1},.3,Enum.EasingStyle.Back) end end)
local mini=false
on(Z.bMin.MouseButton1Click,function()
  mini=not mini
  Z.bMin.Text=mini and "+" or "-"
  tw(main,{Size=UDim2.fromOffset(WIN_W,mini and 36 or WIN_H)},.45,Enum.EasingStyle.Quint)
  task.delay(.5,clampMain)
end)
-- X-Button: schliesst das ganze Fenster, der Menu-Button (Quadrat, verschiebbar) oeffnet es wieder
Z.bX=mk("TextButton",{Text="X",Position=UDim2.new(1,-34,0,6),Size=UDim2.fromOffset(24,24),Font=Enum.Font.GothamBold,TextSize=14,AutoButtonColor=false,BorderSizePixel=0},main)
mk("UICorner",{CornerRadius=UDim.new(1,0)},Z.bX)
Z.xSc=mk("UIScale",{Scale=1},Z.bX)
reg(Z.bX,"BackgroundColor3",F.Btn) reg(Z.bX,"TextColor3",F.Btxt)
on(Z.bX.InputBegan,function(x) if isIn(x) then tw(Z.xSc,{Scale=0.85},.08) end end)
on(Z.bX.InputEnded,function(x) if isIn(x) then tw(Z.xSc,{Scale=1},.3,Enum.EasingStyle.Back) end end)
local MB=40
local mbtn=mk("TextButton",{Text="",Size=UDim2.fromOffset(MB,MB),Position=main.Position,AutoButtonColor=false,BorderSizePixel=0,Visible=false,Active=true,ZIndex=3},gui)
if type(cfg.mpos)=="table" and #cfg.mpos==4 then
  pcall(function() mbtn.Position=UDim2.new(cfg.mpos[1],cfg.mpos[2],cfg.mpos[3],cfg.mpos[4]) end)
end
mk("UICorner",{CornerRadius=UDim.new(0,10)},mbtn)
reg(mbtn,"BackgroundColor3",F.Bg)
Z.mbS=mk("UIStroke",{Thickness=2.5,Color=W,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},mbtn)
local mbGrad=mk("UIGradient",{Rotation=0},Z.mbS)
local mbSc=mk("UIScale",{Scale=1},mbtn)
for n=0,2 do
  local bar=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,(n-1)*7),Size=UDim2.fromOffset(18,3),BorderSizePixel=0,ZIndex=4},mbtn)
  mk("UICorner",{CornerRadius=UDim.new(1,0)},bar)
  reg(bar,"BackgroundColor3",F.Acc)
end
local function setOpen(open)
  if open then
    mbtn.Visible=false
    main.Visible=true
    main.Size=UDim2.fromOffset(WIN_W,0)
    tw(main,{Size=UDim2.fromOffset(WIN_W,mini and 36 or WIN_H)},.45,Enum.EasingStyle.Back)
    task.delay(.5,clampMain)
  else
    if not cfg.mpos then mbtn.Position=main.Position end
    tw(main,{Size=UDim2.fromOffset(WIN_W,0)},.3)
    task.delay(.32,function() if mbtn.Visible then main.Visible=false end end)
    mbtn.Visible=true
    mbSc.Scale=0
    tw(mbSc,{Scale=1},.45,Enum.EasingStyle.Back)
  end
end
on(Z.bX.MouseButton1Click,function() setOpen(false) end)
do
local mIn,mStart,mBase,mAbs,mLast,mMoved
on(mbtn.InputBegan,function(i)
  if isIn(i) then
    mIn,mStart,mBase,mAbs,mLast,mMoved=i,i.Position,mbtn.Position,mbtn.AbsolutePosition,i.Position,false
    tw(mbSc,{Scale=0.9},.08)
  end
end)
on(UIS.InputChanged,function(i)
  if not mIn then return end
  if mIn.UserInputState==Enum.UserInputState.End or mIn.UserInputState==Enum.UserInputState.Cancel then
    mIn=nil
    tw(mbSc,{Scale=1},.3,Enum.EasingStyle.Back)
    return
  end
  local ok=i==mIn or i.UserInputType==Enum.UserInputType.MouseMovement
  if not ok and i.UserInputType==Enum.UserInputType.Touch and mIn.UserInputType==Enum.UserInputType.Touch and (i.Position-mLast).Magnitude<120 then ok=true end
  if not ok then return end
  mLast=i.Position
  local d=i.Position-mStart
  if d.Magnitude>8 then mMoved=true end
  if not mMoved then return end
  local v,minY,maxY=bnd()
  local dx=math.clamp(mAbs.X+d.X,0,v.X-MB)-mAbs.X
  local dy=math.clamp(mAbs.Y+d.Y,minY,maxY)-mAbs.Y
  mbtn.Position=UDim2.new(mBase.X.Scale,mBase.X.Offset+dx,mBase.Y.Scale,mBase.Y.Offset+dy)
end)
on(UIS.InputEnded,function(i)
  if mIn and isIn(i) and sameIn(i,mIn) then
    local moved=mMoved
    mIn=nil
    tw(mbSc,{Scale=1},.3,Enum.EasingStyle.Back)
    if moved then
      local p=mbtn.Position
      cfg.mpos={p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset}
      saveCfg()
    else
      setOpen(true)
    end
  end
end)
end

-- Theme-Dropdown (gleitet auf/zu, Eintraege blenden gestaffelt ein)
local applyTheme
local ddOpen=false
local ddItems={}
local function follow(t)
  task.spawn(function()
    local e=os.clock()
    while alive and os.clock()-e<t do
      body.CanvasPosition=Vector2.new(0,99999)
      RS.Heartbeat:Wait()
    end
  end)
end
local function setDD(open)
  if open and Z.mdOpen then Z.setMD(false) end
  ddOpen=open
  Z.ddTok=(Z.ddTok or 0)+1
  local tok=Z.ddTok -- schnelles Auf/Zu: veraltete Einblend-Delays duerfen nichts mehr anzeigen
  tw(ddRow,{Size=UDim2.new(1,0,0,open and Z.DDH or 0)},open and .5 or .3,QI)
  for i,e in ipairs(Z.cl and Z.cddItems or ddItems) do
    local it,sk=e[1],e[2]
    if open then it.BackgroundTransparency=1 it.TextTransparency=1 sk.Transparency=1 end
    task.delay(open and i*0.05 or 0,function()
      if tok~=Z.ddTok then return end
      local v=open and 0 or 1
      tw(it,{BackgroundTransparency=v,TextTransparency=v},.3)
      tw(sk,{Transparency=v},.3)
    end)
  end
  if open then follow(.55) end
end
Z.cddItems={}
do
local function buildDD(list,store)
  for idx,th in ipairs(list) do
    local col,rw=(idx-1)%2,(idx-1)//2
    local p=th[2]
    local full=(idx==#list and #list%2==1)
    local it=mk("TextButton",{Text=th[1],Position=full and UDim2.new(0,0,0,rw*32) or UDim2.new(col*0.5,col==1 and 3 or 0,0,rw*32),Size=full and UDim2.new(1,0,0,26) or UDim2.new(0.5,-3,0,26),BackgroundColor3=p.bg,TextColor3=p.acc,Font=Enum.Font.GothamBold,TextSize=12,AutoButtonColor=false,BorderSizePixel=0},ddRow)
    mk("UICorner",{CornerRadius=UDim.new(0,8)},it)
    local isc=mk("UIScale",{Scale=1},it)
    local sk=mk("UIStroke",{Color=p.acc,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},it)
    store[idx]={it,sk,th[1]}
    on(it.InputBegan,function(x) if isIn(x) then tw(isc,{Scale=0.94},.08) end end)
    on(it.InputEnded,function(x) if isIn(x) then tw(isc,{Scale=1},.3,Enum.EasingStyle.Back) end end)
    on(it.MouseButton1Click,function() applyTheme(th[1]) setDD(false) end)
  end
end
buildDD(THEMES,ddItems)
buildDD(Z.CTH,Z.cddItems)
end
applyTheme=function(name,quick)
  if not TM[name] then return end
  T,themeName=TM[name],name
  if Z.cl then cfg.ctheme=name else cfg.theme=name end
  Z.cry.Visible=(name=="Crystal")
  if Z.cl then
    mGrad.Color=ColorSequence.new(T.acc:Lerp(T.bg,0.5)) -- Claude Mode: ruhiger, einfarbiger Rahmen
  else
    mGrad.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,T.acc),ColorSequenceKeypoint.new(0.5,T.acc:Lerp(T.bg,0.75)),ColorSequenceKeypoint.new(1,T.acc)})
  end
  mbGrad.Color=mGrad.Color
  Z.titleG.Color=shineSeq(T)
  for _,e in ipairs(themed) do
    local v=e[3](T)
    if quick then e[1][e[2]]=v else tw(e[1],{[e[2]]=v},.4) end
  end
  for _,lst in ipairs({ddItems,Z.cddItems}) do
    for _,e in ipairs(lst) do
      local sel=e[3]==name
      if quick then e[2].Thickness=sel and 3 or 1 else tw(e[2],{Thickness=sel and 3 or 1},.3) end
    end
  end
  pcall(Z.skin)
  statsTxt()
  optTxt()
  ui()
  if not quick then saveCfg() end
end
on(Z.bTheme.MouseButton1Click,function() setDD(not ddOpen) end)

-- Claude Mode: nur Look. Flach, ruhig, Serifen-Titel, warme Farben. Keine Logik wird veraendert.
function Z.skin()
  local c=Z.cl
  Z.mg.Enabled=not c
  Z.hg.Visible=not c
  fx.Visible=not c
  Z.gS.Enabled=not c
  Z.mC.CornerRadius=UDim.new(0,c and 12 or 18)
  Z.bgC.CornerRadius=Z.mC.CornerRadius
  Z.mStroke.Thickness=c and 1.5 or 2
  title.Font=c and Enum.Font.Merriweather or Enum.Font.GothamBlack
  title.TextSize=c and 17 or 19
  title.Text=c and "ShinyEz Hub" or "SHINYEZ HUB"
  title.TextColor3=c and T.btxt or W
  Z.titleG.Enabled=not c
  Z.titleS.Enabled=not c
  for _,b in ipairs(Z.eq) do b.Visible=not c end
  div.Size=UDim2.new(1,-28,0,c and 1 or 2)
  div.BackgroundTransparency=c and 0.5 or 0
  Z.divG.Enabled=not c
  Z.bodyL.Padding=UDim.new(0,c and 9 or 6)
  for _,e in ipairs(Z.bl) do
    e[1].Font=c and Enum.Font.GothamMedium or Enum.Font.GothamBold
    e[2].CornerRadius=UDim.new(0,c and 8 or 10)
    e[3].Enabled=not c
    e[4].Visible=not c
  end
  for _,e in ipairs(Z.cb) do
    e[1].CornerRadius=UDim.new(0,c and 10 or 13)
    e[2].Enabled=not c
  end
  for _,l in ipairs(Z.ll) do l.Font=c and Enum.Font.GothamMedium or Enum.Font.GothamBold end
end

-- Mode-Dropdown (ShinyEz / Claude), gleiche Mechanik wie das Theme-Dropdown
Z.mdItems={}
for idx,m in ipairs({{"ShinyEz","shiny",TM.Turkey},{"Claude","claude",TM["Sonnet 5.5"]}}) do
  local p=m[3]
  local it=mk("TextButton",{Text=m[1],Position=UDim2.new((idx-1)*0.5,idx==2 and 3 or 0,0,0),Size=UDim2.new(0.5,-3,0,26),BackgroundColor3=p.bg,TextColor3=p.acc,Font=Enum.Font.GothamBold,TextSize=12,AutoButtonColor=false,BorderSizePixel=0},Z.mdRow)
  mk("UICorner",{CornerRadius=UDim.new(0,8)},it)
  local isc=mk("UIScale",{Scale=1},it)
  local sk=mk("UIStroke",{Color=p.acc,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},it)
  Z.mdItems[idx]={it,sk,m[2]}
  on(it.InputBegan,function(x) if isIn(x) then tw(isc,{Scale=0.94},.08) end end)
  on(it.InputEnded,function(x) if isIn(x) then tw(isc,{Scale=1},.3,Enum.EasingStyle.Back) end end)
  on(it.MouseButton1Click,function() Z.setMode(m[2]) end)
end
Z.mdOpen=false
function Z.mdMark()
  for _,e in ipairs(Z.mdItems) do e[2].Thickness=((e[3]=="claude")==Z.cl) and 3 or 1 end
end
function Z.ddMode()
  local list=Z.cl and Z.cddItems or ddItems
  for _,e in ipairs(ddItems) do e[1].Visible=not Z.cl end
  for _,e in ipairs(Z.cddItems) do e[1].Visible=Z.cl end
  Z.DDROWS=math.ceil(#list/2)
  Z.DDH=Z.DDROWS*32-6+8
  Z.mdMark()
end
function Z.setMD(open)
  if open and ddOpen then setDD(false) end
  Z.mdOpen=open
  Z.mdTok=(Z.mdTok or 0)+1
  local tok=Z.mdTok
  tw(Z.mdRow,{Size=UDim2.new(1,0,0,open and Z.MDH or 0)},open and .5 or .3,QI)
  for i,e in ipairs(Z.mdItems) do
    local it,sk=e[1],e[2]
    if open then it.BackgroundTransparency=1 it.TextTransparency=1 sk.Transparency=1 end
    task.delay(open and i*0.05 or 0,function()
      if tok~=Z.mdTok then return end
      local v=open and 0 or 1
      tw(it,{BackgroundTransparency=v,TextTransparency=v},.3)
      tw(sk,{Transparency=v},.3)
    end)
  end
  if open then follow(.55) end
end
function Z.setMode(m)
  Z.setMD(false)
  if (m=="claude")==Z.cl then return end
  setDD(false)
  Z.cl=(m=="claude")
  cfg.mode=m
  Z.ddMode()
  applyTheme(Z.cl and (TM[cfg.ctheme] and cfg.ctheme or "Sonnet 5.5") or (TM[cfg.theme] and cfg.theme or "Turkey"))
  saveCfg()
end
on(Z.bMode.MouseButton1Click,function() Z.setMD(not Z.mdOpen) end)

local alRun,alRestore
-- Anti-Lag (FPS-Boost, vollstaendig rueckgaengig machbar)
-- Aus: Partikel/Trails/Beams/Feuer/Rauch, Post-Effekte, Schatten (global + pro Part), Reflexionen, Terrain-Deko/Wellen.
-- Ruckelfrei: Aenderungen laufen in einer Warteschlange mit festem Zeitbudget pro Frame (max. ca. 2 ms).
do
local LS=game:GetService("Lighting")
local AL={on=false,orig=setmetatable({},{__mode="k"}),q={},qi=1,conn=nil,hb=nil,env=nil,rest={},ri=1}
local FX={ParticleEmitter=true,Trail=true,Beam=true,Smoke=true,Fire=true,Sparkles=true,PointLight=true,SpotLight=true,SurfaceLight=true,BloomEffect=true,BlurEffect=true,ColorCorrectionEffect=true,DepthOfFieldEffect=true,SunRaysEffect=true}
local function alApply(x)
  if FX[x.ClassName] then
    if AL.orig[x]==nil then
      if x.ClassName=="ParticleEmitter" then AL.orig[x]={x.Enabled,x.Lifetime} else AL.orig[x]=x.Enabled end
    end
    x.Enabled=false
    if x.ClassName=="ParticleEmitter" then x.Lifetime=NumberRange.new(0) end -- :Emit() ignoriert Enabled
  elseif x:IsA("BasePart") and not x:IsA("Terrain") then
    if x.CastShadow or x.Reflectance>0 then
      if AL.orig[x]==nil then AL.orig[x]={x.Reflectance,x.CastShadow} end
      x.Reflectance=0
      x.CastShadow=false
    end
  end
end
local function alStep(budget)
  local t=os.clock()
  local q=AL.q
  while AL.qi<=#q do
    local x=q[AL.qi]
    q[AL.qi]=false
    AL.qi+=1
    if x and x.Parent then pcall(alApply,x) end
    if os.clock()-t>budget then break end
  end
  if AL.qi>#q then AL.q={} AL.qi=1 end
end
function alRestore(budget)
  local t=os.clock()
  local r=AL.rest
  while AL.ri<=#r do
    local e=r[AL.ri]
    r[AL.ri]=false
    AL.ri+=1
    if e then
      local x,v=e[1],e[2]
      pcall(function()
        if x.Parent then
          if type(v)=="table" then
            if typeof(v[2])=="NumberRange" then x.Enabled,x.Lifetime=v[1],v[2] else x.Reflectance,x.CastShadow=v[1],v[2] end
          else x.Enabled=v end
        end
      end)
      AL.orig[x]=nil
    end
    if os.clock()-t>budget then break end
  end
  return AL.ri>#r
end
alRun=function(enable)
  AL.on=enable
  if AL.hb then AL.hb:Disconnect() AL.hb=nil end
  if AL.conn then AL.conn:Disconnect() AL.conn=nil end
  if AL.conn2 then AL.conn2:Disconnect() AL.conn2=nil end
  if enable then
    if not AL.env then
      local e={gs=LS.GlobalShadows}
      pcall(function() e.ql=settings().Rendering.QualityLevel end)
      pcall(function() local t=workspace.Terrain e.dec,e.ww,e.ws=t.Decoration,t.WaterWaveSize,t.WaterWaveSpeed end)
      AL.env=e
    end
    pcall(function() LS.GlobalShadows=false end)
    pcall(function() settings().Rendering.QualityLevel=Enum.QualityLevel.Level01 end) -- echter FPS-Hebel, wird beim Ausschalten zurueckgesetzt
    pcall(function() local t=workspace.Terrain t.Decoration=false t.WaterWaveSize=0 t.WaterWaveSpeed=0 end)
    for _,x in ipairs(LS:GetChildren()) do pcall(alApply,x) end
    AL.q=workspace:GetDescendants()
    AL.qi=1
    AL.conn=on(workspace.DescendantAdded,function(x) AL.q[#AL.q+1]=x end)
    AL.conn2=on(LS.DescendantAdded,function(x) AL.q[#AL.q+1]=x end) -- Post-Effekte, die spaeter in Lighting dazukommen
    AL.hb=on(RS.Heartbeat,function() alStep(0.002) end)
  else
    local e=AL.env
    if e then
      AL.env=nil
      pcall(function() LS.GlobalShadows=e.gs end)
      if e.ql then pcall(function() settings().Rendering.QualityLevel=e.ql end) end
      pcall(function() local t=workspace.Terrain t.Decoration,t.WaterWaveSize,t.WaterWaveSpeed=e.dec,e.ww,e.ws end)
    end
    local list={}
    for x,v in pairs(AL.orig) do list[#list+1]={x,v} end
    AL.rest,AL.ri=list,1
    AL.q,AL.qi={},1
    AL.hb=on(RS.Heartbeat,function()
      if alRestore(0.002) and AL.hb then
        AL.hb:Disconnect()
        AL.hb=nil
      end
    end)
  end
end
end

-- Optionen
local function cyc(b,key,list,after)
  on(b.MouseButton1Click,function()
    cfg[key]=cfg[key]%#list+1
    if after then after() end
    optTxt() saveCfg()
  end)
end
cyc(Z.bSize,"scale",SCALES,function() tw(uis,{Scale=SCALES[cfg.scale]},.4,Enum.EasingStyle.Back) task.delay(.5,clampMain) end)
cyc(Z.bVol,"ivol",K.VOLS)
cyc(Z.bTrans,"trans",TRANS,function() tw(main,{BackgroundTransparency=TRANS[cfg.trans]},.3) end)
on(Z.bLag.MouseButton1Click,function()
  cfg.lag=not cfg.lag
  alRun(cfg.lag)
  optTxt() saveCfg()
  st(cfg.lag and "Anti-Lag on" or "Anti-Lag off")
end)
on(Z.bIntro.MouseButton1Click,function()
  cfg.introM=cfg.introM%3+1
  cfg.intro=cfg.introM~=3
  if not cfg.intro then
    if introS then pcall(function() introS:Stop() introS:Destroy() end) introS=nil end
    if introG then pcall(function() introG:Destroy() end) introG=nil end
  end
  optTxt() saveCfg()
end)

-- Intro-Song: einmal beim Start (Datei .mp3/.ogg in ShinyEzHub/music/ oder ShinyEzHub/, Name mit "intro" wird bevorzugt)
local idbg,ilog,playIntro,ensureIntro
do
local INTRO_URL="https://raw.githubusercontent.com/ShoxHub/Shox-Hub-Ctd/main/intro.ogg"
local INTRO_URL2="https://files.catbox.moe/j5p4sg.ogg"
local function findIntro()
  for _,d in ipairs({MDIR,DIR}) do
    local ok,l=pcall(listfiles,d)
    if ok and type(l)=="table" then
      local first
      for _,f in ipairs(l) do
        local e=f:match("%.(%w+)$")
        e=e and e:lower()
        if e=="mp3" or e=="ogg" then
          if f:lower():find("intro",1,true) then return f end
          first=first or f
        end
      end
      if first then return first end
    end
  end
end

-- Beat-Intro v4.2 (Zeiten bleiben auf die 5,06-s-Intro-Datei abgestimmt)
-- Neu: Cinema-Balken, Scanlines, HUD-Ringe + Eck-Klammern, Decode-Buchstaben mit RGB-Split, Glitch-Streifen, Warp-Linien,
-- Blur + FOV-Punch auf die echte Spielwelt, Tippen-Untertitel mit Scanner-Punkt. Alles wird beim Ende/Skip/Unload sauber zurueckgesetzt.
local LET={"S","H","I","N","Y","E","Z","H","U","B"}
local BEATS={{0.05,1,"a"},{0.52,1,"b"},{0.84,0.6},{1.28,0.9},{1.58,0.5},{1.88,0.9},{2.11,0.6},{2.48,2.2,"drop"},{3.15,1},{3.74,1},{4.34,1.2},{4.75,1.7,"end"}}
local FADE0,FADE1=4.95,5.5
local GL={"#","$","%","&","@","*","+","=","?","/","<",">","0","1","X","Z"}
local function introFx(snd)
  local CM=Z.cl -- Claude Mode: ruhigeres Intro (kein Glitch/Shake/Warp/HUD-Klammern)
  local ig=mk("ScreenGui",{ResetOnSpawn=false,IgnoreGuiInset=true,Name=rname(),DisplayOrder=999},guiParent())
  pcall(function() if syn and syn.protect_gui then syn.protect_gui(ig) end end)
  introG=ig
  local cam=workspace.CurrentCamera
  local vp=cam.ViewportSize
  local base=math.clamp(math.min(vp.X*0.6/470,vp.Y*0.4/80),0.5,3)
  local fov0=cam.FieldOfView
  local blur
  pcall(function() blur=Instance.new("BlurEffect") blur.Size=0 blur.Parent=cam end)
  local done,hb=false,nil
  K.introCl=function() -- Kamera + Blur zuruecksetzen (Ende, Skip, Fehler, Unload)
    pcall(function() cam.FieldOfView=fov0 end)
    pcall(function() if blur then blur:Destroy() end end)
    K.introCl=nil
  end
  local H=math.floor(vp.Y*0.1) -- Hoehe der Cinema-Balken
  local bg=mk("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=T.bg,BackgroundTransparency=0.1,BorderSizePixel=0},ig)
  mk("UIGradient",{Rotation=90,Color=ColorSequence.new(T.bg:Lerp(T.acc,0.25),T.bg)},bg)
  -- Scanlines (laufen langsam nach unten)
  local SP=math.max(6,math.ceil(vp.Y/70))
  local scan=mk("Frame",{Position=UDim2.fromOffset(0,-SP),Size=UDim2.new(1,0,1,SP*2),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=1},ig)
  local SL={}
  if CM then scan.Visible=false end
  for i=0,math.ceil((vp.Y+SP*2)/SP) do
    SL[#SL+1]=mk("Frame",{Position=UDim2.fromOffset(0,i*SP),Size=UDim2.new(1,0,0,1),BackgroundColor3=C(0,0,0),BackgroundTransparency=0.86,BorderSizePixel=0},scan)
  end
  -- rotierende Lichtstrahlen (8 Linien durchs Zentrum = 16 Strahlen), flackern mit dem Beat
  local rays=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(2,2),BackgroundTransparency=1,BorderSizePixel=0},ig)
  local R={}
  for i=1,8 do
    local r=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(math.random(10,26)*base,2600),Rotation=(i-1)*22.5,BackgroundColor3=i%2==0 and T.pon or T.acc,BackgroundTransparency=1,BorderSizePixel=0},rays)
    mk("UIGradient",{Rotation=90,Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.5,0),NumberSequenceKeypoint.new(1,1)})},r)
    R[i]=r
  end
  local glow=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(620*base,620*base),BackgroundColor3=T.acc,BackgroundTransparency=0.92,BorderSizePixel=0},ig)
  mk("UICorner",{CornerRadius=UDim.new(1,0)},glow)
  -- HUD-Ringe (Boegen), drehen gegenlaeufig
  local arc=NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(0.22,0),NumberSequenceKeypoint.new(0.23,1),NumberSequenceKeypoint.new(0.5,1),NumberSequenceKeypoint.new(0.51,0),NumberSequenceKeypoint.new(0.72,0),NumberSequenceKeypoint.new(0.73,1),NumberSequenceKeypoint.new(1,1)})
  local RG={}
  for i,d in ipairs({{540,3,-34},{410,2,52},{300,4,-80}}) do
    local rf=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,-10),Size=UDim2.fromOffset(d[1]*base,d[1]*base),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=1},ig)
    mk("UICorner",{CornerRadius=UDim.new(1,0)},rf)
    local rs=mk("UIStroke",{Thickness=d[2],Color=i==2 and T.pon or T.acc,Transparency=1},rf)
    mk("UIGradient",{Transparency=arc},rs)
    RG[i]={f=rf,s=rs,sp=d[3],sz=d[1]}
  end
  local streak=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,-10),Size=UDim2.new(1,0,0,3),BackgroundColor3=W,BackgroundTransparency=1,BorderSizePixel=0,ZIndex=3},ig) -- Lens-Streifen, blitzt auf den Beats
  mk("UIGradient",{Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.5,0),NumberSequenceKeypoint.new(1,1)})},streak)
  -- Vignette: dunkle Raender
  local VG={}
  for _,v in ipairs({{UDim2.new(0,0,0,0),UDim2.new(1,0,.28,0),90},{UDim2.new(0,0,.72,0),UDim2.new(1,0,.28,0),270},{UDim2.new(0,0,0,0),UDim2.new(.25,0,1,0),0},{UDim2.new(.75,0,0,0),UDim2.new(.25,0,1,0),180}}) do
    local g=mk("Frame",{Position=v[1],Size=v[2],BackgroundColor3=C(0,0,0),BorderSizePixel=0,ZIndex=2},ig)
    mk("UIGradient",{Rotation=v[3],Transparency=NumberSequence.new(0.15,1)},g)
    VG[#VG+1]=g
  end
  local stage=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0},ig)
  local sc=mk("UIScale",{Scale=base},stage)
  local L={}
  local shine=shineSeq(T)
  local RED,CYA=C(255,40,90),C(0,225,255)
  for i,ch in ipairs(LET) do
    local x=-211+(i-1)*44+(i>=8 and 26 or 0)
    local w=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,x,.5,-10),Size=UDim2.fromOffset(44,70),BackgroundTransparency=1,BorderSizePixel=0},stage)
    local us=mk("UIScale",{Scale=1},w)
    local function tl2(col,z) return mk("TextLabel",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Text=ch,Font=CM and Enum.Font.Merriweather or Enum.Font.GothamBlack,TextSize=CM and 58 or 64,TextColor3=col,TextTransparency=1,ZIndex=z},w) end
    local sd=tl2(T.acc:Lerp(T.bg,0.6),1) -- Tiefen-Schatten, spreizt sich beim Beat
    sd.Position=UDim2.fromOffset(4,5)
    local cr=tl2(RED,2) -- RGB-Split
    local cc=tl2(CYA,2)
    local lb=tl2(W,3)
    local lg=mk("UIGradient",{Color=shine},lb)
    local lsk=mk("UIStroke",{Thickness=1,Color=T.acc,Transparency=1},lb)
    L[i]={w=w,us=us,lb=lb,sd=sd,cr=cr,cc=cc,lg=lg,sk=lsk,x=x,ch=ch,cur=ch,hit=-10,amp=0,rev=math.huge}
  end
  local line=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,52),Size=UDim2.fromOffset(0,4),BackgroundColor3=T.acc,BorderSizePixel=0},stage)
  local dot=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,52),Size=UDim2.fromOffset(16,8),BackgroundColor3=W,BackgroundTransparency=1,BorderSizePixel=0},stage) -- Scanner-Punkt auf der Linie
  mk("UICorner",{CornerRadius=UDim.new(1,0)},dot)
  local sub=mk("TextLabel",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,80),Size=UDim2.fromOffset(376,22),BackgroundTransparency=1,Text="",Font=Enum.Font.GothamBold,TextSize=15,TextColor3=T.sub,TextTransparency=1,TextTruncate=Enum.TextTruncate.AtEnd},stage)
  -- Cinema-Balken
  local barT=mk("Frame",{Size=UDim2.new(1,0,0,0),BackgroundColor3=C(0,0,0),BorderSizePixel=0,ZIndex=4},ig)
  local barB=mk("Frame",{AnchorPoint=Vector2.new(0,1),Position=UDim2.fromScale(0,1),Size=UDim2.new(1,0,0,0),BackgroundColor3=C(0,0,0),BorderSizePixel=0,ZIndex=4},ig)
  -- Eck-Klammern + HUD-Texte
  local CR={}
  local blen=math.floor(34*math.clamp(base,0.8,1.6))
  for _,c in ipairs({{0,0},{1,0},{0,1},{1,1}}) do
    local function bar(sz) return mk("Frame",{AnchorPoint=Vector2.new(c[1],c[2]),Size=sz,BackgroundColor3=T.acc,BackgroundTransparency=1,BorderSizePixel=0,ZIndex=4},ig) end
    CR[#CR+1]={sx=c[1],sy=c[2],h=bar(UDim2.fromOffset(blen,3)),v=bar(UDim2.fromOffset(3,blen))}
  end
  local VER=tostring(GAME.foot):match("v[%d%.]+") or "v3.12"
  local function hud(txt,ax,px)
    return mk("TextLabel",{AnchorPoint=Vector2.new(ax,1),Position=UDim2.new(px,ax==0 and 30 or -30,1,-(H+30)),Size=UDim2.fromOffset(200,14),BackgroundTransparency=1,Text="",TextXAlignment=ax==0 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right,Font=Enum.Font.GothamBold,TextSize=11,TextColor3=T.acc,TextTransparency=1,ZIndex=4},ig)
  end
  local hL,hR=hud("",0,0),hud("",1,1)
  local fl=mk("Frame",{Size=UDim2.fromScale(1,1),BackgroundColor3=T.acc,BackgroundTransparency=1,BorderSizePixel=0,ZIndex=5},ig)
  local skip=mk("TextButton",{AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-14,0,14),Size=UDim2.fromOffset(78,32),BackgroundColor3=T.btn,Text="Skip",TextColor3=T.btxt,Font=Enum.Font.GothamBold,TextSize=14,AutoButtonColor=false,BorderSizePixel=0,ZIndex=10},ig)
  mk("UICorner",{CornerRadius=UDim.new(0,9)},skip)
  local skS=mk("UIStroke",{Color=T.acc,Thickness=1,Transparency=0.55,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},skip)
  local skU=mk("UIScale",{Scale=1},skip)
  on(skip.InputBegan,function(x) if isIn(x) then tw(skU,{Scale=0.93},.08) end end)
  on(skip.InputEnded,function(x) if isIn(x) then tw(skU,{Scale=1},.3,Enum.EasingStyle.Back) end end)
  local PAL={T.acc,T.pon,W,T.acc:Lerp(W,0.5)}
  local tl,bi,pulse,shake,flashA,ul,rayA,gl=0,1,0,0,0,0,0,0
  local leafT,emT=0,0
  local lite,fa,fc=false,0,0 -- Lite-Modus: bei niedriger FPS weniger Effekte
  local PT={ -- Theme-Partikel: {Intervall, Modus, Farben, Groesse min, max}
    Turkey={0.09,"burst",{C(214,90,20),C(240,170,40),C(150,60,20),C(190,120,30)},8,14},
    Natural={0.09,"burst",{C(60,160,60),C(110,200,80),C(30,110,50),C(170,220,90)},8,14},
    Gold={0.06,"burst",{C(255,200,60),C(255,230,130),C(220,160,20),W},4,9},
    Frost={0.04,"fall",{W,C(190,230,255),C(120,200,255)},4,9},
    Crystal={0.05,"fall",{C(150,235,255),C(70,200,255),W},3,8},
    Lava={0.035,"rise",{C(255,100,20),C(255,170,40),C(255,60,10)},4,10},
    Blood={0.07,"fall",{C(255,50,50),C(160,10,10),C(220,30,30)},3,6},
    Toxic={0.05,"rise",{C(60,255,110),C(190,255,60),C(30,200,80)},5,12},
    ["Sonnet 5.5"]={0.14,"rise",{C(217,119,87),C(212,162,127),C(250,249,245)},3,6},
    ["Opus 5.5"]={0.16,"rise",{C(212,162,127),C(150,146,136),C(245,243,236)},2,5},
    ["Mythos"]={0.11,"fall",{C(106,155,204),C(200,220,240),W},3,6},
    ["Fable 5.2"]={0.12,"fall",{C(140,168,104),C(200,220,160),C(90,120,70)},4,8},
    ["Haiku 5.5"]={0.16,"rise",{C(204,102,70),C(212,162,127)},3,5},
    ["Ivory"]={0.16,"fall",{C(150,110,60),C(196,170,120)},3,6},
  }
  local function spark(n,wide)
    if done then return end
    if lite then n=math.ceil(n/2) end
    if CM then n=math.ceil(n/3) end
    for _=1,n do
      local a=math.random()*math.pi*2
      local d=(wide and 340 or 150)*(0.4+math.random()*0.8)
      local sx=L[math.random(1,#L)].x
      local sz=math.random(4,10)
      local p=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,sx,.5,-10),Size=UDim2.fromOffset(sz,sz),Rotation=math.random(0,90),BackgroundColor3=PAL[math.random(1,#PAL)],BorderSizePixel=0},stage)
      tw(p,{Position=UDim2.new(.5,sx+math.cos(a)*d,.5,-10+math.sin(a)*d),BackgroundTransparency=1,Size=UDim2.fromOffset(2,2),Rotation=p.Rotation+math.random(-200,200)},0.65)
      task.delay(0.7,function() p:Destroy() end)
    end
  end
  local function ring(th,col)
    if done then return end
    if CM then th=math.max(1,th*0.4) end
    local r=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,-10),Size=UDim2.fromOffset(40,40),BackgroundTransparency=1,BorderSizePixel=0},stage)
    mk("UICorner",{CornerRadius=UDim.new(1,0)},r)
    local sk=mk("UIStroke",{Thickness=th,Color=col or T.acc},r)
    tw(r,{Size=UDim2.fromOffset(950,950)},0.7)
    tw(sk,{Transparency=1},0.7)
    task.delay(0.8,function() r:Destroy() end)
  end
  local function slice(n) -- Glitch-Streifen quer ueber den Screen
    if done or lite or CM then return end
    for _=1,n do
      local y,h,w=math.random(),math.random(3,16),math.random(25,70)/100
      local x=math.random()*(1-w)
      local g=mk("Frame",{Position=UDim2.fromScale(x,y),Size=UDim2.new(w,0,0,h),BackgroundColor3=PAL[math.random(1,#PAL)],BackgroundTransparency=0.3,BorderSizePixel=0,ZIndex=3},ig)
      tw(g,{Position=UDim2.fromScale(x+(math.random()-.5)*0.25,y),BackgroundTransparency=1},0.12+math.random()*0.12,Enum.EasingStyle.Linear)
      task.delay(0.35,function() g:Destroy() end)
    end
  end
  local function warp(n) -- Speed-Linien fliegen nach links/rechts raus
    if done or CM then return end
    if lite then n=math.ceil(n/2) end
    for _=1,n do
      local y=0.5+(math.random()-.5)*0.9
      local dir=math.random()<0.5 and -1 or 1
      local g=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,y),Size=UDim2.fromOffset(math.random(120,420),math.random(2,5)),BackgroundColor3=PAL[math.random(1,#PAL)],BackgroundTransparency=0.15,BorderSizePixel=0,ZIndex=3},ig)
      tw(g,{Position=UDim2.fromScale(.5+dir*0.85,y),BackgroundTransparency=1},0.4+math.random()*0.3,Enum.EasingStyle.Quad)
      task.delay(0.8,function() g:Destroy() end)
    end
  end
  local function finish(stop)
    if done then return end
    done=true
    if hb then hb:Disconnect() end
    if K.introCl then K.introCl() end
    if stop then
      pcall(function() snd:Stop() snd:Destroy() end)
      if introS==snd then introS=nil end
    end
    if introG==ig then introG=nil end
    ig:Destroy()
  end
  on(skip.MouseButton1Click,function() finish(true) end)
  local function fire(b)
    local s,kind=b[2],b[3]
    pulse=math.max(pulse,0.05+0.07*s)
    shake=math.max(shake,8*s)
    flashA=math.max(flashA,math.min(0.14*s,0.45))
    rayA=math.max(rayA,0.6*s)
    gl=math.max(gl,0.4*s)
    fl.BackgroundColor3=T.acc
    local a,z,amp=1,#L,0.3*s
    if kind=="a" then a,z,amp=1,7,1.7 elseif kind=="b" then a,z,amp=8,10,1.7 end
    for i=a,z do
      local e=L[i]
      e.hit=tl+(i-a)*0.035
      e.amp=amp
      if amp>1 then e.rev=e.hit end
    end
    ring(2+s*1.5)
    if kind=="drop" then
      -- Drop: Weiss-Blitz, Zoom-Punch, starkes Zittern, Strahlen-Explosion, vierfache Schockwelle, Glitch + Warp
      pulse=0.65 shake=44 flashA=1 rayA=3 gl=2.2
      fl.BackgroundColor3=W
      ring(8) task.delay(0.1,function() ring(5,W) end) task.delay(0.22,function() ring(3) end) task.delay(0.34,function() ring(2,W) end)
      spark(60,true) slice(10) warp(14)
    elseif kind=="end" then
      pulse=0.4 shake=26 flashA=0.85 rayA=2.2 gl=1.4
      ring(6) ring(3,W) spark(40,true) slice(6) warp(8)
    else
      spark(math.floor(6*s)+3,false)
      if s>=0.9 then slice(2) end
    end
    if CM then shake=0 pulse*=0.45 flashA*=0.4 gl=0 rayA=0 end
  end
  local function scr(lab,txt,n,lock) -- Tipp-Effekt: n Zeichen stehen, das naechste flackert als Glitch-Zeichen
    local o=txt:sub(1,n)
    if n<#txt and lock then o=o..GL[math.random(#GL)] end
    if lab.Text~=o then lab.Text=o end
  end
  local function step(dt)
    if done then return end
    if snd.IsPlaying then tl=snd.TimePosition else tl+=dt end
    while BEATS[bi] and tl>=BEATS[bi][1] do fire(BEATS[bi]) bi+=1 end
    if not lite then -- FPS messen (Frames 6-40): unter ca. 38 FPS -> Lite
      fc+=1
      if fc>5 then fa+=dt end
      if fc==40 then
        if fa/35>1/38 then lite=true scan.Visible=false ilog("intro lite mode") end
      end
    end
    local f=math.clamp((tl-FADE0)/(FADE1-FADE0),0,1)
    local nf=1-f
    pulse*=math.exp(-dt*7) shake*=math.exp(-dt*9) flashA*=math.exp(-dt*8) rayA*=math.exp(-dt*3) gl*=math.exp(-dt*9)
    local sh=(not CM and shake>0.3) and shake or 0
    stage.Position=UDim2.new(.5,(math.random()-.5)*2*sh,.5,(math.random()-.5)*2*sh)
    stage.Rotation=(math.random()-.5)*0.3*sh
    sc.Scale=base*(1+pulse)*(1+f*0.5)
    -- echte Spielwelt: FOV-Punch + Blur hinter dem halbtransparenten Hintergrund (Scheibenglas-Look), beides faded am Ende raus
    pcall(function() cam.FieldOfView=fov0-(pulse*20+math.min(tl,FADE0)*1.2*nf)*(CM and 0.25 or 1) end)
    if blur then blur.Size=math.clamp((6+pulse*40+flashA*20)*nf*(CM and 0.6 or 1),0,30) end
    fl.BackgroundTransparency=1-flashA
    bg.BackgroundTransparency=0.1+0.9*f
    if not lite then scan.Position=UDim2.fromOffset(0,-SP+(tl*34)%SP) end
    if f>0 and not lite then for _,l in ipairs(SL) do l.BackgroundTransparency=0.86+0.14*f end end
    glow.BackgroundTransparency=math.max(0.93-pulse*0.9-flashA*0.4,0)*nf+f
    glow.Size=UDim2.fromOffset((620+pulse*500)*base,(620+pulse*500)*base)
    rays.Rotation=tl*12+pulse*30
    local rt=CM and 1 or (nf*math.clamp(0.93-rayA*0.4,0.3,0.97)+f)
    for _,r in ipairs(R) do r.BackgroundTransparency=rt end
    for _,g in ipairs(VG) do g.BackgroundTransparency=f end
    streak.Size=UDim2.new(0.3+math.min(rayA,3)*0.25,0,0,2+rayA*7)
    streak.BackgroundTransparency=math.max(1-math.min(rayA*0.6,0.95),f)
    -- Ringe
    local ra=math.clamp((tl-0.25)/0.4,0,1)
    for i,r in ipairs(RG) do
      r.f.Rotation=tl*r.sp+pulse*60*(i%2==0 and 1 or -1)
      local z=(r.sz+pulse*120*i)*base
      r.f.Size=UDim2.fromOffset(z,z)
      r.s.Transparency=math.clamp(1-((CM and 0.3 or 0.75)*ra+flashA*0.25)*nf,0,1)
    end
    -- Cinema-Balken
    local bh=CM and 0 or math.floor(H*math.clamp(tl/0.45,0,1)*nf)
    barT.Size=UDim2.new(1,0,0,bh)
    barB.Size=UDim2.new(1,0,0,bh)
    -- Eck-Klammern schnappen ab 0.84 s ein
    local bk=math.clamp((tl-0.84)/0.4,0,1)
    bk=1-(1-bk)^3
    for _,c in ipairs(CR) do
      local hx,vy=c.sx==0 and 1 or -1,c.sy==0 and 1 or -1
      local pos=UDim2.new(c.sx,hx*(22+(1-bk)*70),c.sy,vy*(H+22+(1-bk)*40))
      c.h.Position=pos c.v.Position=pos
      local tr=CM and 1 or math.max(1-bk*(0.35+flashA*0.65),f)
      c.h.BackgroundTransparency=tr c.v.BackgroundTransparency=tr
    end
    -- HUD-Texte (tippen)
    if tl>=2.48 then
      scr(hL,CM and "CLAUDE MODE" or "BOOT SEQUENCE",math.floor((tl-2.48)*30),true)
      scr(hR,CM and (VER.."  |  ready") or (VER.."  //  ONLINE"),math.floor((tl-2.48)*30),true)
      hL.TextTransparency=math.max(0.2,f)
      hR.TextTransparency=math.max(0.2,f)
    end
    -- Buchstaben
    local swp=(tl*0.85)%2.4-1.2
    for i,e in ipairs(L) do
      local age=tl-e.hit
      local d=age>=0 and math.exp(-age*5.5) or 0
      local sl=(e.amp>1 and age>=0 and age<0.22) and (1-age/0.22)^2*(CM and 90 or 220) or 0 -- Buchstaben stuerzen von oben rein
      local vis=tl>=e.rev
      local ra2=tl-e.rev
      local ch=e.ch
      if vis and ra2<0.2 then ch=GL[math.random(#GL)] end -- Decode: kurz Zufallszeichen, dann das echte
      if e.cur~=ch then e.cur=ch e.lb.Text=ch e.cr.Text=ch e.cc.Text=ch e.sd.Text=ch end
      local tp=vis and f or 1
      e.lb.TextTransparency=tp
      e.sd.TextTransparency=math.max(tp,0.35)
      local ab=1.2+pulse*26+gl*16 -- RGB-Split: immer leichter Rand, auf Beats/Drop stark
      e.cr.Position=UDim2.fromOffset(-ab,0)
      e.cc.Position=UDim2.fromOffset(ab,0)
      local ta=CM and 1 or math.max(math.clamp(1-ab/10,0.3,1),tp)
      e.cr.TextTransparency=ta e.cc.TextTransparency=ta
      e.sd.Position=UDim2.fromOffset(4+pulse*30,5+pulse*22)
      local fl2=vis and math.sin(tl*3+i*0.7)*2.5*ul or 0 -- sanftes Schweben
      e.w.Position=UDim2.new(.5,e.x,.5,-10-sl-fl2-(age>=0 and math.abs(math.sin(age*12))*(CM and 9 or 22)*d or 0))
      e.w.Rotation=age>=0 and math.sin(age*10)*(CM and 2 or 7)*d*(i%2==0 and 1 or -1) or 0
      e.us.Scale=1+(age>=0 and e.amp*(CM and 0.35 or 1)*math.exp(-age*8) or 0)
      local gg=(age>=0 and vis) and math.exp(-age*6) or 0
      e.sk.Thickness=1+gg*3.5
      e.sk.Transparency=1-0.9*gg*(1-tp)
      e.lg.Offset=Vector2.new(math.clamp(swp-(i-1)*0.16+gg*0.6,-1,1),0)
    end
    if tl>=0.84 then ul=math.min(1,ul+dt*3.5) end
    line.Size=UDim2.fromOffset(376*ul,4)
    line.BackgroundTransparency=f
    dot.Position=UDim2.new(.5,math.sin(tl*3.2)*188*ul,.5,52)
    dot.BackgroundTransparency=(ul>=1 and tl>=2.48) and math.max(0.1,f) or 1
    -- Untertitel tippt sich ein
    if tl>=3.15 then
      local txt=tostring(GAME.sub):upper()
      scr(sub,txt,math.floor((tl-3.15)*26),true)
      sub.TextTransparency=math.max(0,f)
    end
    skip.BackgroundTransparency=f
    skip.TextTransparency=f
    skS.Transparency=math.max(0.55,f)
    -- Funken fliegen aus dem Logo
    emT-=dt
    if emT<=0 and tl<FADE0 then
      emT=CM and 0.16 or (lite and 0.06 or 0.02)
      local es=math.random(3,7)
      local sx=L[math.random(1,#L)].x
      local ang=-math.pi/2+(math.random()-.5)*1.7
      local dist=90+math.random()*190
      local em=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,sx,.5,-10),Size=UDim2.fromOffset(es,es),BackgroundColor3=PAL[math.random(1,2)],BorderSizePixel=0,Rotation=math.random(0,90),ZIndex=0},stage)
      mk("UICorner",{CornerRadius=UDim.new(1,0)},em)
      local ed=0.8+math.random()*0.9
      tw(em,{Position=UDim2.new(.5,sx+math.cos(ang)*dist,.5,-10+math.sin(ang)*dist),BackgroundTransparency=1,Size=UDim2.fromOffset(1,1)},ed,Enum.EasingStyle.Sine)
      task.delay(ed+0.1,function() em:Destroy() end)
    end
    local P=PT[themeName]
    if P and tl<FADE0 then -- Theme-Partikel: burst = aus dem Logo, fall = von oben (Schnee/Kristall/Blut), rise = von unten (Lava/Toxic)
      leafT-=dt
      if leafT<=0 then
        leafT=P[1]*(lite and 2.5 or 1)
        local col=P[3][math.random(1,#P[3])]
        local sz=math.random(P[4],P[5])
        local lf,dur
        if P[2]=="burst" then
          local a2=math.random()*math.pi*2
          local dd=150+math.random()*190
          local sx=L[math.random(1,#L)].x
          lf=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,sx,.5,-10),Size=UDim2.fromOffset(sz,math.ceil(sz*0.6)),Rotation=math.random(0,360),BackgroundColor3=col,BorderSizePixel=0,ZIndex=0},stage)
          dur=1.0+math.random()*0.9
          tw(lf,{Position=UDim2.new(.5,sx+math.cos(a2)*dd,.5,-10+math.sin(a2)*dd+70),Rotation=lf.Rotation+math.random(-360,360),BackgroundTransparency=1},dur,Enum.EasingStyle.Sine)
        else
          local x=math.random()
          local rise=P[2]=="rise"
          lf=mk("Frame",{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(x,rise and 1.05 or -0.05),Size=UDim2.fromOffset(sz,themeName=="Blood" and sz*3 or sz),BackgroundColor3=col,BackgroundTransparency=0.15,BorderSizePixel=0,ZIndex=3},ig)
          dur=(rise and 1.4 or 1.8)+math.random()*1.4
          tw(lf,{Position=UDim2.fromScale(x+(math.random()-.5)*0.18,rise and -0.05 or 1.05),BackgroundTransparency=rise and 1 or 0.6},dur,Enum.EasingStyle.Linear)
        end
        mk("UICorner",{CornerRadius=UDim.new(1,0)},lf)
        task.delay(dur+0.1,function() lf:Destroy() end)
      end
    end
    if tl>=FADE1 then finish(false) end
  end
  hb=on(RS.Heartbeat,function(dt)
    local okS,eS=pcall(step,dt)
    if not okS then -- ein Fehler pro Frame wuerde das Vollbild-Overlay sonst fuer immer stehen lassen
      ilog("intro step error: "..tostring(eS))
      finish(false)
    end
  end)
end
function playIntro()
  if not cfg.intro then return end
  if not (listfiles and getcustomasset) then st("Intro: listfiles/getcustomasset missing") return end
  local f=findIntro()
  if not f then st("Intro: no file in "..MDIR) return end
  local ok,id=pcall(getcustomasset,f)
  if not ok or not id then st("Intro: load error") return end
  local s=Instance.new("Sound")
  s.Volume=K.VOLS[cfg.ivol] or 0.6 s.SoundId=id s.Looped=false
  s.Parent=game:GetService("SoundService")
  introS=s
  on(s.Ended,function() if introS==s then introS=nil end s:Destroy() end)
  s:Play()
  local w=os.clock()
  while alive and s.Parent and not s.IsPlaying and os.clock()-w<8 do task.wait(0.05) end
  if not alive or not cfg.intro then return end
  if not s.IsPlaying and not s.IsLoaded then
    s:Destroy() if introS==s then introS=nil end
    st("Intro: failed to load (format?)")
    return
  end
  local okI,eI=pcall(introFx,s) -- Fehler im Intro darf nie ein haengendes Vollbild-Overlay hinterlassen
  if not okI then
    ilog("introFx error: "..tostring(eI))
    pcall(function() if introG then introG:Destroy() end end)
    introG=nil
  end
end

-- Auto-Download des Intro-Songs (findIntro/introFx/playIntro bleiben unveraendert)
-- Probiert INTRO_URL (GitHub raw), danach INTRO_URL2 (Reserve). Jede Antwort wird per Dateikopf (OggS/ID3/MP3) geprueft.
idbg={}
function ilog(s) idbg[#idbg+1]=os.date("%H:%M:%S").." "..s end
local function audioExt(b)
  if type(b)~="string" or #b<1000 or #b>8*1024*1024 then return nil end -- Groessenlimit: kein Riesen-Download
  local h=b:sub(1,4)
  if h=="OggS" then return "ogg" end
  -- MP3: ID3-Tag oder Frame-Sync (0xFF + oberste 3 Bit des 2. Bytes); nur "erstes Byte = 255" liess auch fremde Dateien durch
  if h:sub(1,3)=="ID3" or (b:byte(1)==255 and bit32.band(b:byte(2) or 0,0xE0)==0xE0) then return "mp3" end
  return nil
end
local function dlData(url)
  local rq=request or http_request or (syn and syn.request)
  if rq then
    local ok,r=pcall(rq,{Url=url,Method="GET"})
    if ok and type(r)=="table" then
      ilog("request status="..tostring(r.StatusCode).." len="..tostring(type(r.Body)=="string" and #r.Body or "-"))
      local ext=audioExt(r.Body)
      if ext then return r.Body,ext end
      if type(r.Body)=="string" then ilog("request body head="..(r.Body:sub(1,4):gsub("[^%w]","?"))) end
    else ilog("request failed: "..tostring(r)) end
  else ilog("no request function") end
  local ok,b=pcall(function() return game:HttpGet(url) end)
  if ok then
    ilog("HttpGet len="..tostring(type(b)=="string" and #b or "-"))
    local ext=audioExt(b)
    if ext then return b,ext end
  else ilog("HttpGet failed: "..tostring(b)) end
end
function ensureIntro()
  if not cfg.intro then return end
  if not (writefile and listfiles and getcustomasset) then ilog("executor lacks writefile/listfiles/getcustomasset") return end
  local f=findIntro()
  if f then ilog("intro file exists: "..tostring(f)) return end
  st("Intro: downloading...")
  local data,ext
  for n,u in ipairs({INTRO_URL,INTRO_URL2}) do
    if u~="" then
      ilog("try url"..n..": "..u)
      data,ext=dlData(u)
      if data then ilog("url"..n.." ok, len="..#data) break end
    end
  end
  if not data then st("Intro: download failed (Copy Log)") ilog("download failed") return end
  local p=MDIR.."/intro."..ext
  local okw,e=pcall(writefile,p,data)
  ilog("writefile ok="..tostring(okw).." err="..tostring(e).." len="..#data)
  if not okw then st("Intro: could not save file") return end
  local okr,back=pcall(readfile,p)
  ilog("readback len="..tostring(okr and #back or back))
  ilog("findIntro now: "..tostring(findIntro()))
end
end

G.ShinyEzOff=function()
  alive=false rec,play=false,false gen+=1
  G.ShinyEzH=nil
  G.ShinyEzAK=false
  pcall(saveCfg)
  pcall(function() if introS then introS:Stop() introS:Destroy() end end)
  pcall(function() if introG then introG:Destroy() end end)
  pcall(function() if K.introCl then K.introCl() end end)
  pcall(alRun,false)
  pcall(alRestore,1e9)
  for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end
  for b,e in pairs(bconns) do pcall(function() e[1]:Disconnect() e[2]:Disconnect() end) bconns[b]=nil end
  pcall(function() if RM.stop then RM.stop(true) end end)
  gui:Destroy()
end

-- Aufnahme
local function add(tt,k,p,m,a)
  if #steps>=15000 then return end
  local e={}
  for i=1,a.n do e[i]=enc(a[i]) end
  if k=="R" or k=="B" then
    local key=k..HS:JSONEncode({p,tostring(m),e})
    if key==lastK and tt-lastT<K.DEDUP then return end
    lastK,lastT=key,tt
  end
  local s={t=tt,k=k,p=p,m=m,a=e,n=a.n}
  steps[#steps+1]=s
  return s
end
-- Smart Learn: unbekannte Remotes (z.B. neue Spiele) live einordnen, ohne dass Namen bekannt sein muessen.
--  Platzieren = Remote mit Position, danach erscheint innerhalb von ca. 4 s ein neuer Tower (Model) nahe dieser Position.
--  Upgrade/Sell = ein Argument ist eine bekannte Tower-Id (Name eines Towers im Container) oder ein Tower-Instance.
-- Pro Remote-Name und Aktions-Code max. 10 Versuche, Ergebnis wird pro Game gespeichert (ShinyEzHub/learned_<GameId>.json).
function K.argHit(v,d,ids)
  local t=typeof(v)
  if t=="string" then return ids[v] and v or nil end
  if t=="Instance" then
    for id,x in pairs(ids) do
      if v==x or v:IsDescendantOf(x) then return id end
    end
  elseif t=="table" and d<3 then
    for _,x in pairs(v) do
      local r=K.argHit(x,d+1,ids)
      if r then return r end
    end
  end
end
function K.learn(s,remote,a,strict) -- strict (Remoter im Hintergrund): nur ruhende Objekte als Tower + erst nach 2 Bestaetigungen speichern, damit Remotes mit Position (Faehigkeiten, Zielen) nie als Platzieren gelernt werden
  local nm=remote.Name
  local tk=nm..":"..tostring(K.code(s) or "")
  K.TRY[tk]=(K.TRY[tk] or 0)+1
  if K.TRY[tk]>10 then return end
  local pos=K.posOf(s)
  if pos then
    local added,set={},{}
    local c=workspace.DescendantAdded:Connect(function(x) added[#added+1]=x set[x]=true end)
    task.wait(4) -- Server kann langsam sein
    c:Disconnect()
    local p0={}
    for _,x in ipairs(added) do p0[x]=x.Parent and pv(x) end
    task.wait(0.4)
    local Plrs=game:GetService("Players")
    local best,bd
    for pass=1,strict and 1 or 2 do -- Durchgang 1: nur ruhende Objekte (Tower, keine Gegner/Projektile), Durchgang 2: alles
      if best then break end
      for _,x in ipairs(added) do
        if x.Parent and not set[x.Parent] and x:IsA("PVInstance") and not x:IsA("Terrain") then
          local anc=x:FindFirstAncestorWhichIsA("Model")
          local chr=(x:IsA("Model") and Plrs:GetPlayerFromCharacter(x)) or (anc and Plrs:GetPlayerFromCharacter(anc))
          local px=pv(x)
          if not chr and px and not x:IsDescendantOf(workspace.CurrentCamera) and (pass==2 or (p0[x] and (px-p0[x]).Magnitude<0.5)) then
            local d=(px-pos).Magnitude
            if d<=K.NEAR then
              local isM=x:IsA("Model")
              if not best or (isM and not best:IsA("Model")) or (isM==best:IsA("Model") and d<bd) then best,bd=x,d end
            end
          end
        end
      end
    end
    if best then
      if strict then K.CF=K.CF or {} K.CF[nm]=(K.CF[nm] or 0)+1 if K.CF[nm]<2 then return end end
      K.ADDS[nm]=true K.LRN.add[nm]=true
      if not K.TC and best.Parent and best.Parent~=workspace and best.Parent~=game then K.TC=path(best.Parent) end -- nie den ganzen Workspace als Tower-Container lernen
      s.tid=K.okId(best.Name) and best.Name or K.sid(best)
      K.saveLrn()
      pcall(optTxt)
    end
    return -- Remotes mit Position werden nie als Upgrade/Sell eingestuft
  end
  local ids=gather()
  if next(ids)==nil then return end
  for i=1,a.n do
    if K.argHit(a[i],1,ids) then
      if strict then K.CF=K.CF or {} K.CF[nm]=(K.CF[nm] or 0)+1 if K.CF[nm]<2 then return end end
      K.USE[nm]=true K.LRN.use[nm]=true
      K.saveLrn()
      pcall(optTxt)
      return
    end
  end
end
G.ShinyEzH=function(self,m,...)
  if alive and RM.on and RM.cap then pcall(RM.cap,self,m,...) end -- Remoter: sieht alle Remotes, auch ohne REC
  if not (alive and rec) or K.saving then return end
  local tt,a=os.clock()-t0,table.pack(...)
  K.pend+=1
  task.spawn(function() pcall(function()
    if typeof(self)=="Instance" and not K.IGNORE[self.Name] then
      local s=add(tt,"R",path(self),m,a)
      local kd=s and K.kind(self.Name,s)
      if s and kd=="add" then
        local bf=gather()
        local id,n=newId(bf,s)
        if id then s.tid=id st("Tower-Id "..id:sub(1,8).." ("..n..")")
        else st("Tower-Id: none ("..n..")") end
      elseif s and kd=="use" then
        if not idloc then
          idloc=true
          s.loc=locate(K.uidOf(s))
        end
      elseif s then
        K.learn(s,self,a)
      end
    end
  end) K.pend-=1 end)
end
-- Namecall-Hook: Anti-Kick (lp:Kick) + Remote-Aufnahme. Wird pro Session nur einmal installiert.
if not G.ShinyEzHook then
  G.ShinyEzHook=pcall(function()
    local o
    o=hookmetamethod(game,"__namecall",newcclosure(function(self,...)
      local m=getnamecallmethod()
      if G.ShinyEzAK and self==lp and type(m)=="string" and m:lower()=="kick" then
        local f=G.ShinyEzKick
        if f then pcall(f,"Kick (namecall) geblockt",...) end
        return
      end
      local h=G.ShinyEzH
      if h and (m=="FireServer" or m=="InvokeServer") and not checkcaller() then
        pcall(h,self,m,...)
        pcall(setnamecallmethod,m)
      end
      return o(self,...)
    end))
  end)
end
-- Zusatz-Hook: Aufrufe ohne Namecall (remote.FireServer(remote,...) oder gecachte Funktion) sieht der Namecall-Hook nicht. Doppelte Treffer filtert add() per DEDUP.
if not G.ShinyEzFH then
  local okAny=false
  for cls,fn in pairs({RemoteEvent="FireServer",UnreliableRemoteEvent="FireServer",RemoteFunction="InvokeServer"}) do
    local okc=pcall(function()
      local inst=Instance.new(cls)
      local o
      o=hookfunction(inst[fn],newcclosure(function(self,...)
        local h=G.ShinyEzH
        if h and not checkcaller() then pcall(h,self,fn,...) end
        return o(self,...)
      end))
      inst:Destroy()
    end)
    if okc then okAny=true end
  end
  G.ShinyEzFH=okAny -- nur true, wenn wirklich ein Hook installiert wurde (vorher immer true -> "Hook missing" erschien nie)
end
if not (G.ShinyEzHook or G.ShinyEzFH) then st("Hook missing: remotes cannot be seen!")
elseif not (G.ShinyEzHook or G.ShinyEzKF) then st("Hook missing: Anti-Kick inactive!") end
local hooked=setmetatable({},{__mode="k"})
local pg=lp:WaitForChild("PlayerGui")
local function unhookBtn(b)
  local e=bconns[b]
  if e then
    pcall(function() e[1]:Disconnect() e[2]:Disconnect() end)
    bconns[b]=nil
  end
  hooked[b]=nil
end
local function hookBtn(b)
  if b:IsA("GuiButton") and not hooked[b] and not b:IsDescendantOf(gui) and not (introG and b:IsDescendantOf(introG)) then
    hooked[b]=true
    local c1=b.Activated:Connect(function()
      if rec and not K.saving then add(os.clock()-t0,"B",path(b),b:IsA("TextButton") and b.Text or "",{n=0}) end
    end)
    -- Verbindung wird getrennt, sobald der Button aus dem PlayerGui verschwindet
    local c2=b.AncestryChanged:Connect(function()
      if not b:IsDescendantOf(pg) then unhookBtn(b) end
    end)
    bconns[b]={c1,c2}
  end
end
for _,o in ipairs(pg:GetDescendants()) do hookBtn(o) end
on(pg.DescendantAdded,hookBtn)

-- Effekte pro Frame (Rahmen-Rotation, Titel-Glanz, Puls bei Record/Play) + Anzeige alle 0.5s
-- Stats: Gesamtzeit laeuft live mit und wird alle 15 s gespeichert (bleibt auch bei Rejoin/Kick erhalten)
local pulsers={{Z.bRec,function() return rec end},{Z.bPlay,function() return play end}}
local ac2,rot,stSave=0,0,0
on(RS.Heartbeat,function(dt)
  local c=os.clock()
  rot=(rot+dt*((rec or play) and 140 or 50))%360
  mGrad.Rotation=rot
  mbGrad.Rotation=rot
  Z.titleG.Offset=Vector2.new((c*0.7)%2.6-1.3,0) -- Shiny Text: Glanzstreifen wandert ueber den Titel
  Z.divG.Offset=Vector2.new((c*0.4)%2-1,0)
  local a=(math.sin(c*5)+1)/2
  Z.dot.BackgroundColor3=rec and T.ron or (play and T.pon or T.sub)
  Z.dot.BackgroundTransparency=(rec or play) and 0.45*(1-a) or 0.25
  local act=(rec or play) and 1 or 0
  for i,b in ipairs(Z.eq) do b.Size=UDim2.fromOffset(3,3+act*(2+13*math.abs(math.sin(c*(5+i*1.7)+i)))+(1-act)*1.5*math.abs(math.sin(c*1.5+i))) end
  if main.Visible and not Z.cl then
    for _,m in ipairs(Z.em) do
      m[3]-=dt*m[4]
      if m[3]<0 then m[3]=1 m[2]=math.random() end
      m[1].Position=UDim2.new(m[2],0,m[3],0)
      m[1].BackgroundTransparency=0.45+0.55*(1-m[3])
    end
  end
  Z.titleS.Transparency=0.55+0.35*((math.sin(c*2)+1)/2)
  if Z.cry.Visible and main.Visible then -- Crystal: Facetten funkeln und driften, Glanzstreifen wandert ueber das Fenster
    for _,k in ipairs(Z.crs) do
      k[1].BackgroundTransparency=0.8+0.17*math.sin(c*k[3]+k[2])
      k[1].Rotation=45+math.sin(c*0.3+k[2])*9
      k[1].Position=UDim2.fromScale((k[4]+math.sin(c*0.15*k[3]+k[2])*0.05)%1,(k[5]+math.cos(c*0.12*k[3]+k[2])*0.05)%1)
    end
    Z.crSweep.Position=UDim2.new((c*0.2)%2.2-0.6,0,.5,0)
  end
  for _,p in ipairs(pulsers) do
    local sk=skm[p[1]]
    if p[2]() then
      p.on=true
      sk.Color=T.acc sk.Thickness=1.5+a*2 sk.Transparency=0.5*(1-a)
    elseif p.on then
      p.on=false
      sk.Color=F.Line(T) sk.Thickness=1 sk.Transparency=0.55
    end
  end
  if play and runT0 then
    cfg.st.time+=dt
    stSave+=dt
    if stSave>=15 then stSave=0 saveCfg() end
  end
  ac2+=dt
  if ac2<0.5 then return end
  ac2=0
  if rec then Z.bRec.Text=recTxt()
  elseif play and runT0 then
    statsTxt()
    if waitEnd then stq("Run "..runI.." | waiting for Play Again...")
    else stq("Run "..runI.." | "..mmss(os.clock()-runT0).." / "..mmss(runTot)) end
  end
end)

-- Abspielen
local function lg(e) if #rlog<300 then rlog[#rlog+1]=e end end
local function binfo(o) -- nur fuers Copy Log: Zustand eines Buttons (Text/Farben)
  local t={}
  local function one(x)
    local e=x.Name..":"..x.ClassName
    pcall(function()
      if x:IsA("TextLabel") or x:IsA("TextButton") then e=e.." t='"..x.Text.."'" end
      if x:IsA("GuiObject") then
        local c=x.BackgroundColor3
        e=e..string.format(" bg=%d,%d,%d v=%s",math.floor(c.R*255),math.floor(c.G*255),math.floor(c.B*255),tostring(x.Visible))
      end
      if x:IsA("ImageLabel") or x:IsA("ImageButton") then
        local c=x.ImageColor3
        e=e..string.format(" im=%d,%d,%d",math.floor(c.R*255),math.floor(c.G*255),math.floor(c.B*255))
      end
    end)
    t[#t+1]=e
  end
  one(o)
  local n=0
  for _,x in ipairs(o:GetDescendants()) do
    n+=1
    if n>6 then break end
    one(x)
  end
  return table.concat(t," | ")
end
local function skipB(s)
  local nm=(table.concat(s.p,"."):gsub("\1","#")..tostring(s.m)):lower()
  for _,w in ipairs(K.SKIPB) do if nm:find(w,1,true) then return true end end
end
-- Ende-Erkennung: "Play Again" wird erst ausgefuehrt, wenn der Endbildschirm wirklich sichtbar ist
local function vis(x)
  local o=x
  while o and o~=pg do
    if o:IsA("GuiObject") and not o.Visible then return false end
    if o:IsA("LayerCollector") and not o.Enabled then return false end
    o=o.Parent
  end
  if o~=pg then return false end
  if (x:IsA("TextLabel") or x:IsA("TextButton")) and x.TextTransparency>=0.99 then return false end
  local sz,ps=x.AbsoluteSize,x.AbsolutePosition
  local v=workspace.CurrentCamera.ViewportSize
  return sz.X>0 and sz.Y>0 and ps.X<v.X and ps.Y<v.Y and ps.X+sz.X>0 and ps.Y+sz.Y>0
end
local function paScan() -- sichtbarer Button, ob ueberhaupt ein "Play Again"-Text existiert
  local ex
  for _,x in ipairs(pg:GetDescendants()) do
    if (x:IsA("TextButton") or x:IsA("TextLabel")) and not x:IsDescendantOf(gui) and x.Text:lower():find("play again",1,true) then
      ex=true
      if vis(x) then return (x:IsA("GuiButton") and x) or x:FindFirstAncestorWhichIsA("GuiButton") or x,true,x.Text end
    end
  end
  return nil,ex
end
local function isEnd(s)
  local nm=(table.concat(s.p,"."):gsub("\1%d+","")..tostring(s.m)):lower()
  return nm:find("playagain",1,true) or nm:find("play again",1,true)
end
-- Remote mit echtem Inhalt (kein reines Signal wie Wave-Skip)
function K.act(s)
  local first,hit
  local function f(o,d)
    if type(o)=="table" and o.t=="T" and d<5 then for _,kv in ipairs(o.v) do f(kv[2],d+1) end
    elseif type(o)=="string" then if first and o~=first then hit=true end first=first or o
    else hit=true end
  end
  for i=1,s.n do f(s.a[i],1) end
  return hit or K.kind((s.p[#s.p]:gsub("\1%d+$","")),s)~=nil
end
-- Schritte, die schon durch einen anderen Schritt erledigt werden (sonst doppelt Upgrade/Sell/Speed/Play Again)
function K.dups(list)
  local d,lastB,prev,nxt={},{},nil,nil
  for _,s in ipairs(list) do -- Remote kurz VOR dem Button
    if s.k=="R" then if K.act(s) then prev=s.t end
    elseif prev and s.t-prev<=0.15 then d[s]=true end
  end
  for i=#list,1,-1 do -- Remote kurz NACH dem Button, Unit-Button vor dem Platzieren, Bestaetigungs-Klick
    local s=list[i]
    if s.k=="R" then
      if K.act(s) then nxt={t=s.t,add=K.kind((s.p[#s.p]:gsub("\1%d+$","")),s)=="add"} end
    else
      local key=table.concat(s.p,".")
      if (nxt and (nxt.t-s.t<=0.15 or (nxt.add and nxt.t-s.t<=5))) or (lastB[key] and lastB[key]-s.t<=1) then d[s]=true end
      if d[s] then lastB[key]=s.t end
      nxt=nil
    end
  end
  for _,b in ipairs(list) do -- Play Again: Button reicht, das Signal danach wuerde wieder abbrechen
    if b.k=="B" and isEnd(b) then
      for _,r in ipairs(list) do
        if r.k=="R" and math.abs(r.t-b.t)<0.4 and not isEnd(r) and not K.act(r) then d[r]=true end
      end
    end
  end
  return d
end
local function runOnce(my)
  idmap={}
  -- map/used/pend: Platzieren + Id-Zuordnung laufen parallel zum Zeitplan (blockieren ihn nicht mehr)
  local map,used,pend=idmap,{},0
  local ordl,inOrd,oi={},{},0
  local hasRPA=false
  local tset,orph={},{}
  for _,s in ipairs(steps) do if K.okId(s.tid) then tset[s.tid]=true end end
  K.TIDS=tset
  for _,s in ipairs(steps) do
    if s.k=="R" then
      if K.kind((s.p[#s.p]:gsub("\1%d+$","")),s)=="use" then
        local id=K.uidOf(s)
        if type(id)=="string" and not inOrd[id] then inOrd[id]=true ordl[#ordl+1]=id end
      end
      if isEnd(s) then hasRPA=true end
    end
  end
  for _,id in ipairs(ordl) do if not tset[id] then orph[#orph+1]=id end end
  local base,pk,pt=os.clock(),nil,0
  local paAt,fired=-10,false
  local dup=K.dups(steps)
  do -- Anker: Zeitplan startet erst, wenn kein Endbildschirm mehr da ist UND der erste aufgenommene Button sichtbar ist (kein Timeout, Stop bricht ab)
    local first
    for _,x in ipairs(steps) do -- erster Button in den ersten 15 s (auch wenn davor ein Remote liegt)
      if x.t>steps[1].t+15 then break end
      if x.k=="B" and not skipB(x) and not isEnd(x) then first=x break end
    end
    local w0=os.clock()
    G.ShinyEzKick("Play","wartet auf Runde, Slot "..slot)
    while play and gen==my do
      local pa=paScan()
      local ob=first and find(first.p)
      if not pa and (not first or (ob and vis(ob))) then break end
      stq("Waiting: "..(pa and "end screen" or "round start").." "..mmss(os.clock()-w0))
      task.wait(0.5)
    end
    if not (play and gen==my) then return end
    base=os.clock()-(first and first.t or 0)
    local waited=math.floor(os.clock()-w0)
    lg({i=0,anchor=waited})
    G.ShinyEzKick("Play","Runde erkannt nach "..waited.."s")
  end
  runT0,runTot=base,(steps[#steps] and steps[#steps].t or 0)
  K.rs=os.clock() -- echter Start (fuer die Stats)
  for idx,s in ipairs(steps) do
    if not play or gen~=my then return end
    local key=s.k..HS:JSONEncode({s.p,tostring(s.m),s.a})
    if key==pk and s.t-pt<K.DEDUP then pt=s.t continue end
    pk,pt=key,s.t
    if s.k=="B" and skipB(s) then continue end
    if dup[s] and not isEnd(s) then continue end
    if isEnd(s) then
      if s.k=="B" and hasRPA then continue end -- Remote PlayAgain uebernimmt
      waitEnd=true
      local t=os.clock()
      local b,ex,txt
      while play and gen==my do
        b,ex,txt=paScan()
        if b then break end
        if not ex and os.clock()>base+s.t+60 then break end -- kein Play-Again-Text auffindbar: nach Aufnahmezeit+60s trotzdem
        if os.clock()-t>900 then break end
        task.wait(0.5)
      end
      waitEnd=false
      if not play or gen~=my then return end
      task.wait(0.4)
      local info={i=idx,pa=math.floor(os.clock()-t),btn=b and b.Name or "keiner"}
      if os.clock()-paAt<3 then
        info.skip=1
      elseif txt and txt:lower():find("cancel",1,true) then
        info.skip=2 fired=true
      elseif s.k=="R" then
        local o=find(s.p)
        if o then
          local a=decArgs(s)
          local ok,res=pcall(function()
            if s.m=="FireServer" then return o:FireServer(table.unpack(a,1,s.n)) end
            return o:InvokeServer(table.unpack(a,1,s.n))
          end)
          info.ok=ok
          if not ok then info.e=tostring(res) end
        else info.nf=1 end
        paAt=os.clock() fired=true
      else
        local bb=b or find(s.p)
        if bb and bb:IsA("GuiButton") then
          pcall(firesignal,bb.Activated)
          pcall(firesignal,bb.MouseButton1Click)
          info.ok=true
        else info.nf=1 end
        paAt=os.clock() fired=true
      end
      lg(info)
      continue
    end
    local w=base+s.t-os.clock()
    while w>0 and play and gen==my do
      if w>0.06 then task.wait(math.min(w-0.04,0.25)) else RS.Heartbeat:Wait() end -- kurz vorher aufwachen, dann auf den Frame genau
      w=base+s.t-os.clock()
    end
    if not play or gen~=my then return end
    local late=math.floor((os.clock()-(base+s.t))*100)/100 -- Verspaetung gegenueber dem Zeitplan (nur im Copy Log)
    local o=find(s.p)
    if not o then
      miss+=1
      lg({i=idx,nf=table.concat(s.p,"/")})
    elseif s.k=="R" and K.kind(o.Name,s)=="add" then
      -- Orphan-Zuordnung (Tower ohne eigenes Platzieren im Slot) bleibt in Reihenfolge, daher hier im Hauptlauf
      local oid
      if not (s.tid and inOrd[s.tid]) then
        oi+=1
        oid=orph[oi]
      end
      local myoi=oi
      pend+=1
      task.spawn(function()
        local ok,res,id,n,via=false,nil,nil,0,nil
        local f0=os.clock()
        local tries=0
        local pok,perr=pcall(function()
          local a=decArgs(s)
          local bf=gather()
          while true do
            tries+=1
            ok,res=pcall(function()
              if s.m=="FireServer" then return o:FireServer(table.unpack(a,1,s.n)) end
              return o:InvokeServer(table.unpack(a,1,s.n))
            end)
            id,n=newId(bf,s,used)
            if id or tries>=(K.LRN.add[o.Name] and 3 or 10) or not (play and gen==my) then break end
            id,n=newId(bf,s,used,1) -- kurz nachpruefen, damit ein spaeter Tower nicht doppelt gesetzt wird
            if id then break end
          end
        end)
        if not pok then ok,res=false,perr end
        if id then
          used[id]=true
          if s.tid and K.okId(s.tid) then map[s.tid]=id via="tid" end
          if oid and K.okId(oid) and not map[oid] then
            map[oid]=id via=(via and via.."+" or "").."ord"..myoi
          end
        end
        pend-=1
        lg({i=idx,n=o.Name,ok=ok,e=(not ok) and tostring(res) or nil,neu=n,via=via,got=id and id:sub(1,8),late=late,wt=math.floor((os.clock()-f0)*100)/100,tr=tries})
      end)
    else
      task.spawn(function()
        if s.k=="R" then
          if K.kind(o.Name,s)=="use" then
            -- Upgrade/Sell: kurz auf laufende Platzierungen warten, bis die neue Tower-Id zugeordnet ist
            local uid=K.uidOf(s)
            local w0=os.clock()
            while play and gen==my and not (uid and map[uid]) and pend>0 and os.clock()-w0<45 do task.wait(0.05) end
            if not (play and gen==my) then return end
            if uid and not map[uid] then
              lg({i=idx,n=o.Name,nomap=tostring(uid):sub(1,8),late=late})
              return
            end
          end
          local a,bad=decArgs(s)
          if not (play and gen==my) then return end
          if bad then lg({i=idx,n=o.Name,nf="Objekt/Tower fehlt"}) return end
          local ok,res=pcall(function()
            if s.m=="FireServer" then return o:FireServer(table.unpack(a,1,s.n)) end
            return o:InvokeServer(table.unpack(a,1,s.n))
          end)
          if (not ok) or K.USE[o.Name] or s.m=="InvokeServer" then
            lg({i=idx,n=o.Name,ok=ok,e=(not ok) and tostring(res) or nil,r=(ok and s.m=="InvokeServer") and tostring(res):sub(1,40) or nil,id=(K.USE[o.Name] and type(a[1])=="table" and a[1].Id~=nil) and tostring(a[1].Id):sub(1,8) or nil,late=late})
          end
        elseif firesignal then
          local isAS=table.concat(s.p,"."):lower():find("autoskip",1,true)
          if isAS then pcall(function() lg({i=idx,as0=binfo(o.Parent or o):sub(1,190)}) end) end
          local ok,e=pcall(function() firesignal(o.Activated) end) -- o.Activated erst IN der pcall lesen (o muss kein Button sein)
          pcall(function() firesignal(o.MouseButton1Click) end)
          if not ok then lg({i=idx,b=o.Name,ok=ok,e=tostring(e)}) end
          if isAS then
            task.wait(0.7)
            pcall(function() lg({i=idx,as1=binfo(o.Parent or o):sub(1,190)}) end)
          end
        else
          lg({i=idx,b=o.Name,ok=false,e="firesignal missing"}) -- vorher wurden Button-Schritte ohne firesignal still uebersprungen
        end
      end)
    end
  end
  if not fired then -- Slot ohne Play Again: erst das Rundenende abwarten
    waitEnd=true
    local t=os.clock()
    while play and gen==my and os.clock()-t<1800 do
      local b,ex=paScan()
      if b or (not ex and os.clock()-t>60) then break end
      task.wait(1)
    end
    waitEnd=false
  end
  if fired then -- naechster Run erst, wenn der Endbildschirm weg ist (max. 60 s)
    waitEnd=true
    local t=os.clock()
    while play and gen==my and os.clock()-t<60 and paScan() do task.wait(0.5) end
    waitEnd=false
  end
end

-- Slots + Zusammenfassung
local function file(n) return DIR.."/slot"..n..".json" end
local function stats()
  local c={R=0,B=0}
  for _,s in ipairs(steps) do if c[s.k] then c[s.k]+=1 end end
  return c.R.."R "..c.B.."B"
end
local function pstr(p) return (table.concat(p,"."):gsub("\1","#")) end
local function fl(a) local r={} for i,x in ipairs(a) do r[i]=string.format("%.1f",x) end return table.concat(r,",") end
local function show(o)
  if type(o)~="table" then return type(o)=="string" and ("'"..o.."'") or tostring(o) end
  local t=o.t
  if t=="V3" or t=="V2" or t=="C3" then return t.."("..fl(o.v)..")"
  elseif t=="CF" then return "CF("..fl({o.v[1],o.v[2],o.v[3]})..")"
  elseif t=="I" then return "<"..pstr(o.p)..">"
  elseif t=="T" then
    local p={}
    for _,kv in ipairs(o.v) do p[#p+1]=show(kv[1]).."="..show(kv[2]) end
    return "{"..table.concat(p,",").."}"
  end
  return tostring(o.s or t)
end
local function summary()
  local L={}
  local function put(l) L[#L+1]=l:sub(1,220) end
  put("ShinyEz Hub Slot "..slot.." | "..stats().." | lag="..tostring(cfg.lag))
  put("Game: PlaceId="..tostring(game.PlaceId).." GameId="..tostring(game.GameId).." Name="..tostring(GAME.full))
  do
    local la,lu={},{}
    for n in pairs(K.LRN.add) do la[#la+1]=n end
    for n in pairs(K.LRN.use) do lu[#lu+1]=n end
    put("Learned: add="..(#la>0 and table.concat(la,",") or "-").." use="..(#lu>0 and table.concat(lu,",") or "-").." tc="..(K.TC and pstr(K.TC) or "-"))
    if K.WARN then put(K.WARN) end
    put("Remoter: hook="..tostring(G.ShinyEzHook or G.ShinyEzFH).." on="..tostring(RM.on).." seen="..RM.nlist.." calls="..RM.calls.." learned="..K.lrnCount().." backup="..tostring(K.bn or 0).." busy="..RM.busy..(RM.err and (" ERR="..RM.err) or ""))
  end
  do -- welche Remotes wurden in diesem Slot aufgenommen
    local rc,ro={},{}
    for _,s in ipairs(steps) do
      if s.k=="R" then
        local nm=(s.p[#s.p]:gsub("\1%d+$",""))
        if not rc[nm] then rc[nm]=0 ro[#ro+1]=nm end
        rc[nm]+=1
      end
    end
    for i,nm in ipairs(ro) do ro[i]=nm.."x"..rc[nm] end
    put("Remotes: "..(#ro>0 and table.concat(ro,", ") or "-"))
    local sn={}
    for _,e in ipairs(RM.list) do if e.n>0 and not rc[e.name] then sn[#sn+1]=e end end
    table.sort(sn,function(a,b) return a.n>b.n end)
    local so={}
    for i=1,math.min(#sn,12) do so[i]=sn[i].name.."x"..sn[i].n..(sn[i].spam and "(spam)" or "") end
    put("Seen, not in slot: "..(#so>0 and table.concat(so,", ") or "-"))
  end
  for _,s in ipairs(steps) do
    if s.loc then L[#L+1]=("IdLoc: "..s.loc):sub(1,400) break end
  end
  for _,s in ipairs(steps) do
    if s.k=="R" then
      local a={}
      for i=1,s.n do a[i]=show(s.a[i]) end
      put(string.format("%.2f R %s %s(%s)%s",s.t,s.m=="InvokeServer" and "Inv" or "Fire",pstr(s.p),table.concat(a,", "),s.tid and (" tid="..s.tid:sub(1,8)) or ""))
    elseif s.k=="B" then put(string.format("%.2f B %s '%s'",s.t,pstr(s.p),tostring(s.m))) end
  end
  put("--- KICK ---")
  for _,l in ipairs(K.KL) do put(l) end
  put("--- LOG ---")
  for _,l in ipairs(rlog) do pcall(function() put(HS:JSONEncode(l)) end) end
  put("--- INTRO ---")
  for _,l in ipairs(idbg) do put(l) end
  return table.concat(L,"\n")
end
local function loadSlot(n)
  local ok,r=pcall(function() return HS:JSONDecode(readfile(file(n))) end)
  steps={}
  if ok and type(r)=="table" then
    for _,s in ipairs(r) do -- alte Move-Schritte raus; kaputte Eintraege (keine Tabelle / Felder fehlen) wuerden sonst beim Laden/Abspielen crashen
      if type(s)=="table" and (s.k=="R" or s.k=="B") and type(s.p)=="table" and #s.p>0 and type(s.a)=="table" and type(s.n)=="number" and type(s.t)=="number" then steps[#steps+1]=s end
    end
  end
  filled[n]=#steps>0
  showName()
  local nm=sname(n)
  local lab="Slot "..n..(nm~="" and (" ("..nm..")") or "")
  st(#steps>0 and (lab..": "..stats()) or (lab.." is empty"))
  ui()
end
local function confirm(b,txt,fn)
  local armed,tok=false,0
  on(b.MouseButton1Click,function()
    tok+=1
    if not armed then
      armed=true
      local my=tok
      b.Text="Sure?"
      task.delay(2,function() if tok==my then armed=false b.Text=txt end end)
      return
    end
    armed=false b.Text=txt fn()
  end)
end

-- Record: bei belegtem Slot erst bestaetigen
local armRec=false
on(Z.bRec.MouseButton1Click,function()
  if play then return end
  if rec then
    if K.saving then return end
    K.saving=true st("Saving...") -- rec bleibt an: Slotwechsel/Play/Import sind solange gesperrt
    local w=os.clock() while K.pend>0 and os.clock()-w<8 do task.wait(0.1) end -- laufende Tower-Id-Suche abwarten, sonst fehlt der letzten Unit die Id
    local keep=rec -- "Delete Current" kann inzwischen verworfen haben
    rec,K.saving=false,false
    if not keep then return end
    if #steps==0 then loadSlot(slot) st("Nothing recorded, slot "..slot.." unchanged") return end
    local ok,e=pcall(function() writefile(file(slot),HS:JSONEncode(steps)) end)
    if ok then filled[slot]=true pcall(writefile,DIR.."/slot"..slot..".gid",tostring(K.GID)) end
    st(ok and ("Slot "..slot.." saved: "..stats()) or ("Save error: "..tostring(e)))
    ui()
    return
  end
  if (#steps>0 or filled[slot]) and not armRec then
    armRec=true Z.bRec.Text="Overwrite slot?"
    task.delay(2.5,function() armRec=false if not rec then ui() end end)
    return
  end
  armRec=false
  steps,rec,t0,lastK,idloc={},true,os.clock(),nil,nil
  st("Recording...")
  ui()
end)
local function startPlay()
  if rec or play then return end
  local act=false
  for _,s in ipairs(steps) do if s.k=="R" or s.k=="B" then act=true break end end
  if not act then return st("Slot has no actions, record first") end
  K.WARN=nil
  do -- Check: wurde der Slot in einem anderen Game aufgenommen? (nur Copy Log, keine Anzeige)
    local okg,g=pcall(readfile,DIR.."/slot"..slot..".gid")
    if okg and type(g)=="string" and g~="" and g~=tostring(K.GID) then
      K.WARN="WARN: Slot "..slot.." aufgenommen in GameId "..g..", jetzt GameId "..tostring(K.GID)
    end
  end
  play=true gen+=1
  local my=gen
  ui()
  task.spawn(function()
    local i,errN=0,0
    while play and gen==my do
      i+=1 miss,rlog=0,{} runI=i
      local okr,er=pcall(runOnce,my) -- ein Fehler im Run darf die Schleife nicht toeten (sonst bleibt play=true ohne Ablauf haengen)
      local took=(runT0 and K.rs) and (os.clock()-K.rs) or 0
      K.rs=nil
      runT0=nil
      if not (play and gen==my) then break end
      if not okr then
        errN+=1
        waitEnd=false
        lg({i=0,err=tostring(er):sub(1,160)})
        st("Run "..i.." error: "..tostring(er):sub(1,40))
        if errN>=3 then -- 3 Fehler in Folge: abbrechen, Auto-Play ausschalten (sonst Endlosschleife nach jedem Rejoin)
          cfg.ap=false optTxt() saveCfg()
          st("Stopped: 3 run errors in a row (Copy Log)")
          break
        end
        task.wait(3)
      else
        errN=0
        cfg.st.runs+=1 cfg.st.rt+=took -- Gesamtzeit (st.time) zaehlt schon live im Heartbeat
        saveCfg() statsTxt()
        local e=0
        for _,l in ipairs(rlog) do if l.ok==false then e+=1 end end
        st("Run "..i.." done | "..miss.." missing, "..e.." errors")
        task.wait(1) -- feste Mini-Wartezeit zwischen Runs
      end
    end
    waitEnd=false
    if gen==my then play=false ui() end
  end)
end
on(Z.bPlay.MouseButton1Click,function()
  if rec then return end
  if play then
    play=false gen+=1 runT0=nil waitEnd=false
    cfg.ap=false -- Stop schaltet Auto-Play mit aus, sonst startet es nach dem naechsten Rejoin trotzdem wieder
    optTxt() saveCfg() statsTxt() st("Stopped") ui()
    return
  end
  startPlay()
end)
for i=1,5 do
  on(Z.sb[i].MouseButton1Click,function()
    if rec or play then return end
    armRec=false slot=i cfg.slot=i saveCfg() loadSlot(i) optTxt()
    -- kleiner Pop auf dem gewaehlten Slot
    local sc=scl[Z.sb[i]]
    tw(sc,{Scale=1.12},.1)
    task.delay(.1,function() tw(sc,{Scale=1},.4,Enum.EasingStyle.Back) end)
  end)
end
-- Auto-Play: an = spielt den gewaehlten Slot endlos und startet nach jedem Rejoin/Serverwechsel automatisch (per Auto-Execute)
on(Z.bRuns.MouseButton1Click,function()
  cfg.ap=not cfg.ap
  saveCfg() optTxt()
  if cfg.ap then
    st("Auto-Play on (Slot "..slot..")")
    if not rec and not play then startPlay() end
  else
    if play then play=false gen+=1 runT0=nil waitEnd=false ui() end
    st("Auto-Play off")
  end
end)
-- (Smart Learn ist fest an: kein Schalter mehr)
do -- Forget Learned mit Sicherung: Backup beim Loeschen, danach zeigt der Button "Restore Learned" solange das Backup mehr enthaelt als gerade gelernt ist
  local arm,tok=false,0
  on(Z.bForget.MouseButton1Click,function()
    if (K.bn or 0)>K.lrnCount() then
      local _,j=K.bakN()
      if type(j)=="table" then
        for _,n in ipairs(type(j.add)=="table" and j.add or {}) do if type(n)=="string" then K.ADDS[n]=true K.LRN.add[n]=true end end
        for _,n in ipairs(type(j.use)=="table" and j.use or {}) do if type(n)=="string" then K.USE[n]=true K.LRN.use[n]=true end end
        if not K.TC and type(j.tc)=="table" and #j.tc>1 then K.TC=j.tc end
        K.saveLrn() optTxt()
        st("Learned restored ("..K.lrnCount()..")")
      end
      return
    end
    tok+=1
    if not arm then
      arm=true
      local my=tok
      Z.bForget.Text="Sure?"
      task.delay(2,function() if tok==my then arm=false optTxt() end end)
      return
    end
    arm=false
    if K.lrnCount()>0 and K.lrnCount()>=(K.bn or 0) then -- ein besseres altes Backup wird nie durch ein kleineres ersetzt
      K.saveLrn()
      pcall(function() writefile(K.BFILE,readfile(K.LFILE)) end)
      K.bn=K.bakN()
    end
    for n in pairs(K.LRN.add) do K.ADDS[n]=nil end
    for n in pairs(K.LRN.use) do K.USE[n]=nil end
    K.LRN={add={},use={}}
    K.TC=nil
    K.TRY={}
    pcall(delfile,K.LFILE)
    optTxt()
    st("Learned cleared (tap again to restore)")
  end)
end
local copyTok=0
on(Z.bCopy.MouseButton1Click,function()
  local ok=pcall(function() setclipboard(summary()) end)
  st(ok and "Log copied" or "Copy not possible")
  copyTok+=1
  local my=copyTok
  Z.bCopy.Text=ok and "Copied!" or "Error"
  task.delay(1.2,function() if copyTok==my then Z.bCopy.Text="Copy Log" end end)
end)
-- Export: aktuellen Slot als Text in die Zwischenablage (zusaetzlich als Datei ShinyEzHub/export_slotN.txt)
local expTok=0
on(Z.bExp.MouseButton1Click,function()
  if rec then return st("Stop recording first") end
  if #steps==0 then return st("Slot "..slot.." is empty") end
  local okj,js=pcall(function() return HS:JSONEncode(steps) end)
  if not okj then return st("Export failed") end
  local ok=pcall(setclipboard,js)
  pcall(writefile,DIR.."/export_slot"..slot..".txt",js)
  st(ok and ("Slot "..slot.." exported (copied)") or "Copy not possible")
  expTok+=1
  local my=expTok
  Z.bExp.Text=ok and "Copied!" or "Error"
  task.delay(1.2,function() if expTok==my then Z.bExp.Text="Export Slot" end end)
end)
-- Import-Pruefung: nur bekannte Datentypen in bekannter Form. Ein fremder Slot-Code darf weder das Dekodieren zum Absturz bringen
-- noch absurde Zeiten/Pfade/Remote-Arten einschleusen. (Remotes selbst kann kein Filter beurteilen: nur Codes aus vertrauenswuerdigen Quellen importieren!)
function K.cleanPath(p)
  if type(p)~="table" or #p<1 or #p>40 then return nil end
  local r={}
  for i=1,#p do
    local x=p[i]
    if type(x)~="string" or #x>200 then return nil end
    r[i]=x
  end
  return r
end
function K.cleanArg(o,d)
  local ty=type(o)
  if ty=="number" or ty=="boolean" then return o,true end
  if ty=="string" then
    if #o>20000 then return nil,false end
    return o,true
  end
  if ty~="table" or d>6 then return nil,false end
  local k=o.t
  local function nums(v,n)
    if type(v)~="table" then return nil end
    local r={}
    for i=1,n do
      if type(v[i])~="number" or v[i]~=v[i] then return nil end
      r[i]=v[i]
    end
    return r
  end
  if k=="V3" then local v=nums(o.v,3) if v then return {t=k,v=v},true end
  elseif k=="V2" then local v=nums(o.v,2) if v then return {t=k,v=v},true end
  elseif k=="C3" then local v=nums(o.v,3) if v then return {t=k,v=v},true end
  elseif k=="CF" then local v=nums(o.v,12) if v then return {t=k,v=v},true end
  elseif k=="U2" then local v=nums(o.v,4) if v then return {t=k,v=v},true end
  elseif k=="nil" then return {t=k},true
  elseif k=="N" or k=="S" then
    if type(o.s)=="string" and #o.s<20000 then return {t=k,s=o.s},true end
  elseif k=="BC" then
    if type(o.n)=="string" and #o.n<60 then return {t=k,n=o.n},true end
  elseif k=="E" then
    if type(o.e)=="string" and type(o.n)=="string" and #o.e<60 and #o.n<60 then return {t=k,e=o.e,n=o.n},true end
  elseif k=="I" then
    local p=K.cleanPath(o.p)
    if p then
      local q
      if o.q~=nil then
        q=nums(o.q,3)
        if not q then return nil,false end
      end
      return {t=k,p=p,q=q},true
    end
  elseif k=="T" then
    if type(o.v)=="table" and #o.v<=200 then
      local r={}
      for _,kv in ipairs(o.v) do
        if type(kv)~="table" then return nil,false end
        local a,oa=K.cleanArg(kv[1],d+1)
        local b,ob=K.cleanArg(kv[2],d+1)
        if not (oa and ob) then return nil,false end
        r[#r+1]={a,b}
      end
      return {t=k,v=r},true
    end
  end
  return nil,false
end
-- liefert eine bereinigte Kopie des Schritts oder nil (nur bekannte Felder, Zeit/Anzahl/Remote-Art geprueft)
function K.cleanStep(s)
  if type(s)~="table" or (s.k~="R" and s.k~="B") then return nil end
  if type(s.t)~="number" or s.t~=s.t or s.t<0 or s.t>86400 then return nil end
  if type(s.m)~="string" or #s.m>1000 then return nil end
  if type(s.n)~="number" or s.n%1~=0 or s.n<0 or s.n>20 then return nil end
  if type(s.a)~="table" then return nil end
  if s.k=="R" and s.m~="FireServer" and s.m~="InvokeServer" then return nil end
  local p=K.cleanPath(s.p)
  if not p then return nil end
  local a={}
  for i=1,s.n do
    local x,ok=K.cleanArg(s.a[i],1)
    if not ok then return nil end
    a[i]=x
  end
  local c={t=s.t,k=s.k,p=p,m=s.m,a=a,n=s.n}
  if type(s.tid)=="string" and #s.tid<100 then c.tid=s.tid end
  return c
end
-- Import: Code aus dem Textfeld (oder Datei ShinyEzHub/import.txt, wenn das Feld leer ist) in den gewaehlten Slot
confirm(Z.bImp,"Import Slot",function()
  if rec or play then return st("Stop first") end
  local txt=Z.pBox.Text or ""
  txt=txt:gsub("^%s+",""):gsub("%s+$","")
  if txt=="" then
    local okf,d=pcall(readfile,DIR.."/import.txt")
    if okf and type(d)=="string" then txt=d end
  end
  if txt=="" then return st("Paste a slot code first") end
  local ok,r=pcall(function() return HS:JSONDecode(txt) end)
  local new,bad={},0
  if ok and type(r)=="table" then
    for _,s in ipairs(r) do
      if #new>=15000 then break end
      local c=K.cleanStep(s)
      if c then new[#new+1]=c else bad+=1 end
    end
  end
  if #new==0 then return st("Import failed: invalid code") end
  for i,s in ipairs(new) do s.o=i end -- Zeitreihenfolge erzwingen (Abspielen setzt aufsteigende Zeiten voraus); stabil ueber o
  table.sort(new,function(a,b) if a.t~=b.t then return a.t<b.t end return a.o<b.o end)
  for _,s in ipairs(new) do s.o=nil end
  local okw=pcall(writefile,file(slot),HS:JSONEncode(new))
  if not okw then return st("Import failed: cannot save") end
  pcall(delfile,DIR.."/slot"..slot..".gid")
  Z.pBox.Text=""
  loadSlot(slot)
  st("Slot "..slot.." imported: "..stats()..(bad>0 and (" ("..bad.." invalid skipped)") or ""))
end)
confirm(Z.bDelCur,"Delete Current",function()
  if play then cfg.ap=false optTxt() saveCfg() end -- wie beim Stop-Button: sonst startet Auto-Play nach dem naechsten Rejoin wieder
  rec,play=false,false
  gen+=1 runT0=nil waitEnd=false
  loadSlot(slot) -- Speicher wieder mit der gespeicherten Slot-Datei abgleichen
  st("Current recording discarded") ui()
end)
on(Z.nBox.FocusLost,function()
  local t=Z.nBox.Text:gsub("^%s+",""):gsub("%s+$","")
  t=K.cut(t,20)
  cfg.names[tostring(slot)]=(t~="") and t or nil
  Z.nBox.Text=t
  saveCfg()
  st(t~="" and ("Slot "..slot.." named: "..t) or ("Slot "..slot.." name cleared"))
end)
confirm(Z.bStR,"Reset Stats",function()
  cfg.st={runs=0,time=0,rt=0}
  saveCfg() statsTxt()
  st("Stats reset")
end)
confirm(Z.bDelSlot,"Delete Slot",function()
  if rec or play then return st("Stop first") end
  pcall(delfile,file(slot))
  pcall(delfile,DIR.."/slot"..slot..".gid") -- Game-Marker mitloeschen, sonst falsche WARN-Zeile im Log
  steps={} filled[slot]=false
  st("Slot "..slot.." deleted") ui()
end)

-- ===== REMOTER (laeuft still im Hintergrund) =====
-- Immer an: kein Menue-Eintrag, kein Fenster, kein Schalter. Sieht alle ausgehenden Remotes (FireServer/InvokeServer) ueber G.ShinyEzH,
-- ordnet unbekannte automatisch ein (Platzieren / Upgrade-Sell) und merkt sich alles pro Game:
--   ShinyEzHub/learned_<GameId>.json  (Smart Learn, wird von REC/PLAY benutzt)   ShinyEzHub/remoter_<GameId>.json  (Liste der gesehenen Remotes)
-- Endet nur zusammen mit dem Hub (G.ShinyEzOff). Alles liegt in einer eigenen Funktion, damit das Local-Limit des Hauptskripts nicht gerissen wird.
do
local okR,errR=pcall(function()
local FILE=DIR.."/remoter_"..tostring(K.GID)..".json"
local MAXL=120
local lastSave=0

local function fmtv(v,d)
  local t=typeof(v)
  if t=="string" then
    local s=K.cut(v,24):gsub("%s"," ")
    return '"'..s..(#v>24 and ".." or "")..'"'
  elseif t=="number" then return tostring(math.floor(v*100+0.5)/100)
  elseif t=="Vector3" then return string.format("V3(%.0f,%.0f,%.0f)",v.X,v.Y,v.Z)
  elseif t=="CFrame" then local q=v.Position return string.format("CF(%.0f,%.0f,%.0f)",q.X,q.Y,q.Z)
  elseif t=="Instance" then return v.Name
  elseif t=="table" then
    if d>=2 then return "{..}" end
    local o,n={},0
    for k,x in pairs(v) do
      n+=1
      if n>4 then o[#o+1]=".." break end
      o[#o+1]=(type(k)=="string" and (k.."=") or "")..fmtv(x,d+1)
    end
    return "{"..table.concat(o,", ").."}"
  end
  return tostring(v)
end
local function evict()
  local worst,wi
  for i,e in ipairs(RM.list) do
    if not (K.ADDS[e.name] or K.USE[e.name]) and (not worst or e.t<worst.t) then worst,wi=e,i end
  end
  if not worst then worst,wi=RM.list[1],1 end
  if worst then
    worst.dead=true
    RM.byKey[worst.key]=nil
    table.remove(RM.list,wi)
    RM.nlist-=1
  end
end
local function getEntry(inst,dir,m,now)
  local sl=RM.map[inst]
  if not sl then sl={} RM.map[inst]=sl end
  local e=sl[dir]
  if e and not e.dead then return e end
  local okf,full=pcall(function() return inst:GetFullName() end)
  if not okf then full=inst.Name end
  local key=full.."|"..dir
  e=RM.byKey[key]
  if not e then
    if RM.nlist>=MAXL then evict() end
    e={key=key,full=full,dir=dir,n=0,t=0,pv="",pvT=0,w0=0,wc=0,lrnT=0,nlrn=0,f=now}
    RM.byKey[key]=e
    RM.list[#RM.list+1]=e
    RM.nlist+=1
    RM.sdirty=true
  end
  e.name,e.cls,e.m=inst.Name,inst.ClassName,m
  sl[dir]=e
  return e
end
-- zaehlt einen Aufruf: Doppeltreffer (Namecall + Zusatz-Hook) nur einmal, Spam-Erkennung (ab 8 Aufrufe/s), Argument-Vorschau gedrosselt
local function touch(e,now,...)
  local n=select("#",...)
  if e.dir=="out" and now-e.t<0.003 and e.lastN==n then return false end
  e.t,e.lastN=now,n
  e.n+=1
  RM.calls+=1
  RM.last=now
  RM.sdirty=true
  if now-e.w0>=1 then e.spam=e.wc>=8 e.w0=now e.wc=0 end
  e.wc+=1
  if e.wc>=8 then e.spam=true end
  if now-e.pvT>(e.spam and 1 or 0.12) then
    e.pvT=now
    local ok,r=pcall(function(...)
      local a=table.pack(...)
      local o={}
      for i=1,math.min(a.n,5) do o[i]=fmtv(a[i],0) end
      if a.n>5 then o[#o+1]=".." end
      local x=table.concat(o,", ")
      return #x>120 and (x:sub(1,120).."..") or x
    end,...)
    if ok then e.pv=r end
  end
  return true
end
-- Aufruf aus G.ShinyEzH (Namecall-/Zusatz-Hook): schnell, ohne Yield
function RM.cap(self,m,...)
  if typeof(self)~="Instance" then return end
  local now=os.clock()
  local e=getEntry(self,"out",m,now)
  if not touch(e,now,...) then return end
  -- Live lernen: unbekanntes, kein Spam, nie waehrend PLAY, nur 1 gleichzeitig, max. 10 Versuche pro Remote (waehrend REC uebernimmt Smart Learn selbst)
  if not play and not e.spam and RM.busy<1 and e.nlrn<10 and now-e.lrnT>1.2
    and not K.ADDS[e.name] and not K.USE[e.name] and not K.IGNORE[e.name] and not rec then
    e.lrnT=now
    e.nlrn+=1
    RM.busy+=1
    local a=table.pack(...)
    task.spawn(function()
      local okL,eL=pcall(function()
        local en={}
        for i=1,a.n do en[i]=enc(a[i]) end
        K.learn({t=0,k="R",p=path(self),m=m,a=en,n=a.n},self,a,true)
      end)
      if not okL then RM.err=tostring(eL):sub(1,120) end
      RM.busy-=1
      RM.sdirty=true
    end)
  end
end

-- Speichern / Laden (pro Game)
function RM.save()
  if not RM.sdirty or RM.nlist==0 then return end
  local out={}
  for _,e in ipairs(RM.list) do
    out[#out+1]={n=e.name,f=e.full,c=e.cls,d=e.dir,m=e.m,k=(e.old or 0)+e.n,p=e.pv,s=(e.spam==true) or nil}
  end
  local ok=pcall(writefile,FILE,HS:JSONEncode({v=1,game=tostring(GAME.full or ""),gid=K.GID,r=out}))
  if ok then RM.sdirty=false end
end
do
  local ok,j=pcall(function() return HS:JSONDecode(readfile(FILE)) end)
  if ok and type(j)=="table" and type(j.r)=="table" then
    for i,x in ipairs(j.r) do
      if RM.nlist>=MAXL then break end
      if type(x)=="table" and type(x.f)=="string" and x.d~="in" then
        local key=x.f.."|out"
        if not RM.byKey[key] then
          local e={key=key,full=x.f,name=tostring(x.n or x.f),cls=tostring(x.c or ""),dir="out",m=tostring(x.m or ""),n=0,old=tonumber(x.k) or 0,t=0,pv=tostring(x.p or ""),pvT=0,w0=0,wc=0,lrnT=0,nlrn=0,f=-i,spam=(x.s==true),saved=true}
          RM.byKey[key]=e
          RM.list[#RM.list+1]=e
          RM.nlist+=1
        end
      end
    end
  end
end
-- nur der Hub selbst beendet den Remoter (G.ShinyEzOff ruft das auf)
function RM.stop()
  RM.on=false
  pcall(RM.save)
end
task.spawn(function()
  while alive do
    task.wait(2)
    local now=os.clock()
    if RM.sdirty and now-lastSave>8 then lastSave=now pcall(RM.save) end
  end
end)
end)
if not okR then RM.err=tostring(errR):sub(1,120) pcall(ilog,"remoter error: "..tostring(errR)) end
end

-- Start
for n=1,5 do
  local ok,r=pcall(isfile,file(n))
  filled[n]=ok and r==true
end
Z.ddMode()
applyTheme(Z.cl and (TM[cfg.ctheme] and cfg.ctheme or "Sonnet 5.5") or (TM[cfg.theme] and cfg.theme or "Turkey"),true)
showCopy()
tw(main,{Size=UDim2.fromOffset(WIN_W,WIN_H),BackgroundTransparency=TRANS[cfg.trans]},.7,Enum.EasingStyle.Back)
task.delay(0.9,clampMain)
statsTxt()
loadSlot(slot)
task.spawn(function() if cfg.introM==2 and G.ShinyEzSeen then ilog("intro skipped (Once)") return end G.ShinyEzSeen=true ensureIntro() local w=os.clock() while alive and not GAME.done and os.clock()-w<3 do task.wait(0.05) end playIntro() ilog("playIntro returned, intro running="..tostring(introS~=nil)) end)
task.spawn(function()
  if not game:IsLoaded() then game.Loaded:Wait() end
  if alive and cfg.lag then alRun(true) end
  G.ShinyEzKick("Load","Auto="..tostring(cfg.ap))
  if alive and cfg.ap then
    local w0=os.clock()
    while alive and not (lp.Character and lp.Character.Parent) and os.clock()-w0<20 do task.wait(0.25) end -- erst starten, wenn der Charakter da ist
    task.wait(4) -- UI/Charakter/Spiel kurz laden lassen
    if alive and cfg.ap and not rec and not play then
      st("Auto-Play: starting Slot "..slot)
      startPlay()
    end
  end
end)
-- ENDE v3.12 (fehlt diese Zeile, ist die Datei abgeschnitten)
