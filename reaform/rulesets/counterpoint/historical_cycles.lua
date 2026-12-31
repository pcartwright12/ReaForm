-- Original integrated exercises. Each cycle has a shared design across
-- four spans. Indices address prior attacks, including across span edges.
return function(style,s,put,fixed)
    local p=s.pitch
    if style=="variations" then
        -- Six statements of one descending ground. The same stepwise
        -- turn passes between the upper parts. Delayed thirds in the
        -- soprano are prepared on the last attack of the previous span.
        assert(s.mode=="major","Choose major for these ground variations")
        local ground={{-7,-3,2},{-8,-3,1},{-9,-5,0},{-10,-5,-1},
            {-11,-7,-2},{-12,-3,0},{-13,-2,3},{-10,-1,1}}
        for span=1,6 do
            for j,degrees in ipairs(ground) do
                local a={p[degrees[1]],p[degrees[2]],p[degrees[3]]}
                if j==1 and span>1 then a[2]=p[0] end
                local duration=j==8 and 1.5 or 1
                if (j==2 or j==4) and (span==3 or span==5) then
                    fixed(.5,"suspension",{a[1],a[2],p[degrees[3]+1]},{false,false,true})
                    fixed(.5,"resolution",a,{true,true,false})
                elseif j<8 and j~=1 and (span==2 or span==4 or span==5 and j%2==1) then
                    local v=(span==4 or span==5 and j==5) and 2 or 3
                    local held={true,true,true}
                    held[v]=false
                    fixed(.5,"support",a)
                    put(.25,"turn",3,function()
                        local rows={}
                        for _,d in ipairs({1,-1}) do
                            local b={table.unpack(a)}
                            b[v]=p[degrees[v]+d]
                            if b[1]<b[2] and b[2]<b[3] then rows[#rows+1]=b end
                        end
                        return rows
                    end,held)
                    fixed(.25,"return",a,held)
                else
                    fixed(duration,span==6 and "reprise" or "ground",a)
                end
            end
        end
        fixed(2,"close",{p[-7],p[0],p[2]})
    elseif style=="entries" then
        -- Contrary lower support beneath a two-attack delayed answer.
        -- The final span releases the imitation into a cadence.
        local contour={0,1,2,1,0,-1,-2,-1}
        for j=1,32 do
            local pos=(j-1)%8+1
            local span=(j-1)//8
            local d=contour[pos]+({0,2,0,-1})[span+1]
            if j==25 then d=0 end
            local function options(q,i)
                local out={}
                local answer=j<=2 and p[d+5] or p[s.degree[q[i-2][2]]+7]
                if j>=31 then answer=p[d+5] end
                for _,b in ipairs({d-5,d-2,d-7,d-9,d-4,d-3,d-6}) do
                    local bass=p[b]
                    local V=require("reaform.rulesets.counterpoint.voice")
                    if V.consonant(answer-bass) and V.consonant(p[d]-bass) then
                        out[#out+1]={bass,p[d],answer}
                    end
                end
                return out
            end
            put(pos==8 and 1.5 or .75,j<=2 and "subject" or j>=31 and "release" or "answer",3,options)
        end
        fixed(2,"close",{p[-7],p[-3],p[0]})
    elseif style=="ground" then
        -- A four-note bass repeats under a compound upper melody. The
        -- third span answers higher, then the opening returns literally.
        for j=1,16 do
            local d=({-7,-8,-9,-10})[(j-1)%4+1]
            local function strand(n,label)
                put(.5,label,2,function(q,i)
                    if j>12 then return {q[i-24]} end
                    local b=j>4 and q[i-8][1] or p[d]
                    local lift=j>=9 and 2 or 0
                    local rows={}
                    for _,k in ipairs({n+lift,n+lift+2,n+lift-2,n==5 and 5 or 9}) do
                        local u=p[d+k]
                        if (n~=11 or u>q[i-1][2]) and u>b and require("reaform.rulesets.counterpoint.voice").consonant(u-b) then
                            rows[#rows+1]={b,u}
                        end
                    end
                    return rows
                end,label=="unfold" and {true} or nil)
            end
            strand(5,"ground")
            strand(11,"unfold")
        end
        fixed(1,"dominant",{p[-3],p[1]})
        fixed(2,"close",{p[-7],p[0]})
    elseif style=="tenths" then
        -- The outer tenths turn back between descents. Keep the inner
        -- sixth over the changing bass before releasing the seventh.
        for span=1,4 do
            local top=({-3,-2,-1,-3})[span]
            fixed(1,"preparation",{p[top],p[top+5],p[top+9]})
            for j=1,4 do
                local d=top-j
                fixed(.5,"suspension",{p[d],p[d+6],p[d+9]},{[2]=true})
                fixed(.5,"resolution",{p[d],p[d+5],p[d+9]},{true,false,true})
                if j==2 then
                    put(.25,"inflection",3,function()
                        return {{p[d],p[d+5]+1,p[d+9]},{p[d],p[d+5]-1,p[d+9]}}
                    end,{true,false,true})
                    fixed(.25,"return",{p[d],p[d+5],p[d+9]},{true,false,true})
                end
            end
        end
        fixed(2,"close",{p[-7],p[-3],p[2]})
    else error("Choose entries, ground, tenths or variations") end
end
