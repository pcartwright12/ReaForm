-- Run as a REAPER action. Uses a throwaway document and SWS, never the transport.
local root=assert(debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/"))
package.path=root.."/?.lua;"..root.."/?/init.lua;"..package.path
local dir=root.."/output"
reaper.RecursiveCreateDirectory(dir,0)
local report=assert(io.open(dir.."/musical-acceptance.txt","w"))
local function log(...)
    report:write(table.concat({...}," "),"\n")
    report:flush()
end
local function ok(r)
    assert(r.ok,r.errors[1] and r.errors[1].message)
    return r.data
end
local function state()
    return table.concat({reaper.CountTracks(0),reaper.CountMediaItems(0),reaper.GetProjectStateChangeCount(0),reaper.GetPlayState()},":")
end
local initial=state()
log(os.date("%Y-%m-%d %H:%M:%S"),reaper.GetAppVersion(),initial)
local app
local function run()
    -- A new REAPER instance finishes constructing the blank project after
    -- startup scripts have been loaded. Record the idle state before creating UI.
    local start=reaper.time_precise()
    while reaper.time_precise()-start<3 do coroutine.yield() end
    initial=state()
    log("before creating ReaForm",initial)
    local Library=require("reaform.rulesets.library")
    app=assert(require("reaper.composition_main").run({load=false,autosave=false,example="graph",
        audition={volume=0},width=1320,height=800,force_size=true}))
    assert(app.mode=="demo")
    log(app.window_title)
    reaper.atexit(function()
        if io.type(report)=="file" then
            log("INTERRUPTED")
            report:close()
        end
    end)
    local p=app.presenter
    local function generate(key,seed,ref,options)
        local op={kind="generate",ruleset=key,options=options or {seed=seed}}
        if key=="cantus" or Library.get(key).reference then op.options.profile="textbook_v1" end
        ok(p.add_stage("generate","development",Library.get(key).name,ref,
            {workspace="Motifs",operation=op,no_parent=not ref}))
        local id=p.selected_node_id
        local m=assert(p.audition_source(id),key.." not ready")
        local evaluation=ok(Library.run(op,ref and p.audition_source(ref),m)).evaluation
        assert(evaluation.passed,key.." evaluation")
        log(key,#m.events,m.duration,evaluation.score)
        return id
    end
    local cf=generate("cantus",3)
    local stages={}
    for _,spec in ipairs(Library) do
        if spec.key~="cantus" then
            local id=generate(spec.key,1,spec.reference and cf or nil)
            if spec.key=="counterpoint" or spec.key=="species_4" then
                ok(p.add_stage("parallel","development",spec.name.." duet",cf,{workspace="Motifs"}))
                local layer=p.selected_node_id
                ok(p.connect(id,layer))
                assert(#p.audition_source(layer).events==#p.audition_source(id).events+#p.audition_source(cf).events)
                stages[#stages+1]={layer,spec.key}
            elseif spec.key=="chorale" then stages[#stages+1]={id,spec.key} end
        end
        coroutine.yield()
    end
    local paired=generate("cantus",8,nil,{seed=8,fit_fourth="below",mode="minor"})
    generate("species_4",1,paired,{seed=1,below=true,mode="minor"})
    log("paired minor below", app.scores and "ScoreWright available" or "piano roll")
    app.graph_ui.piano_roll=true
    app.graph_ui.fit=true
    coroutine.yield()
    local original=app.workflow.snapshot().outputs[paired]
    ok(p.dispatch({{kind="configure",node_id=paired,operation={
        kind="generate",ruleset="cantus",options={seed=9,fit_fourth="below",mode="minor"}}}}))
    assert(not require("reaform.utils.data").equal(original,app.workflow.snapshot().outputs[paired]))
    assert(p.audition_source(p.selected_node_id))
    log("paired reroll ready")
    local planned=generate("cantus",1,nil,{seed=1,fit_combined=true,cantus_voice=3,moving_voice=2,texture=4})
    generate("combined",1,planned,{seed=1,cantus_voice=3,moving_voice=2,texture=4})
    coroutine.yield()
    local flat=generate("cantus",1,nil,{seed=1,tonic=61,tonic_name="Db"})
    assert(p.audition_source(flat).events[1].spelling=="Db4")
    local phrase=generate("cantus",1)
    generate("species_31",1,phrase,{seed=1,pickup=true})
    for _,name in ipairs({"cambiata","double_neighbor","decorated_resolution"}) do
        local options={seed=1,ratio=4,figure=name}
        if name=="decorated_resolution" then options={seed=1,texture=5,decorate_cadence=true} end
        local id=generate("combined",1,phrase,options)
        local hits=0
        for _,e in ipairs(p.audition_source(id).events) do if e.figure==name then hits=hits+1 end end
        assert(hits>=3)
        log("figure",name,hits)
        coroutine.yield()
    end
    log("musicianship",require("reaform.tests.test_musicianship").run().count)
    log("default-range planning",require("reaform.tests.test_planning_limits").run().count)
    coroutine.yield()
    log("minimum range suggestions",require("reaform.tests.test_range_advice").run().count)
    log("species range checks",require("reaform.tests.test_species_advice").run().count)
    coroutine.yield()
    log("Salzer and Schachter 1989",require("reaform.tests.test_salzer_schachter").run().count)
    coroutine.yield()
    log("Advanced studies",require("reaform.tests.test_advanced_studies").run().count)
    coroutine.yield()
    log("Historical studies",require("reaform.tests.test_historical").run().count)
    coroutine.yield()
    local release=require("reaform.tests.test_parity_release").run(function(cf,mv,kind)
        if kind==6 then log("replayed six textures",cf,mv) end
        coroutine.yield()
    end)
    log("held-out and graph replay",release.count)
    local persistence=require("reaform.core.persistence")
    local doc=ok(persistence.decode_value(ok(persistence.encode_value(app.workflow.export()))))
    local restored=ok(require("reaform.workflows.composition_workflow").create({document=doc}))
    assert(require("reaform.utils.data").equal(restored.snapshot().outputs,app.workflow.snapshot().outputs))
    log("workbench reload passed")
    for _,stage in ipairs(stages) do
        ok(p.select_node(stage[1]))
        ok(app.audition(stage[1],false))
        local start,maximum,saved=reaper.time_precise(),0,false
        while app.player.active do
            local a=app.player.active
            assert(reaper.time_precise()-start<a.seconds+15,"Playback timed out")
            if a.handle and not saved then
                local f=assert(io.open(a.path,"rb"))
                local wav=f:read("*a")
                f:close()
                assert(wav:sub(1,4)=="RIFF" and #wav>44)
                local copy=assert(io.open(dir.."/acceptance-"..stage[2]..".wav","wb"))
                copy:write(wav)
                copy:close()
                saved=true
            end
            maximum=math.max(maximum,a.position)
            coroutine.yield()
        end
        assert(saved and maximum>0,"No playback progress")
        log("played",stage[2],maximum)
    end
    log("after playback",state())
    assert(initial==state(),"REAPER project or transport changed during test")
    log("PASS",state())
end
local job=coroutine.create(run)
local function tick()
    local success,err=coroutine.resume(job)
    if success and coroutine.status(job)~="dead" then reaper.defer(tick); return end
    if not success then log("FAIL",debug.traceback(job,tostring(err))) end
    if app then app.player.stop(); app.open=false end
    report:close()
end
tick()
