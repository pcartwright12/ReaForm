local R=require("main")
local path="reaform/tests/support/fourth_references.lua"
assert(not io.open(path,"r"),"Baseline already exists")
local out=assert(io.open(path,"w"))
out:write("-- ReaForm C major cantus baseline before textbook corrections.\nreturn {\n")
for seed=1,32 do
    local pitches={}
    for _,note in ipairs(R.generate("cantus",{seed=seed}).data.generated.properties.events) do
        pitches[#pitches+1]=note.pitch
    end
    out:write("    {",table.concat(pitches,","),"},\n")
end
out:write("}\n")
out:close()
