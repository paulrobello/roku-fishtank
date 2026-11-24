' Low detail keeps a quiet reef: selected coral, one seaweed, and six
' individuals. Like Potato, it never allocates schools or optional extras.
function reefDetailFishPlan(cfg as object, name as string) as object
    if name = "high" then return sceneCfgDensityPlan(cfg, "normal")
    plan = sceneCfgDensityPlan(cfg, "calm")
    if name <> "potato" and name <> "low" then return plan
    cap = 1
    if name = "low" then cap = 2
    for each entry in plan.lanes
        groups = []
        for each group in entry.groups
            if groups.count() >= cap then exit for
            if group.count > 0 then groups.push({ species: group.species, count: 1 })
        end for
        entry.groups = groups
    end for
    return { lanes: plan.lanes, school: invalid, nightSchool: invalid }
end function

function reefDetailMinimal(name as string) as boolean
    return name = "potato" or name = "low"
end function

function reefDetailDecor(name as string, decor as object) as boolean
    if not reefDetailMinimal(name) then return true
    if decor.id = "reefBackdrop" or decor.id = "sand_lip" then return true
    if name = "potato" then return false
    keep = "|mid_coral_2|mid_coral_4|mid_coral_7|front_coral_a1_0|front_coral_a1_1|front_coral_a2_0|front_coral_a2_1|"
    return Instr(1, keep, "|" + decor.id + "|") > 0
end function

function reefDetailSeaweed(name as string, stalk as object) as boolean
    if name = "potato" then return false
    if name = "low" then return stalk.id = "weedB"
    return true
end function
