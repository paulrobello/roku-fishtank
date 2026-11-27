' Low detail keeps a quiet reef: one seaweed and six individuals over the
' continuous backdrop. Like Potato, it skips schools and optional extras.
function reefDetailFishPlan(cfg as object, name as string, school = invalid as dynamic, lionfish = invalid as dynamic) as object
    density = "calm"
    if name = "high" then density = "normal"
    plan = sceneCfgDensityPlan(cfg, density)
    if school = false or (school = invalid and reefDetailMinimal(name)) or name = "potato" then
        plan.school = invalid
        plan.nightSchool = invalid
    end if
    minimal = reefDetailMinimal(name)
    if not minimal and lionfish <> false then return plan
    cap = 1
    if name = "low" then cap = 2
    lanes = []
    for each entry in plan.lanes
        groups = []
        if minimal then
            lowLionfish = invalid
            hasLionfish = false
            for each group in entry.groups
                if group.count > 0 then
                    first = { species: group.species, count: 1 }
                    if group.species = "lionfish" then lowLionfish = first
                    if groups.count() < cap then
                        groups.push(first)
                        if group.species = "lionfish" then hasLionfish = true
                    end if
                end if
            end for
            ' Low opt-in swaps one occupant, rather than increasing its fish budget.
            if name = "low" and lionfish = true and lowLionfish <> invalid and not hasLionfish then groups[groups.count() - 1] = lowLionfish
        else
            groups = entry.groups
        end if
        if lionfish = false then
            visibleGroups = []
            for each group in groups
                if group.species <> "lionfish" then visibleGroups.push(group)
            end for
            groups = visibleGroups
        end if
        if groups.count() > 0 then lanes.push({ lane: entry.lane, groups: groups })
    end for
    plan.lanes = lanes
    return plan
end function

function reefDetailMinimal(name as string) as boolean
    return name = "potato" or name = "low"
end function

function reefDetailDecor(name as string, decor as object, layered = invalid as dynamic) as boolean
    if name <> "potato" and (layered = true or (layered = invalid and not reefDetailMinimal(name))) then return true
    ' Low uses the sand and coral already painted into its continuous backdrop.
    ' Isolated cut tiles and an extra sand lip put visible seams over that plate.
    return decor.id = "reefBackdrop" or (name = "potato" and decor.id = "sand_lip")
end function

function reefDetailSeaweed(name as string, stalk as object) as boolean
    if name = "potato" then return false
    if name = "low" then return stalk.id = "weedB"
    return true
end function

' In Low, pull moving layers closer together so the painted reef visibly pans
' with its inhabitants. Keep intentional zero-parallax layers fixed.
function reefDetailParallax(name as string, parallax as float) as float
    if name <> "low" or parallax <= 0 then return parallax
    return 0.6 + 0.4 * parallax
end function
