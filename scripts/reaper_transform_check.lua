-- Run in an isolated REAPER instance on the empty output-card fixture only.
local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/")
package.path=root.."/?.lua;"..package.path
local a=reaper
local function ok(r) assert(r.ok,r.errors[1] and r.errors[1].message);return r.data end
local function run()
    local project,path=a.EnumProjects(-1,"")
    assert(path:gsub("\\","/"):lower()==(root.."/output/output-card-fixture.rpp"):lower(),path)
    assert(a.CountTracks(project)==0 and a.CountMediaItems(project)==0 and a.GetPlayStateEx(project)==0)
    local host=ok(require("reaper.midi_host").create(a))
    local writes=require("reaform.engine.write_transaction")
    local P=require("reaform.rulesets.processes")
    local Midi=require("reaform.core.midi_snapshot")
    local notes=require("reaform.core.property_composition").notes
    local result=require("reaform.utils.result")
    local original=host.write
    host.write=function(binding,desired,before)
        local receipt=original(binding,desired,before)
        if receipt.ok then
            local actual=ok(host.read(binding))
            if not require("reaform.core.midi_binding").owned_equal(binding,actual,desired) then
                error(("Length %.17g / %.17g, requested %s, got %s"):format(desired.length_beats,actual.length_beats,desired.midi_hex,actual.midi_hex))
            end
        end
        return receipt
    end
    local function write(m)
        local binding
        ok(host.create_output("out",m.duration,"new",function(b)
            binding=b
            local plan=ok(writes.prepare(host,{{binding=b,material=m}}))
            return writes.commit(host,plan,function() return true end,function() return result.ok({}) end)
        end))
        local take=ok(host.context(binding)).take
        local _,count=a.MIDI_CountEvts(take)
        local expected=assert(notes(m))
        assert(count==#expected,"Incorrect note count")
        local actual={}
        for i=1,count do
            local valid,_,_,start,stop,ch,pitch,velocity=a.MIDI_GetNote(take,i-1)
            assert(valid)
            local qn=a.MIDI_GetProjQNFromPPQPos(take,start)
            actual[i]={start=qn,duration=a.MIDI_GetProjQNFromPPQPos(take,stop)-qn,channel=ch,pitch=pitch,velocity=velocity}
        end
        for _,n in ipairs(expected) do
            local channel=n.off and tonumber(n.on.message_hex:sub(2,2),16) or n.on.channel or 0
            local found
            for j,v in ipairs(actual) do
                if channel==v.channel and v.pitch==n.pitch and v.velocity==n.velocity and math.abs(v.start-n.start)<0.001
                    and math.abs(v.duration-n.duration)<0.002 then found=j;break end
            end
            assert(found,"Missing note "..n.pitch.." at "..n.start)
            table.remove(actual,found)
        end
        return ok(Midi.material(ok(host.read(binding)),"captured"))
    end
    a.SetEditCurPos2(project,0,false,false)
    local demo=require("reaform.core.material").demo()
    demo.events[2].start=1.125
    demo.events[2].duration=0.875
    demo.events[2].channel=1
    local raw=write(demo)
    local runner=require("reaform.engine.transform_runner")
    local library=require("reaform.rulesets.library")
    local function controlled(recipe,options,target)
        recipe.mechanisms=options
        return ok(runner.run(recipe,{{material=raw,port="Material",edge_id="source"}},"out",library,target))
    end
    local shifted={kind="relation",transpose=12}
    local selected=write(controlled(shifted,{low=61,channel=2,strength=50,iterations=2,keep_velocity=true}))
    assert(notes(selected)[2].pitch==76 and notes(selected)[3].pitch==67)
    local inverse=controlled({kind="relation",inversion_axis=60},{})
    local morphed=write(controlled(shifted,{finish=2},inverse))
    assert(notes(morphed)[1].pitch==72 and notes(morphed)[3].pitch==53)
    local ramped=write(controlled(shifted,{parameter="transpose",target=0,finish=2}))
    assert(notes(ramped)[1].pitch==72 and notes(ramped)[3].pitch==67)
    local example=controlled({kind="relation",inversion_axis=65},
        {low=61,condition="Weak beats",probability=70,seed=23,strength=0,strength_end=100,finish=32,
            keep_onsets=true,keep_lengths=true})
    write(example)
    write(controlled(P.index.ornament.create(),{strength=60,probability=80,seed=123}))
    write(controlled(P.index.cc_shape.create(),{strength=60}))
    local count,errors=0,{}
    for _,def in ipairs(P.list) do
        if def.fields then
            local op=def.create()
            if def.key=="variation" then op.settings.chance=100 end
            local success,reason=pcall(function()
                local inputs={}
                for _,port in ipairs(def.ports) do inputs[#inputs+1]={port=port,material=raw} end
                write(ok(P.execute(op,inputs)))
            end)
            if success then count=count+1 else errors[#errors+1]=def.key.." / "..tostring(reason) end
        end
    end
    assert(#errors==0,table.concat(errors,"\n"))
    local function join(mode,second)
        local op=P.index.elision.create()
        op.settings.mode=mode
        return P.execute(op,{{port="Material",material=raw},{port="Second",material=second}})
    end
    local up=P.index.diatonic.create()
    up.settings.steps=4
    local matching=ok(P.execute(up,{{port="Material",material=raw}}))
    assert(not join("Require match",raw).ok)
    for _,mode in ipairs({"Preserve A","Preserve B","Transpose A","Transpose B","Timed overlap","Require match"}) do
        local success,reason=pcall(function()
            local joined=ok(join(mode,mode=="Require match" and matching or raw))
            local line=assert(notes(write(joined)))
            if mode~="Timed overlap" then
                assert(line[3].pitch==line[4].pitch and line[3].start<line[4].start)
            end
        end)
        assert(success,mode.." / "..tostring(reason))
    end
    return count
end
local start=a.time_precise()
local function tick()
    if a.time_precise()-start<3 then a.defer(tick);return end
    local success,reason=xpcall(run,debug.traceback)
    local f=assert(io.open(root.."/output/transform-expanded-check.txt","w"))
    f:write(success and ("PASS - shared controls, "..reason.." transforms and all seven Elision modes read back from REAPER") or reason)
    f:close()
end
tick()
