# Test of the map-reduce mode in English: *The Crisis of Democracy*

## The document

Michel Crozier, Samuel P. Huntington, Joji Watanuki, *The Crisis of Democracy.
Report on the Governability of Democracies to the Trilateral Commission*, New York
University Press, 1975: one chapter per region (Western Europe, the United States,
Japan), a joint conclusion, then in the appendices the recommendations
("Arenas for action"), the discussion of the report by the Commission in Kyoto,
and a Canadian colloquium.

The document was converted to Markdown with datalab (about 438,000 characters).
The converted file is not versioned: to run the test again, put it here under the
name `datalab-convert-crisis_of_democracy_text.md`.

## The test

`map-reduce.sh` cuts the document into 47 slices of at most 10,700 characters,
then asks each slice, on its own, for the authors' main proposals (`QUESTION`
variable at the top of the script): measures, reforms, remedies, and
prescriptions even when stated as a need ("X is needed"), leaving out diagnoses
and proposals made by others than the authors. For each proposal, the model
chooses the point of view: that of the institution concerned ("we should…") or
an outside point of view naming who should act ("universities should…").

The result, `final_001-047.md`, puts the answers one after the other, each under
the title of its slice (`## Excerpt n`); slices with no proposal (`NONE`) are
left out.

- Model: `map-reduce-en` (gemma4:12b, `num_ctx` 12,288).
- Run time: 5 minutes for the 47 slices.
- Result: 68 proposals in 17 slices, in paragraphs of 11 to 35 words (median
  23). No answer was cut off, no retry.

The proposals are concentrated where the report recommends: the conclusion of
the chapter on Europe (slice 15), Huntington's conclusion on the United States
(26-27), the outlook for Japan (33) and the "Arenas for action" (38-40). The
other slices, which analyze the crisis, answer `NONE`. For example:

```
## Excerpt 26

### Limitation of democratic procedures
The authors propose that democratic procedures should be limited to appropriate arenas, as applying them to institutions like universities or armies can frustrate their specific purposes and effectiveness.

## Excerpt 27

### Increased self-restraint by all groups
To prevent the political system from being overloaded by demands that undermine its authority, the lack of marginality among certain groups must be replaced by greater self-restraint across all social groups.
```

## Shortcomings

- The "we should" point of view is never taken: the model names the actor
  ("Congress should", "Japan should"), or writes "the authors suggest" (5 times).
- From the middle of slice 40 on, the text is no longer the report: remarks by
  Ralf Dahrendorf, the Kyoto discussion, the Canadian colloquium. Their proposals
  are taken for the authors': a slice does not see the heading, in an earlier
  slice, that says who is speaking. Dahrendorf actually criticizes the report
  (slice 41: "Educational institutions should not be linked to economic output").
- A few false positives: the aims of the report (slice 5), or a hypothesis
  ("one could conceive of a federal European system"), depending on the run.
- With the model's temperature (0.3), the number of proposals varies from one run
  to the next, because the model groups or splits neighbouring proposals: 37 then
  44 on slices 38 to 43, for the same question. The content comes back. A
  proposal may be folded into another: "lower job expectations for college
  graduates" is in the paragraph "Educational planning and economic goals".

## What the test changed

- The map-reduce format is a `###` title followed by a paragraph: with a list and
  details of at most 15 words, the model reduced the proposals to unclear
  formulas ("democratic principles should not be extended to all institutions",
  without the universities or the armies).
- Paragraph length is not limited. If an answer is cut off by `num_predict`, the
  slice is run again with the constant `PARAGRAPH_MAX` (in words).
- map-reduce has no VARIABLES: they serve the per-item merge, and the merge
  gathered nothing (65 lines in, 65 lines out). The answers are put one after the
  other.
