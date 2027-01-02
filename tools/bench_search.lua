-- Synthetic load of a 25-row Retail list with 20 members each; not an FPS measurement.
local addon=dofile("run.lua"); addon:EnsureDB()
canaccessvalue=function() return true end; issecretvalue=function() return false end
canaccesstable=function() return true end; issecrettable=function() return false end
local now=100; GetTime=function() return now end
local timers={}; C_Timer.After=function(d,f) timers[#timers+1]={now+d,f} end
local function adv(s) local e=now+s; while now<e do now=now+0.05; local q=timers;timers={}; for _,t in ipairs(q) do if t[1]<=now then t[2]() else timers[#timers+1]=t end end end end
local api=0
C_LFGList.GetSearchResultInfo=function(id) api=api+1 return {searchResultID=id,name="|Kq1|k",comment="",leaderName="Leader"..id.."-Realm",numMembers=20,numBNetFriends=0,numCharFriends=0,numGuildMates=0,age=5,activityIDs={1},hasSelf=false,isDelisted=false} end
C_LFGList.GetSearchResultPlayerInfo=function() api=api+1 return {classFilename="MAGE",className="Mage",assignedRole="DAMAGER",isLeader=false,lfgRoles={tank=false,healer=false,dps=true}} end
C_LFGList.GetSearchResultLeaderInfo=function(id) api=api+1 return {name="Leader"..id.."-Realm",classFilename="MAGE",className="Mage",assignedRole="TANK",lfgRoles={}} end
local rows={}
local stub=dofile("mock.lua").stubFrame
for i=1,25 do local r=stub(); r.resultID=i; r.CanBeAccessedInContext=false; r.Contents=false; rows[i]=r end
LFGListFrame={SearchPanel={IsVisible=function() return true end,ScrollBox={GetFrames=function() return rows end}}}
addon._instanceLockoutUntil=0; addon.db.flag_rules="nobody"; addon:RebuildCaches()
collectgarbage() collectgarbage("stop")
local m,t=collectgarbage("count"),os.clock()
for i=1,40 do addon:LFG_DebouncedHighlightResults(0.05); adv(0.5) end
print_orig(string.format("40 list refreshes: %.0f ms, %.1f MB garbage, %d API calls",(os.clock()-t)*1000,(collectgarbage("count")-m)/1024,api))
