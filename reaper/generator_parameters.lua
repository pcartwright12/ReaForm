-- Musical provider controls live outside the graph renderer and generation engine.
return function(app,spec,opts,prefix,read,check,muted,text)
    local api,ctx=app.api,app.ctx
    opts.seed = read("seed", "Seed", opts.seed, "integer")
    if spec.study then
        muted(app,"Salzer & Schachter (1989)")
        if spec.key=="historical" then
            if check(app,prefix.."cycle","Integrated historical study",opts.cycle~=nil) then
                opts.cycle=read("cycle","Design (entries, ground, tenths, variations)",opts.cycle or "ground")
            else
            opts.cycle=nil
            local index=require("reaform.rulesets.counterpoint.history_index")
            local selected=app.drafts[prefix.."chapter"] or opts.example or 1
            local function title(i) return "10-"..i.."  "..index[i][1] end
            if api.ImGui_BeginCombo(ctx,"Chapter 10##"..prefix,title(selected)) then
                for i in ipairs(index) do
                    if api.ImGui_Selectable(ctx,title(i).."##"..prefix..i,i==selected) then
                        selected=i
                        app.drafts[prefix.."chapter"]=i
                    end
                end
                api.ImGui_EndCombo(ctx)
            end
            opts.example=selected
            muted(app,index[selected][3].." (p. "..index[selected][2]..")")
            end
        elseif spec.key=="harmonize" then
            opts.phrase_ends=read("phrase_ends","Phrase ends (note numbers)",opts.phrase_ends or "")
            opts.cadences=read("cadences","Cadences in order",opts.cadences or "")
            if check(app,prefix.."regions","Plan phrase keys",opts.regions~=nil) then
                opts.regions=read("regions","Keys in order",opts.regions or "home")
                muted(app,"home, dominant, relative, subdominant. Finish at home.")
            else opts.regions=nil end
            local function positions(field,title)
                local value=read(field,title,opts[field] or "")
                return value~="" and value or nil
            end
            opts.pivots=opts.regions and positions("pivots","Pivot notes in new keys") or nil
            opts.applied=positions("applied","V/V at notes")
            opts.sustain=positions("sustain","Continue previous harmony at notes")
            muted(app,"Use comma-separated soprano note numbers, starting at 1.")
            muted(app,"auto, authentic, half, plagal, deceptive, relative, dominant, picardy")
            opts.figuration=read("figuration","Lower voices (plain, flow, suspensions)",opts.figuration or "flow")
        elseif spec.key=="prolonged" then
            opts.elaboration=read("elaboration","Elaboration by span",opts.elaboration or "auto")
            muted(app,"Use nested for a neighbor elaborated by another neighbor.")
            muted(app,"Comma-separated cycle of auto, plain, neighbor, passing, chromatic, unfold, alternation, dominant, suspension.")
        elseif spec.key=="imitation" then
            opts.subject_notes=read("subject_notes","Subject notes",opts.subject_notes or 4,"integer")
            opts.entry_delay=read("entry_delay","Entry delay in notes",opts.entry_delay or opts.subject_notes,"integer")
            if check(app,prefix.."stagger","Set individual delays",opts.delays~=nil) then
                opts.delays=read("delays","Delay per answer",opts.delays or "2,3")
            else opts.delays=nil end
            if check(app,prefix.."tail","Add free continuation",opts.continuation~=nil) then
                opts.continuation=read("continuation","Free beats",opts.continuation or 4,"integer")
            else opts.continuation=nil end
            opts.entries=read("entries","Entries in scale steps from the subject",opts.entries or "0,7,14")
            opts.answer=read("answer","Answer (strict, diatonic, tonal, inversion)",opts.answer or "diatonic")
            opts.timing=read("timing","Timing (normal, augmentation, diminution)",opts.timing or "normal")
        end
    elseif spec.reference or spec.key=="cantus" then
        if check(app,prefix.."edition","Salzer & Schachter (1989)",opts.profile=="salzer_schachter_1989") then
            opts.profile="salzer_schachter_1989"
            muted(app,"Use the same edition on the cantus and species cards.")
        else
            opts.profile=check(app,prefix.."textbook","Textbook v1",opts.profile=="textbook_v1") and "textbook_v1" or nil
            opts.break_bar,opts.cross_bar,opts.pair,opts.imitate=nil,nil,nil,nil
            opts.second_break,opts.second_cross=nil,nil
        end
    end
    if spec.key == "cantus" then
        opts.length = read("length", "Notes (8–16)", opts.length or 10, "integer")
        if check(app,prefix.."fit4","Plan for fourth species",opts.fit_fourth~=nil) then
            opts.fit_combined=nil
            opts.fit_fourth=check(app,prefix.."fit4lower","Plan a lower voice",opts.fit_fourth=="below") and "below" or "above"
            opts.ascending=false
            muted(app,"Use the same mode, tonic and placement on the fourth-species card.")
        else
            opts.fit_fourth=nil
            opts.fit_combined=check(app,prefix.."fit3","Plan for three voices",opts.fit_combined)
            if opts.fit_combined then muted(app,"Match these ranks and texture on the combined card. Use seed 1 there.") end
            if opts.fit_combined and opts.profile and
                check(app,prefix.."auto_close","Choose cadence direction automatically",opts.ascending==nil) then
                opts.ascending=nil
            else
                opts.ascending=check(app,prefix.."ascending","Approach tonic from below",opts.ascending)
            end
        end
    end
    if spec.key=="species_31" then opts.pickup=check(app,prefix.."pickup","Rest for the first subdivision",opts.pickup) end
    if spec.key=="species_31" then opts.neighbors=check(app,prefix.."neighbors","Allow weak neighbors",opts.neighbors) end
    if spec.key=="counterpoint" then opts.allow_ties=check(app,prefix.."ties","Allow occasional two-bar holds",opts.allow_ties~=false) end
    if not spec.chromatic then
        opts.tonic = read("tonic", "Tonic (MIDI pitch)", opts.tonic or 60, "integer")
        opts.tonic_name = read("tonic_name","Tonic spelling (blank = automatic)",opts.tonic_name or "")
        opts.mode = read("mode", "Mode (major, minor, dorian…)", opts.mode or "major")
    end
    local edition=opts.profile=="salzer_schachter_1989"
    local combined=spec.key=="combined" or spec.key=="cantus" and opts.fit_combined
    if spec.key=="cantus" and opts.fit_fourth then
        opts.partner_low=read("partner_low","Partner lowest pitch",opts.partner_low or math.max(0,opts.tonic-19),"integer")
        opts.partner_high=read("partner_high","Partner highest pitch",opts.partner_high or math.min(127,opts.tonic+19),"integer")
        muted(app,"Match these limits on the Fourth species card.")
    end
    if combined then
            if spec.key=="cantus" then
                opts.partner_low=read("partner_low","Combined lowest pitch",opts.partner_low or math.max(0,opts.tonic-19),"integer")
                opts.partner_high=read("partner_high","Combined highest pitch",opts.partner_high or math.min(127,opts.tonic+19),"integer")
                muted(app,"Use these same limits on the Combined species card.")
            end
            opts.cantus_voice=read("cantus_voice","Cantus (1 low, 2 middle, 3 high)",opts.cantus_voice or 2,"integer")
            opts.moving_voice=read("moving_voice","Moving voice (1–3)",opts.moving_voice or 3,"integer")
            if edition and check(app,prefix.."paired","Two moving voices (chapter 9)",opts.pair~=nil) then
                opts.pair=read("pair","Species pair (2+2, 2+3, 2+4, 3+4, 5+5)",opts.pair or "2+2")
                opts.interaction=opts.pair=="2+3" and check(app,prefix.."interaction","Check passing motion on quarter three",opts.interaction) or nil
                muted(app,"The moving rank takes the first species listed. The remaining rank takes the second.")
                opts.imitate=opts.pair=="5+5" and check(app,prefix.."imitate","Imitate after one bar",opts.imitate) or nil
                if (opts.pair=="2+2" or opts.pair=="2+3" or opts.pair=="5+5" and not opts.imitate)
                    and check(app,prefix.."pair_rhythm","Alternate paired rhythm",opts.pair_rhythm~=nil) then
                    local florid=opts.pair=="5+5"
                    opts.pair_rhythm=read("pair_rhythm","Rhythm",opts.pair_rhythm or (florid and "sparse" or "lead_rest"))
                    muted(app,florid and "exchange, reverse, sparse, mirror" or "lead_rest, answer_rest")
                else opts.pair_rhythm=nil end
                if opts.imitate and check(app,prefix.."extended","Extend imitation",opts.answer_bars~=nil) then
                    opts.answer_bars=read("answer_bars","Bars to imitate",opts.answer_bars or 2,"integer")
                    opts.answer=read("answer","Answer (diatonic, strict, inversion, tonal)",opts.answer or "diatonic")
                else opts.answer_bars,opts.answer=nil,nil end
                opts.texture,opts.ratio=nil,nil
            else
                opts.pair,opts.imitate,opts.pair_rhythm=nil,nil,nil
                local texture=read("texture","Moving voice (0 = ratio, 4 = tied, 5 = florid)",opts.texture or 0,"integer")
                opts.texture=texture~=0 and texture or nil
                if not opts.texture then opts.ratio=read("ratio","Moving notes per beat (1–4)",opts.ratio or 2,"integer") end
            end
    elseif spec.reference and not spec.study then opts.below = check(app, prefix.."below", "Below reference", opts.below) end
    if spec.reference and not spec.study then
        opts.low = read("low", "Lowest pitch", opts.low or math.max(0,opts.tonic-19), "integer")
        opts.high = read("high", "Highest pitch", opts.high or math.min(127,opts.tonic+19), "integer")
    end
    local florid=spec.key=="species_5" or combined and opts.texture==5
    if combined then
        if opts.texture then opts.ratio=nil end
        if opts.ratio==3 then opts.neighbors=check(app,prefix.."neighbors","Allow weak neighbors",opts.neighbors)
        else opts.neighbors=nil end
        if opts.ratio~=3 and not edition then opts.pickup=nil end
    end
    if combined and edition and opts.mode=="phrygian" and opts.pair and not opts.imitate then
        opts.phrygian_cadence=check(app,prefix.."phrygian_cadence","Phrygian cadence",opts.phrygian_cadence) or nil
        muted(app,"Descending second and natural seventh. Match on both cards when planning.")
    else opts.phrygian_cadence=nil end
    if spec.key=="cantus" and combined and edition and opts.pair and not opts.imitate then
        opts.joint_pair=check(app,prefix.."joint_pair","Search cantus and both lines together",opts.joint_pair) or nil
        if opts.joint_pair then muted(app,"Deterministic search with default rules. Long phrases can take time.") end
    else opts.joint_pair=nil end
    if combined and (opts.ratio==3 or edition and (opts.ratio==2 or opts.ratio==4))
        or edition and (spec.key=="species_2" or spec.key=="species_3") then
        opts.pickup=check(app,prefix.."pickup","Rest for the first subdivision",opts.pickup)
    elseif edition and spec.key~="species_31" then opts.pickup=nil end
    if edition then
        local fourth=spec.key=="species_4" or opts.fit_fourth or combined and
            (opts.texture==4 or opts.pair=="2+4" or opts.pair=="3+4")
        local crossing=combined and opts.ratio==4 and opts.moving_voice==2 and not opts.pickup
        local interrupt=fourth and read("break_bar","Break ties at bar (0 = none)",opts.break_bar or 0,"integer")
        local cross=crossing and read("cross_bar","Middle voice below bass in bar (0 = none)",opts.cross_bar or 0,"integer")
        opts.break_bar=interrupt and interrupt~=0 and interrupt or nil
        opts.cross_bar=cross and cross~=0 and cross or nil
        local function second(first,field,title)
            if not first then return nil end
            local bar=read(field,title,opts[field] or 0,"integer")
            return bar~=0 and bar or nil
        end
        opts.second_break=second(opts.break_bar,"second_break","Second tie break (0 = none)")
        opts.second_cross=second(opts.cross_bar,"second_cross","Second crossing (0 = none)")
    end
    if florid or spec.key=="species_3" or combined and opts.ratio==4 then
        opts.figure=read("figure","Figure (auto, cambiata, double_neighbor)",opts.figure or "auto")
        if edition then muted(app,"Use ascending_cambiata to require the upward form.") end
        if opts.figure~="auto" and opts.figure~="" then
            opts.figure_bar=read("figure_bar","Figure bar (starts at 1)",opts.figure_bar or 2,"integer")
        else opts.figure_bar=nil end
    else opts.figure,opts.figure_bar=nil,nil end
    if edition and not florid and (opts.figure=="cambiata" or opts.figure=="ascending_cambiata") then
        opts.figure_beat=check(app,prefix.."third_beat","Begin on quarter three",opts.figure_beat==3) and 3 or nil
    else opts.figure_beat=nil end
    if florid then
        opts.rhythm=read("rhythm","Rhythm cells (blank = automatic)",opts.rhythm or "")
        muted(app,"Use flow for varied rhythm, or list cells separated by commas.")
        muted(app,edition and "halves, quarters, long_short, early_pair, late_pair, tied_quarters, tie" or
            "halves, quarters, long_short, short_long, eighths, turn, running, tie")
        opts.decorate_cadence=check(app,prefix.."decorate","Decorate the final suspension",opts.decorate_cadence)
    else opts.rhythm,opts.decorate_cadence=nil,nil end
end
