/**
 * Academic progress for ONE student over a set of assignments.
 *  - completionPercent = submitted / total assignments
 *  - averagePercent    = mean of (marks / maxMarks * 100) over GRADED work only (null when nothing is graded yet)
 *  - averageMarks      = mean of raw marks over graded work
 */
const round1 = (n) => Math.round(n * 10) / 10;

function summarise(assignments, submissions, courseCodeOf = () => '') {
  const byAssignment = new Map(submissions.map((s) => [String(s.assignmentId), s]));
  const items = assignments.map((a) => {
    const s = byAssignment.get(String(a._id));
    return {
      assignmentId: String(a._id),
      courseId: String(a.courseId),
      courseCode: courseCodeOf(a.courseId),
      title: a.title,
      dueDate: a.dueDate,
      maxMarks: a.maxMarks,
      status: !s ? 'not_submitted' : s.status === 'graded' ? 'graded' : 'submitted',
      marks: s && s.status === 'graded' ? s.marks : null,
      feedback: s && s.status === 'graded' ? s.feedback || '' : '',
      submittedAt: s ? s.updatedAt : null,
    };
  });
  const total = items.length;
  const submitted = items.filter((i) => i.status !== 'not_submitted').length;
  const graded = items.filter((i) => i.status === 'graded');
  return {
    totalAssignments: total,
    submitted,
    graded: graded.length,
    completionPercent: total ? Math.round((submitted / total) * 100) : 0,
    averagePercent: graded.length ? round1(graded.reduce((t, i) => t + (i.marks / i.maxMarks) * 100, 0) / graded.length) : null,
    averageMarks: graded.length ? round1(graded.reduce((t, i) => t + i.marks, 0) / graded.length) : null,
    items,
  };
}

module.exports = { summarise };
