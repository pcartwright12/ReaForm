-- Independent finite enumeration for the ten-bar C-major acceptance set.
-- Counts all strict solutions without calling any ReaForm predicate or search.
local diatonic={[0]=true,[2]=true,[4]=true,[5]=true,[7]=true,[9]=true,[11]=true}
local consonance={[0]=true,[3]=true,[4]=true,[7]=true,[8]=true,[9]=true}
local leaps={[1]=true,[2]=true,[3]=true,[4]=true,[5]=true,[7]=true,[8]=true,[9]=true,[12]=true}
local function resolve(above,gap,change)
    local pc=gap%12
    if consonance[pc] then return true end
    if change~=-1 and change~=-2 then return false end
    local to=(gap+(above and change or -change))%12
    if not above then return pc<=2 and (to==3 or to==4) end
    if pc==5 then return to==3 or to==4 end
    if pc>=10 then return to==8 or to==9 end
    return pc<=2 and gap>12 and to==0
end
local function count(cf,above)
    local sign=above and 1 or -1
    local n=#cf
    assert(n==10 and cf[n]==60 and cf[n-1]==62)
    local q={}
    local walked,complete=0,0
    local function valid(i,p)
        local gap=(p-cf[i])*sign
        if gap<0 or gap>19 or not consonance[gap%12] then return false end
        if i~=1 and i~=n and gap==0 then return false end
        if i<n-1 and (p-cf[i+1])*sign<0 then return false end
        if i==n-1 and p~=59 and p~=59+sign*12 then return false end
        if i==n and (p~=q[i-1]+1 or gap~=0 and gap~=12) then return false end
        if i==1 then return true end
        local d=p-q[i-1]
        if not leaps[math.abs(d)] then return false end
        if i>2 then
            local prior=q[i-1]-q[i-2]
            if math.abs(prior)>=5 and prior*d>=0 then return false end
        end
        if i<n and not resolve(above,(q[i-1]-cf[i])*sign,d) then return false end
        -- At the last bar the prior downbeat was the preceding held note.
        local previous=i==n and q[i-2] or q[i-1]
        local a,b=i==n and cf[i-1] or cf[i],i==n and cf[i] or cf[i+1]
        local interval=(previous-a)*sign%12
        if (interval==0 or interval==7) and (p-b)*sign%12==interval and (p-previous)*(b-a)>0 then return false end
        return true
    end
    local function extend(i)
        if i==n+1 then complete=complete+1; return end
        for p=41,79 do
            if diatonic[p%12] and valid(i,p) then
                if i==n-2 then walked=walked+1 end
                q[i]=p
                extend(i+1)
            end
        end
    end
    extend(1)
    return complete,walked
end
return count
