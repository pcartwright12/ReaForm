local function rows(path,visit)
    local f=assert(io.open("docs/"..path..".tsv"))
    f:read()
    local n=0
    for line in f:lines() do
        local cols={}
        for field in line:gmatch("[^\t]+") do cols[#cols+1]=field end
        visit(table.unpack(cols))
        n=n+1
    end
    f:close()
    return n
end
local ids,chapters={},{}
assert(rows("textbook-v1",function(id,ch,line,family,rule,level,test)
    assert(not ids[id] and test=="pair/"..id and level and rule and family)
    ids[id]={line=line,count=0}
    chapters[tonumber(ch)]=true
end)==81)
for i=0,12 do assert(chapters[i]) end
assert(rows("reafux-inventory",function(catalog,id,_,_,source)
    local entry=assert(ids[id],id)
    assert(source:match(":(%d+)$")==entry.line,id)
    entry.count=entry.count+1
end)==137)
for id,row in pairs(ids) do assert(row.count>0,id) end
local switches={
    ["cantus.cadence_approach"]="CF-TON-1",["cantus.length_phrase_shape"]="CF-DATA",
    ["cantus.melodic_range"]="CF-CON-1",["cantus.opening_closing"]="CF-TON-1",
    closing_interval="FS2-CAD",hidden_perfects="FS2-MOTION",
    intervoice_coincident_consonance="FS2-VERT",opening_interval="FS2-OPEN",
    parallel_perfects="FS2-PERF",vertical_consonance="DEF-VERTICAL-CLASS",
    ["vertical.enharmonic_spelling"]="DEF-VERTICAL-CLASS",
    voice_crossing="VOICE-CROSS-1",voice_overlap="VOICE-OVERLAP-1"
}
for suffix,id in pairs({apex_contour="CF-CON-1",contour_discipline="CF-CON-1",
    enharmonic_spelling="DEF-HORIZONTAL-CLASS",harmonic_suggestions="CF-BAL-1",
    leap_compensation="CF-CON-1",leap_size_limit="CF-MEL-1",outline_intervals="CF-BAL-1",
    repetition_control="CF-BAL-1",tritone_outline="CF-BAL-1"}) do switches["melodic."..suffix]=id end
local seen={}
assert(rows("reafux-policy",function(preset,key,severity)
    assert(ids[switches[key]],key)
    local triple=table.concat({preset,key,severity},"/")
    assert(not seen[triple])
    seen[triple]=true
end)==242)
print("12 chapters + shared, 81 IDs, 137 catalog rows, 242 legacy policy settings")
return ids
