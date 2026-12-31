-- Compare against the previous review before assigning any instruments.
local Audio=require("reaform.engine.audition_audio")
local dir="output/listening/"
local out=assert(io.open(dir.."ensemble/events.tsv","w"))
require("scripts.listening_program")(function(id,m)
    local wav=assert(io.open(dir..id..".wav","rb"))
    Audio.write(assert(Audio.plan(m,120)),{write=function(_,s)
        assert(wav:read(#s)==s,"Baseline changed: "..id)
        return true
    end},function() end)
    assert(not wav:read(1))
    wav:close()
    for _,e in ipairs(m.events) do
        out:write(table.concat({id,m.duration,e.channel,e.start,e.duration,e.pitch,e.velocity},"\t"),"\n")
    end
    out:flush()
end)
out:close()
print("All mono sources matched")
