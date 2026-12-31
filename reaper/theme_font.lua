-- REAPER exposes live colors, but serializes Windows LOGFONTs in the theme.
-- Read only the theme entry, without extracting files or calling a shell.
local Font={}
local limit=512*1024

-- Bounded raw DEFLATE decoder for the small text entry in ReaperThemeZip.
local function inflate(bytes,size)
    local pos,bits,n,out=1,0,0,{}
    local function read(count)
        while n<count do
            bits=bits | (bytes:byte(pos)<<n)
            pos,n=pos+1,n+8
        end
        local v=bits & ((1<<count)-1)
        bits,n=bits>>count,n-count
        return v
    end
    local function tree(lengths)
        local codes,code={},0
        for len=1,15 do
            code=code<<1
            for j,width in ipairs(lengths) do
                if width==len then
                    assert(code<1<<len)
                    codes[(1<<len)+code]=j-1
                    code=code+1
                end
            end
        end
        return function()
            local key=1
            for _=1,15 do
                key=key*2+read(1)
                if codes[key] then return codes[key] end
            end
            error("Bad theme code")
        end
    end
    local function tables(kind)
        local l,d={},{}
        if kind==1 then
            for i=0,287 do l[i+1]=i<144 and 8 or i<256 and 9 or i<280 and 7 or 8 end
            for i=1,32 do d[i]=5 end
        else
            assert(kind==2)
            local a,b,c=read(5)+257,read(5)+1,read(4)+4
            local order={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
            local widths={}
            for i=1,19 do widths[order[i]+1]=i<=c and read(3) or 0 end
            local nextWidth=tree(widths)
            while #l<a+b do
                local v=nextWidth()
                if v<16 then l[#l+1]=v
                else
                    local value=v==16 and assert(l[#l]) or 0
                    local reps=v==16 and read(2)+3 or v==17 and read(3)+3 or read(7)+11
                    for _=1,reps do l[#l+1]=value end
                end
            end
            assert(#l==a+b)
            for i=b,1,-1 do d[i]=table.remove(l) end
        end
        return tree(l),tree(d)
    end
    local function run(index,group,offset)
        if index<group then return index+offset end
        local extra=index//group-1
        return ((group+index%group)<<extra)+read(extra)+offset
    end
    local final
    repeat
        final=read(1)
        local kind=read(2)
        if kind==0 then
            read(n%8)
            local count=read(16)
            assert(count+read(16)==65535 and #out+count<=size)
            for _=1,count do out[#out+1]=string.char(read(8)) end
        else
            local symbol,distance=tables(kind)
            while true do
                local v=symbol()
                if v==256 then break end
                assert(#out<size and v<=285)
                if v<256 then out[#out+1]=string.char(v)
                else
                    local length=v==285 and 258 or run(v-257,4,3)
                    local back=run(distance(),2,1)
                    assert(back<=#out and #out+length<=size)
                    for _=1,length do out[#out+1]=out[#out-back+1] end
                end
            end
        end
    until final==1
    assert(#out==size)
    return table.concat(out)
end

local function content(f)
    if f:read(4)~="PK\3\4" then f:seek("set");return f:read(limit) end
    local length=f:seek("end")
    f:seek("set",math.max(0,length-65557))
    local tail=f:read("a")
    local at=assert(tail:find("PK\5\6",1,true))
    local count,_,offset=string.unpack("<I2I4I4",tail,at+10)
    f:seek("set",offset)
    for _=1,math.min(count,20000) do
        local h=f:read(46)
        assert(h:sub(1,4)=="PK\1\2")
        local method=string.unpack("<I2",h,11)
        local packed,size,name,extra,comment=string.unpack("<I4I4I2I2I2",h,21)
        if name>0 and f:read(name):lower():match("%.reapertheme$") then
            assert(size<=limit and packed<=limit)
            f:seek("set",string.unpack("<I4",h,43)+26)
            local a,b=string.unpack("<I2I2",f:read(4))
            f:seek("cur",a+b)
            local data=f:read(packed)
            if method==0 then return data end
            if method==8 then return inflate(data,size) end
            return
        end
        f:seek("cur",extra+comment)
    end
end
function Font.parse(text)
    for _,key in ipairs({"lb_font2","lb_font","user_font0","tl_font","mi_font"}) do
        local hex=("\n"..text):match("\n"..key.."=(%x+)")
        if hex and #hex>=60 then
            local bytes=hex:gsub("%x%x",function(x) return string.char(tonumber(x,16)) end)
            local name=bytes:sub(29,60):match("^[^%z]+")
            local height=math.abs(string.unpack("<i4",bytes))
            if name and utf8.len(name) and not name:find("[%c/\\:]") and height>=6 and height<=96 then
                return {name=name,size=height,bold=string.unpack("<i4",bytes,17)>=600,italic=bytes:byte(21)~=0}
            end
        end
    end
end
function Font.read(path)
    if not path or path=="" then return end
    local f=io.open(path,"rb") or io.open(path.."Zip","rb")
    if not f then return end
    local ok,body=pcall(content,f)
    f:close()
    if ok and body then return Font.parse(body) end
end
return Font
