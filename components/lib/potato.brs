' Low detail keeps a quiet reef: one seaweed and six individuals over the
' continuous backdrop. Like Potato, it skips schools and optional extras.
function reefDetailFishPlan(cfg as object, name as string, school = invalid as dynamic, lionfish = invalid as dynamic, smallSchool = false as boolean, fewerFish = false as boolean) as object
    density = "calm"
    if name = "high" then density = "normal"
    plan = sceneCfgDensityPlan(cfg, density)
    if school = false or (school = invalid and reefDetailMinimal(name)) or name = "potato" then
        plan.school = invalid
        plan.nightSchool = invalid
    end if
    if smallSchool then
        if plan.school <> invalid then plan.school.count = Int((plan.school.count + 1) / 2)
        if plan.nightSchool <> invalid then plan.nightSchool.count = Int((plan.nightSchool.count + 1) / 2)
    end if
    minimal = reefDetailMinimal(name)
    if not minimal and lionfish <> false and not fewerFish then return plan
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
        if fewerFish and name <> "potato" then groups = reefDetailFewerFish(groups)
        if groups.count() > 0 then lanes.push({ lane: entry.lane, groups: groups })
    end for
    plan.lanes = lanes
    return plan
end function

' Keep half the individual fish (rounding up per lane), without empty lanes.
' Preserve an enabled lionfish and prefer species variety before adding duplicates.
function reefDetailFewerFish(groups as object) as object
    total = 0
    counts = []
    preferred = -1
    for i = 0 to groups.count() - 1
        group = groups[i]
        total += group.count
        counts.push(0)
        if group.species = "lionfish" and group.count > 0 then preferred = i
    end for
    remaining = Int((total + 1) / 2)
    if preferred >= 0 and remaining > 0 then
        counts[preferred] = 1
        remaining -= 1
    end if
    while remaining > 0
        for i = 0 to groups.count() - 1
            if counts[i] < groups[i].count then
                counts[i] += 1
                remaining -= 1
                if remaining = 0 then exit for
            end if
        end for
    end while
    fewer = []
    for i = 0 to groups.count() - 1
        if counts[i] > 0 then fewer.push({ species: groups[i].species, count: counts[i] })
    end for
    return fewer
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
' with its inhabitants. With Layered coral off the plants have no coral in front
' of their bases, so any slide against the painted backdrop reads as floating:
' compress harder, bounded by the backdrop's 313 px art margin (0.9 + 0.1 x 0.5
' pans it 304 px at full camera range). Keep intentional zero-parallax layers fixed.
function reefDetailParallax(name as string, parallax as float, layered = true as boolean) as float
    if parallax <= 0 then return parallax
    if name = "low" then return 0.6 + 0.4 * parallax
    if name <> "potato" and layered = false then return 0.9 + 0.1 * parallax
    return parallax
end function
