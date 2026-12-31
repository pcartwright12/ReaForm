local V=require("reaform.rulesets.counterpoint.voice")
local Figures=require("reaform.rulesets.counterpoint.figures")
local cells={
    early_pair={.25,.125,.125,.25,.25},late_pair={.5,.25,.125,.125},tied_quarters={.25,.25,1},
    halves={.5,.5},quarters={.25,.25,.25,.25},long_short={.5,.25,.25},
    short_long={.25,.25,.5},eighths={.25,.125,.125,.5},turn={.5,.125,.125,.25},
    running={.25,.25,.125,.125,.25},tie={.5,1},release={.5}
}
local function flow(s,seed)
    local vocabulary={"halves","quarters","long_short","short_long","eighths","turn","running"}
    if s.edition then vocabulary={"halves","quarters","long_short","late_pair"} end
    local result={}
    for i=1,s.base-4 do
        repeat
            seed=(1664525*seed+1013904223)&0xffffffff
            result[i]=vocabulary[seed%#vocabulary+1]
        until result[i]~=result[i-1]
    end
    return result
end
-- When reviewing imported notes, infer only supported cells. The normal
-- reader still checks every onset, duration, channel and tie against the grid.
local function infer(c,s,rank)
    local bars,decorated={},false
    for _,e in ipairs(require("reaform.rulesets.line").notes(c.candidate)) do
        if not rank or (e.channel or 0)==rank-1 then
            local bar=math.floor(e.start/s.beat+1e-7)+1
            if bar>=2 and bar<=s.base-3 then
                bars[bar]=bars[bar] or {}
                table.insert(bars[bar],e.duration/s.beat)
            elseif bar==s.base-2 and math.abs(e.duration/s.beat-.75)<1e-6 then
                decorated=true
            end
        end
    end
    local patterns={}
    for bar=2,s.base-3 do
        local durations=bars[bar] or {}
        for name,cell in pairs(cells) do
            local match=#durations==#cell
            if match then
                for j,d in ipairs(cell) do if math.abs(d-durations[j])>1e-6 then match=false end end
            end
            if match then patterns[bar-1]=name; break end
        end
        assert(patterns[bar-1],"Unsupported florid rhythm in bar "..bar)
    end
    return patterns,decorated
end
return function(c,kind,rank)
    local s=V.prepare(c)
    Figures.configure(s,c,kind)
    s.pickup=(kind==31 or s.edition and (kind==2 or kind==3)) and c.pickup==true
    local interrupt=s.edition and kind==4 and c.break_bar
    if interrupt then
        assert(math.tointeger(interrupt) and interrupt>=3 and interrupt<=s.base-2,"Break syncopation on an interior downbeat from bar 3 through the third-last bar")
    end
    local second=kind==4 and c.second_break
    if second then
        assert(interrupt and math.tointeger(second) and second>=interrupt+2 and second<=s.base-2,
            "Resume syncopation between two interior breaks")
    end
    local decorated=kind==5 and c.decorate_cadence==true
    local patterns={"long_short","eighths","short_long"}
    if s.edition then patterns={"long_short","late_pair","quarters","halves"} end
    if kind==5 and c.candidate then
        local inferred,has_decoration=infer(c,s,rank)
        if not c.rhythm or c.rhythm=="" then patterns=inferred end
        if c.decorate_cadence==nil then decorated=has_decoration end
    end
    assert(not decorated or s.base>=4,"A decorated cadence needs at least four bars")
    if kind==5 and c.rhythm and c.rhythm~="" then
        if c.rhythm=="flow" then patterns=flow(s,c.seed or 1)
        else
            patterns={}
            assert(type(c.rhythm)=="string","Enter a list of florid cells")
            for name in c.rhythm:gmatch("[^,%s]+") do
                assert(cells[name] and name~="release","Unknown florid rhythm cell "..name)
                patterns[#patterns+1]=name
                if name=="tie" or name=="tied_quarters" then patterns[#patterns+1]="release" end
            end
            assert(#patterns>0,"Choose florid rhythm cells")
        end
    end
    local grid={}
    local previous,repeats=nil,0
    local function slot(t,d)
        grid[#grid+1]={start=t*s.beat,duration=d*s.beat,bar=math.floor(t)+1,
            strong=t%1==0,held=t+d>math.floor(t)+1+1e-6}
    end
    for bar=0,s.base-2 do
        if kind==4 then
            if interrupt==bar+1 or second==bar+1 then slot(bar,0.5) end
            slot(bar+0.5,(bar==s.base-2 or interrupt==bar+2 or second==bar+2) and 0.5 or 1)
        elseif kind==5 then
            if bar==0 then slot(0.5,0.5)
            elseif bar==s.base-2 then
                if decorated then
                    slot(bar+.25,.125); grid[#grid].decoration=1
                    slot(bar+.375,.125); grid[#grid].decoration=2
                elseif not grid[#grid].held then slot(bar,0.5) end
                slot(bar+0.5,0.5)
                if decorated then grid[#grid].decoration=3 end
            elseif bar==s.base-3 then
                if not grid[#grid].held then slot(bar,0.5) end
                slot(bar+0.5,decorated and .75 or 1)
            else
                local t=bar
                local name=bar+1==s.figure_bar and "quarters" or patterns[(bar-1)%#patterns+1]
                if grid[#grid].held then
                    assert(name=="release","A tied bar must have room to resolve before the next figure")
                    t=t+.5
                elseif name=="release" then
                    assert(bar==s.figure_bar,"Missing tie preparation")
                    name="halves"
                end
                if s.edition then
                    assert(name~="short_long" and name~="eighths" and name~="turn" and name~="running",
                        "Use a tied continuation after short notes and place eighth pairs on quarter two or four")
                else
                    assert(name~="early_pair" and name~="late_pair" and name~="tied_quarters","Choose Salzer and Schachter 1989 for this rhythm")
                end
                repeats=previous==name and repeats+1 or 1
                previous=name
                local first=#grid+1
                for _,d in ipairs(cells[name]) do slot(t,d); t=t+d end
                grid[first].repetitive=repeats>=3
            end
        else
            local count=kind==2 and 2 or kind==31 and 3 or 4
            for j=bar==0 and s.pickup and 1 or 0,count-1 do slot(bar+j/count,1/count) end
        end
    end
    slot(s.base-1,1)
    s.grid,s.n=grid,#grid
    return s
end
