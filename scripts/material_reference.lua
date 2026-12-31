-- Run from the project root after editing the property registry.
local spec=require("reaform.rulesets.material_spec")
local out=assert(io.open("docs/material-properties.md","wb"))
out:write("# Musical property reference\n\n")
out:write("Generated from the [version "..spec.version.." registry](../reaform/rulesets/material_spec.lua). See the [specification](musical-material.md) for ordering, missing values, MIDI preservation and alignment.\n\n")
out:write("Ranges include both endpoints. A minimum alone gives a lower bound. Dependencies name other outputs used in the calculation. Blank dependencies indicate direct event or annotation access.\n")
local family
for _,d in ipairs(spec.catalog()) do
    if d.family~=family then
        family=d.family
        out:write("\n## "..family.."\n\n")
        out:write("| Output | Origin | Type and axis | Unit and range | Definition | Dependencies |\n")
        out:write("| --- | --- | --- | --- | --- | --- |\n")
    end
    local limits=d.min and (d.max and (" "..d.min.." to "..d.max) or (" from "..d.min)) or ""
    out:write("| "..table.concat({d.name,d.origin,d.kind.." / "..d.axis,d.unit..limits,d.definition,table.concat(d.depends,", ")}," | ").." |\n")
end
assert(out:close())
