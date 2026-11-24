/// NFL season the sheet is tracking.
///
/// When a week ends, fill that week's scores in the schedule and set
/// [currentWeek] to the next week.
const int currentWeek = 12;

const int seasonWeeks = 18;

/// Survivor rule: a picked team that ties is out, same as a loss.
/// Flip to false to treat a tie as neither a win nor a loss.
const bool tieCountsAsLoss = true;
