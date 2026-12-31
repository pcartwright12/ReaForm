-- Run only against an empty, dedicated test project.
local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/")
package.path=root.."/?.lua;"..package.path
local f=assert(io.open(root.."/output/six-card-check.txt","w"))
local function log(...) f:write(table.concat({...}," "),"\n");f:flush() end
local function ok(r) assert(r.ok,r.errors[1] and r.errors[1].message);return r.data end
local start=reaper.time_precise()
local function run()
    local a=reaper
    local project,path=a.EnumProjects(-1,"")
    assert(path:gsub("\\","/"):lower()==(root.."/output/six-card-fixture.rpp"):lower(),path)
    assert(a.CountTracks(project)==0 and a.CountMediaItems(project)==0 and a.GetPlayStateEx(project)==0)
    local R=require("reaform.rulesets.networks")
    local gui=require("reaper.composition_main")
    local app=assert(gui.run({load=false,autosave=false,example="graph",audition={volume=0}}))
    local B=require("reaform.core.midi_binding")
    local host=ok(require("reaper.midi_host").create(a))
    a.InsertTrackAtIndex(0,false)
    local track=a.GetTrack(project,0)
    local item=a.CreateNewMIDIItemInProj(track,0,12,true)
    a.SetMediaItemInfo_Value(item,"B_LOOPSRC",0)
    a.SetMediaItemSelected(item,true)
    local binding=ok(host.binding_from_selected("test","output",{contents=true,duration=true}))
    local original=ok(host.read(binding))
    local P=require("reaform.rulesets.processes")
    local list={}
    local function add(label,op,parent,material)
        ok(app.presenter.add_stage(op.kind,"development",label,parent,{workspace="Motifs",no_parent=not parent,operation=op,material=material}))
        local id=app.presenter.selected_node_id
        table.insert(list,id)
        assert(app.presenter.audition_source(id),label)
        return id
    end
    local src=add("Source",{kind="source"},nil,require("reaform.core.material").demo())
    local gen=add("Cantus",require("reaform.rulesets.card_catalog").by_key.cantus.create())
    local analysis=add("Analyze",P.index.pitch_stats.create(),gen)
    local gain=add("Shape",P.index.velocity.create(),analysis)
    local settings=P.index.control.create()
    settings.settings.mode,settings.settings.values="Curve","50 100"
    local control=add("Velocity curve",settings)
    local graph=app.workflow.snapshot().graph
    table.insert(graph.edges,{id="parameter",parameter="percent",mode="auto",from=control,to=gain})
    ok(app.presenter.dispatch({{kind="graph",graph=graph}}))
    local destination=add("Destination",P.index.destination.create(),gain)
    local m=assert(app.presenter.audition_source(destination))
    assert(#m.events>0 and m.events[1].velocity<app.presenter.audition_source(gen).events[1].velocity)
    do
        local key="six cards"
        local before=ok(host.read(binding))
        local desired=ok(B.desired(binding,before,m))
        local transaction=require("reaform.engine.write_transaction")
        local writes=ok(transaction.prepare(host,{{binding=binding,material=m,expected=before}}))
        ok(transaction.commit(host,writes,function() return a.EnumProjects(-1,"")==project end,
            function() return require("reaform.utils.result").ok(true) end,"ReaForm test"))
        local take=a.GetActiveTake(item)
        local _,count=a.MIDI_CountEvts(take)
        log(key,count,#m.events)
        assert(count==#m.events)
        local actual=ok(host.read(binding))
        local back={events={}}
        for index=0,count-1 do
            local valid,_,_,s,t,ch,p,v=a.MIDI_GetNote(take,index)
            assert(valid)
            back.events[index+1]={kind="note",pitch=p,velocity=v,channel=ch,
                start=(s-actual.origin_ppq)/actual.ticks_per_beat,duration=(t-s)/actual.ticks_per_beat}
        end
        local function signature(events)
            local t={}
            for _,e in ipairs(events) do if e.kind=="note" then
                t[#t+1]=string.format("%.4f %.4f %d %d %d",e.start,e.duration,e.pitch,e.channel,e.velocity)
            end end
            table.sort(t);return table.concat(t,";")
        end
        assert(signature(m.events)==signature(back.events),"MIDI differs")
        assert(B.owned_equal(binding,actual,desired),"Owned fields differ")
        ok(host.begin_undo("Check stale input"))
        local stale=host.write(binding,desired,before)
        ok(host.end_undo(false));assert(not stale.ok)
        log("readback and stale input guard passed")
    end

    ok(host.restore(binding,original))
    assert(B.equal(original,ok(host.read(binding))))
    local i=0
    local function inspect()
        i=i+1
        if list[i] then
            app.presenter.select_node(list[i])
            app.drafts["properties/"..list[i]]=true
            log("inspect",i)
            reaper.defer(inspect)
        else
            if app.open and app.graph_ui.last_scene then log("PASS") else log("FAIL UI") end
            app.open=false
            f:close()
        end
    end
    reaper.defer(inspect)
end
local function tick()
    if reaper.time_precise()-start<3 then reaper.defer(tick);return end
    local success,reason=xpcall(run,debug.traceback)
    if not success then log("FAIL",reason);f:close() end
end
tick()
