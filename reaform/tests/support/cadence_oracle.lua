-- A necessary-conditions proof for textbook 2:1. Work relative to the tonic.
-- No production imports. An empty set excludes every prefix. Nonempty sets
-- still need a complete witness (the tests also check these independently).
local function triad(x)
    local pcs={}
    for _,p in ipairs(x) do pcs[p%12]=true end
    for root=0,11 do
        for _,shape in ipairs({{4,7},{3,7},{3,6}}) do
            local third=(root+shape[1])%12
            if pcs[root] and pcs[third] and pcs[(root+shape[2])%12]
                and (x[1]%12==third or shape[2]==7 and x[1]%12==root) then
                return pcs
            end
        end
    end
end
local function ordered(x,final)
    if final then return x[1]<=x[2] and x[2]<=x[3] end
    return x[1]<x[2] and x[2]<x[3]
end
local function outer(a,b)
    local distance=(b[3]-b[1])%12
    return distance~=0 and distance~=7 or (b[1]-a[1])*(b[3]-a[3])<=0
end
local function changes(a,b)
    for i=1,3 do
        local d=math.abs(b[i]-a[i])
        if d==6 or d>9 and d~=12 then return false end
        -- Natural and raised seventh use the same letter.
        if d==1 and math.min(a[i],b[i])%12==10 then return false end
        if i>1 and (a[i-1]>b[i] or b[i-1]>a[i]) then return false end
    end
    return true
end
return function(mode,cf,mv,span,approach,upper)
    upper=upper or span
    local allowed={[0]=true,[2]=true,[5]=true,[7]=true}
    allowed[mode=="major" and 4 or 3]=true
    allowed[mode=="minor" and 8 or 9]=true
    allowed[mode=="major" and 11 or 10]=true
    local function chords(final)
        local chords={}
        for a=-span,upper do for b=-span,upper do
            local x={[cf]=final and 0 or approach or 2,[mv]=a,[6-cf-mv]=b}
            local function legal(p) return allowed[p%12] or not final and p%12==11 end
            if legal(a) and legal(b) and ordered(x,final) then
                if final then
                    local third=mode=="major" and 4 or 3
                    local good=true
                    for _,p in ipairs(x) do if p%12~=0 and p%12~=third and p%12~=7 then good=false end end
                    if x[1]%12==0 and good then chords[#chords+1]=x end
                elseif triad(x) then chords[#chords+1]=x end
            end
        end end
        return chords
    end
    local penultimate,final=chords(false),chords(true)
    local counts={weak=0,attacks=0,close=0,legal=0}
    for _,b in ipairs(penultimate) do
        local pcs=triad(b)
        if pcs[2] and pcs[11] then
            counts.weak=counts.weak+1
            for _,a in ipairs(penultimate) do
                local support=6-cf-mv
                if a[support]==b[support] and a[mv]~=b[mv] and changes(a,b) then
                    counts.attacks=counts.attacks+1
                    for _,z in ipairs(final) do
                        local resolves=true
                        for v=1,3 do
                            if b[v]%12==11 and z[v]~=b[v]+1 then resolves=false end
                        end
                        if resolves and changes(b,z) and b[mv]~=z[mv] then
                            counts.close=counts.close+1
                            if outer(a,z) and outer(b,z) then counts.legal=counts.legal+1 end
                        end
                    end
                end
            end
        end
    end
    return counts
end
