local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local edition="salzer_schachter_1989"
local function run()
    local function ref(tonic,length)
        return graph("cantus",{seed=3,profile=edition,tonic=tonic,length=length})
    end
    local function study(key,c,source)
        c.profile,c.seed=edition,1
        return graph(key,c,source)
    end
    local m=study("species_4",{break_bar=4,second_break=7,tonic=62},ref(62,12))
    local d={}
    for _,e in ipairs(m.events) do d[e.start]=e.duration end
    for _,t in ipairs({3,6}) do assert(d[t-.5]==.5 and d[t]==.5 and d[t+.5]==1) end
    local source=ref(60,10)
    local c={cantus_voice=3,moving_voice=2,ratio=4,cross_bar=4,second_cross=7}
    local x=study("combined",c,source)
    for _,e in ipairs(x.events) do
        if e.channel==1 then
            for _,b in ipairs(x.events) do
                if b.channel==0 and e.start>=b.start and e.start<b.start+b.duration then
                    assert((e.pitch<b.pitch)==(b.start==3 or b.start==6))
                end
            end
        end
    end
    study("combined",{pair="5+5",pair_rhythm="exchange",tonic=65},ref(65,10))
    assert(not R.generate("species_4",{profile=edition,reference=source,break_bar=4,second_break=5}).ok)
    return {name="Separated breaks, crossings and florid exchange",count=4}
end
return {run=run}
