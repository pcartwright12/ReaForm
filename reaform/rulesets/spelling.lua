-- Scientific pitch names. The octave belongs to the natural letter (B#3 = C4).
local S={}
local names={"C","D","E","F","G","A","B"}
local natural={0,2,4,5,7,9,11}
local fifths={0,2,4,-1,1,3,5}
local offsets={major=0,dorian=-2,phrygian=-4,lydian=1,mixolydian=-1,minor=-3}
local signatures={"Cb","Gb","Db","Ab","Eb","Bb","F","C","G","D","A","E","B","F#","C#"}
local function accidental(d)
    return string.rep(d<0 and "b" or "#",math.abs(d))
end
local function index(letter)
    for i,n in ipairs(names) do if n==letter then return i end end
end
local function parse_name(name)
    if type(name)~="string" then return end
    local l,a,o=name:gsub("♭","b"):gsub("♯","#"):match("^([A-Ga-g])([#b]*)(%-?%d*)$")
    if not l or #a>2 or a:find("b") and a:find("#") or o=="-" then return end
    return index(l:upper()),a:sub(1,1)=="b" and -#a or #a,tonumber(o)
end
function S.read(value)
    local i,d,oct
    if type(value)=="table" then
        i,d,oct=index(value.letter),value.accidental or 0,value.octave
    else i,d,oct=parse_name(value) end
    if not i or type(d)~="number" or not math.tointeger(d) or math.abs(d)>2
        or type(oct)~="number" or not math.tointeger(oct) or oct< -2 or oct>10 then return end
    oct=math.tointeger(oct)
    return (oct+1)*12+natural[i]+d,oct*7+i,names[i]..accidental(d)..oct
end
local function alteration(pc,i) return (pc-natural[i]+6)%12-6 end
function S.key(tonic,mode,root,scale)
    local preferred
    if root~=nil and root~="" then
        local i,d,oct=parse_name(root)
        assert(i and not oct and (natural[i]+d-tonic)%12==0,"Tonic name must match the MIDI tonic, e.g. F# or Gb")
        preferred=i
    end
    local first,count
    for i=1,7 do
        local n=fifths[i]+7*alteration(tonic,i)+offsets[mode]
        if (not preferred or preferred==i) and (not count or math.abs(n)<math.abs(count)) then first,count=i,n end
    end
    assert(count and math.abs(count)<=7,"Choose an enharmonic tonic with at most seven key accidentals")
    local key={signature=signatures[count+8],tonic=names[first]..accidental(alteration(tonic,first)),letters={},cache={}}
    for degree,d in ipairs(scale) do key.letters[(tonic+d)%12]=(first+degree-2)%7+1 end
    -- Modal ficta and melodic minor preserve the letter of degrees six and seven.
    key.letters[(tonic+9)%12]=(first+4)%7+1
    key.letters[(tonic+11)%12]=(first+5)%7+1
    for pc=0,11 do
        if not key.letters[pc] then
            local direction=count<0 and 1 or -1
            key.letters[pc]=key.letters[(pc+direction)%12]
        end
    end
    return key
end
function S.name(key,p)
    if not key.cache[p] then
        local i=key.letters[p%12]
        local d=alteration(p,i)
        key.cache[p]=names[i]..accidental(d)..(math.floor((p-d)/12)-1)
    end
    return key.cache[p]
end
function S.matches(key,event)
    if event.spelling==nil then return true end
    local pitch,_,name=S.read(event.spelling)
    return pitch==event.pitch and name==S.name(key,pitch)
end
function S.interval(a,b)
    local p,x=S.read(a)
    local q,y=S.read(b)
    if not p or not q then return end
    local span=math.abs(y-x)
    local degree=span%7+1
    local diff=(y>=x and q-p or p-q)-natural[degree]-12*math.floor(span/7)
    local perfect=degree==1 or degree==4 or degree==5
    local quality=diff>0 and "augmented" or diff==0 and (perfect and "perfect" or "major")
        or diff==-1 and not perfect and "minor" or "diminished"
    return span+1,quality
end
function S.melodic(key,a,b)
    if not a or not b or a==b then return true end
    key.intervals=key.intervals or {}
    local pair=a*128+b
    if key.intervals[pair]~=nil then return key.intervals[pair] end
    local _,quality=S.interval(S.name(key,a),S.name(key,b))
    key.intervals[pair]=quality~="augmented" and quality~="diminished"
    return key.intervals[pair]
end
function S.rule()
    return {id="pitch.spelling",description="Match note letters, accidentals and octave to the key and avoid altered melodic intervals",
        test=function(s,q,i)
            if s.misspelled and s.misspelled[i] then return false end
            if s.reference_spelling and s.reference_spelling[s.grid[i].bar or i] then return false end
            if i==1 then return true end
            if s.voices then
                for v=1,s.voices do
                    if not S.melodic(s.key,q[i-1][v],q[i][v]) then return false end
                end
                return true
            end
            return S.melodic(s.key,q[i-1],q[i])
        end}
end
return S
