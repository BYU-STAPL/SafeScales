# Review question banks

Each lesson's `review_sets.questions` value is an ordered JSON array of
questions. Each question must have a non-empty `question`, a non-empty `choices`
array, and an `answer` containing the zero-based index of the correct choice.
An optional `explanation` is also supported. The dashboard authors review
content on `modules.revision_questions` and upserts the same array into
`public.review_sets` on save. The Flutter app prefers `review_sets`, and falls
back to `modules.revision_questions` when no saved row exists.

## How a review set is selected

The bank is the pool. Every review set has exactly `kReviewSetLength` (5)
questions (`lib/models/question.dart`) and selection is deterministic; nothing
is shuffled or sampled.

The pool is read as a circular list in its stored order. Review set number `n`
(zero-based, the number of review sets the user has completed for that lesson)
starts at index `(n * 5) % pool.length` and takes the next five questions,
wrapping from the end of the pool back to the start. A student therefore sees
every question in the bank before any question repeats. For a bank that is a
multiple of five this is simply consecutive groups of five; otherwise the last
group of a cycle is topped up with questions from the start of the bank so
that it still has five.

A bank with fewer than five questions is still usable: the review set
contains every question once, in stored order. The dashboard and database
continue to require five or more questions for saved `review_sets` rows, so
this only affects banks that reach the app another way (for example the
`revision_questions` fallback).

Progress is tracked separately for each user and lesson. Only completing a
lesson review advances that user's next set; leaving a review incomplete does
not.
