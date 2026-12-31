local cases=require("reaform.tests.support.parity_cases")
local R=require("main")
local function run()
    local n,failures=0,{}
    local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)reaform/tests/") or ""
    local file=assert(io.open(root.."docs/textbook-v1.tsv"))
    file:read()
    for line in file:lines() do
        local id,ch,_,family,rule,level=line:match("^(%S+)%s+(%d+)%s+(%d+)%s+(%S+)%s+(%S+)%s+(%S+)")
        for _,bad in ipairs({false,true}) do
            local key,c,i=cases.make(id,tonumber(ch),family,rule,bad)
            c.profile="textbook_v1"
            local spec=R.load_ruleset(key)
            local check=rule=="grid" and spec.constraints[1].id or level=="metadata" and "FS2-MOTION" or rule
            local found=false
            for _,r in ipairs(spec.constraints) do if r.id==check then
                found=true
                local ok,v=pcall(r.evaluation_function,c)
                local hit,detail=false,""
                if rule=="grid" then
                    hit=not ok
                    if hit then
                        local message=tostring(v)
                        assert(message:match("rhythm") or message:match("voice channel") or message:match("whole notes")
                            or message:match("florid rhythm") or message:match("duration"),id.." "..message)
                    end
                elseif not ok then detail=tostring(v)
                else
                    for _,pos in ipairs(v.metadata.positions) do if pos==i then hit=true end end
                    if level~="metadata" and v.metadata.level~=level then detail="wrong severity" end
                    if bad and hit then
                        for j,pos in ipairs(v.metadata.positions) do
                            local loc=assert(v.metadata.locations[j])
                            assert(loc.bar>=1 and loc.offset>=-1e-6 and loc.offset<1 and #loc.voices>0)
                            if level=="metadata" and pos==i then
                                assert(loc.bar==2 and loc.offset==0 and loc.motions[1].kind=="similar")
                            end
                        end
                    end
                end
                if detail~="" or hit~=bad then
                    failures[#failures+1]=id.." "..tostring(bad).." "..i.." "..detail
                end
            end end
            assert(found,id)
            n=n+1
        end
    end
    file:close()
    assert(#failures==0,table.concat(failures,"\n"))
    assert(n==162)
    for _,key in ipairs({"species_31","combined"}) do
        local c={ratio=3,pickup=true,profile="textbook_v1"}
        c.candidate=assert(R.generate(key,c).data.generated.properties)
        local t=math.huge
        for _,e in ipairs(c.candidate.events) do
            if key=="species_31" or e.channel==2 then t=math.min(t,e.start) end
        end
        assert(math.abs(t-1/3)<1e-6 and R.evaluate(key,c).data.evaluation.passed)
        n=n+1
    end
    for _,chapter in ipairs({5,7}) do
        local _,c=cases.make("test",chapter,"combined","grid",false)
        c.profile="textbook_v1"
        c.reference.events[2].pitch=64
        for _,event in ipairs(c.candidate.events) do
            if event.start==1 and event.channel==1 then event.pitch=64 end
        end
        local e=R.evaluate("combined",c).data.evaluation
        local found=false
        for _,d in ipairs(e.metadata.diagnostics) do
            if d.id=="combined.sonority" then
                for _,loc in ipairs(d.detail.locations) do if loc.bar==2 and loc.offset==0 then found=true end end
            end
        end
        assert(found)
        n=n+1
    end
    return {name="Textbook predicate pairs and variants",count=n}
end
return {run=run}
