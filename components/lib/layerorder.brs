' All fish arrivals sit behind the anemone, without moving the anemone
' or restarting its animations. The boundary is a direct lane child.
sub reefInsertFishInLane(lane as object, fish as object)
    count = lane.getChildCount()
    for i = count - 1 to 0 step -1
        if lane.getChild(i).id = "reefAnemoneFront" then
            lane.insertChild(fish, i)
            return
        end if
    end for
    lane.appendChild(fish)
end sub
