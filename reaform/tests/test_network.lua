local function run()
-- Phase 1
local N=require("reaform.core.network")
local P=require("reaform.core.persistence")
local D=require("reaform.utils.data")
local function replay(x) return assert(P.decode_value(assert(P.encode_value(x).data)).data) end
local n=N.new()
local toy={cards={box={v="int"}},types={int=function(x)return math.type(x)=="integer" end}}
local a=N.add(n,"a","box",{v=1},12)
local b=N.add(n,"b","box",{v=2})
assert(N.index(replay(n),toy).a.at==12)
a.values.v="bad";assert(not pcall(N.index,n,toy));a.values.v=1
-- Phase 2
toy.links={match={from={"v","int"},to={"v","int"},mode="constraint"}}
local edge=N.connect(n,"equal","match","a","b")
b.locks.v=true
assert(N.validate(replay(n),toy).b.locks.v)
edge.to="missing";assert(not pcall(N.validate,n,toy));edge.to="b"
-- Phase 3
local solve=require("reaform.engine.network_solver")
toy.domain=function()return {{v=1},{v=2}} end
toy.links.match.test=function(x,y)return x.v==y.v and 0 or false end
N.connect(n,"back","match","b","a")
assert(solve(n,toy).a.v==2)
a.locks.v=true
local none,reason=solve(n,toy)
assert(not none and reason:find("equal") and a.values.v==1)
b.locks.v=false;assert(solve(n,toy).b.v==1)
assert(not solve(n,toy,0))
-- Phase 4
local H=require("reaform.rulesets.harmonic_network")
local h=H.example()
local x=assert(solve(h,H))
assert(x.previous.root==2 and x.previous.quality=="dominant7")
local mid=h.cards[2]
mid.values.root=9;mid.values.quality="minor"
local y=assert(solve(h,H))
assert(y.previous.root==4 and y.following.root==0 and not D.equal(x.xyz.voicing,y.xyz.voicing))
h.cards[3].values.voicing={60,64,67,72};h.cards[3].locks.voicing=true
local z=assert(solve(h,H))
assert(z.following.voicing[1]==60 and not D.equal(z.xyz.voicing,y.xyz.voicing))
h.cards[1].locks.root=true;assert(not solve(h,H))
h=H.example();h.cards[2].locks.root=false
h.cards[4].values.notes={65,69,72}
assert(solve(h,H).xyz.root==5)
-- Phase 5
local C=require("reaform.rulesets.contour")
local motif=C.extract(require("reaform.core.material").demo())
local peak=C.map(motif,60,"peak",1)
assert(peak.notes[3].pitch==60 and peak.notes[1].pitch==53 and peak.notes[3].duration==.5)
assert(C.map(motif,65,"trough",-1).notes[3].pitch==65)
-- Phase 6
local M=require("reaform.rulesets.structural_duet")
local o={network=M.example(),seed=1}
local duet,lines=M.realize(o)
assert(M.verify(duet,lines) and #duet==10 and duet[1][1].notes[2].pitch==lines[1].pitches[1]-1)
duet[2][2].notes[1].pitch=61
assert(not M.verify(duet,lines))
-- Phase 7
local R=require("reaform.rulesets.networks")
local L=require("reaform.rulesets.library")
local S=require("reaform.rulesets.studio")
local custom={["user.band"]={metric="pitch",operator=">=",value=0,second={join="AND",metric="pitch",operator="<=",value=127}}}
assert(S.decode(S.encode(S.make("cantus","Window",custom))).rules["user.band"].second.join=="AND")
local opts=R.options("duet_net");opts.cfRules=custom
assert(R.run("duet_net",opts).ok)
custom["user.band"].second.value=0
assert(not R.run("duet_net",opts).ok)
require("reaper.network_inspector")
for _,key in ipairs({"harmony_net","duet_net"}) do
    local op={kind="generate",ruleset=key,options=R.options(key)}
    local m=assert(L.run(op).data)
    assert(D.equal(m,L.run(replay(op)).data))
end
-- Phase 8
local options=R.options("duet_net")
local takes=R.explore("duet_net",options,3,5)
assert(#takes==2 and not options.frozen)
local changed=false
for i,e in ipairs(takes[1].material.events) do
    local other=takes[2].material.events[i]
    if e.start<2 or e.start>=5 then assert(D.equal(e,other))
    elseif e.pitch~=other.pitch then changed=true end
end
assert(changed and D.equal(R.render("duet_net",replay(takes[2].options)),takes[2].material))
local harmonies=R.explore("harmony_net",R.options("harmony_net"),2,3)
assert(#harmonies>1 and harmonies[2].options.network.cards[1].locks.voicing)
-- Phase 9
local plan=R.plan()
plan.sections={{first=0,last=4,repeats=1},{first=6,last=9,repeats=2},{first=0,last=4,repeats=1}}
plan.parts[1].channel=7
options.plan=plan
local form=R.render("duet_net",options)
assert(form.duration==14 and form.events[1].channel==6 and form.events[1].velocity<form.events[#form.events].velocity)
assert(D.equal(form,R.render("duet_net",replay(options))))
-- Phase 10
local sources=require("reaform.rulesets.motif_sources")
assert(#sources.row(1).pitches==12 and D.equal(sources.pulses(3,8),{2,3,3}))
local Midi=require("reaform.core.midi_snapshot")
local B=require("reaform.core.midi_binding")
local target={ownership={contents=true}}
local desired={midi_hex="",length_beats=4,ticks_per_beat=960,item_chunk="fixture"}
local function plus(ppq,status,flags)
    local extra=D.copy(desired)
    extra.midi_hex=Midi.encode({{ppq=ppq,message_hex=status,flags=flags}}).data
    return extra
end
local terminal=plus(3840,"b07b00",0)
assert(B.owned_equal(target,terminal,desired) and not B.equal(terminal,desired))
assert(not B.owned_equal(target,plus(3839,"b07b00",0),desired))
assert(not B.owned_equal(target,plus(3840,"b07b00",2),desired))
assert(not B.owned_equal(target,plus(3840,"b07a00",0),desired))
local Gui=require("reaper.composition_main")
local fake=require("reaform.tests.support.composition_ui_fake")
for _,item in ipairs(L.networks) do
    local app=assert(Gui.create_app({example="graph",load=false,autosave=false}).data)
    local function frame(click)
        local api,state,graph=fake.create({click=click})
        app.api,app.ctx,app.mermaid=api,{},graph
        Gui.render_frame(app);state.assert_balanced();app.process_pending()
    end
    frame(item.name.."##generate/"..item.key)
    local id=app.presenter.selected_node_id
    local m=assert(app.presenter.audition_source(id))
    assert(#m.events==(item.key=="duet_net" and 80 or 12))
    frame("Solve and apply network")
    assert(D.equal(m,app.presenter.audition_source(id)))
    local state=replay(app.workflow.snapshot())
    local r=require("reaform.engine.relational_engine").evaluate(state,{id})
    assert(r.ok and D.equal(m,r.data.state.outputs[id]))
    if item.key=="duet_net" then
        local inputs={}
        for i=1,2 do
            local line=require("reaform.core.material").demo()
            line.events[2].pitch=58-i
            line.events[3].pitch=57-i
            assert(app.presenter.add_stage("source","materials","Input "..i,nil,{material=line,workspace=require("reaform.core.composition_graph").workspace(require("reaform.core.composition_graph").node(state.graph,id))}).ok)
            inputs[i]=app.presenter.selected_node_id
            local linked=app.presenter.connect(inputs[i],id);assert(linked.ok,linked.errors[1] and linked.errors[1].message)
        end
        local before=assert(app.presenter.audition_source(id))
        assert(#before.events==70)
        local source=app.workflow.snapshot().sources[inputs[1]]
        source.events[2].pitch=55
        assert(app.presenter.dispatch({{kind="source_edit",node_id=inputs[1],material=source}}).ok)
        assert(not D.equal(before,app.presenter.audition_source(id)))
        app.presenter.select_node(id)
        frame("Solve and apply network")
        assert(app.presenter.audition_source(id))
    end
end
return {name="Relational networks and workbench",count=10}
end
if ...==nil then run() end
return {run=run}
