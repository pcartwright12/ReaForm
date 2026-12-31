local oracle=require("reaform.tests.support.three_oracle")
local fixed={60,62,64,62,64,65,64,57,62,60}
for cf=1,3 do for mv=1,3 do if cf~=mv then
    local row={cf.."/"..mv}
    for kind=1,6 do
        local set,bar,i=oracle.enumerate({cf=cf,mv=mv,ref=fixed,kind=kind,legacy=arg[1]=="legacy"})
        row[#row+1]=bar and bar.."."..i or "possible"
    end
    print(table.concat(row," "))
end end end
