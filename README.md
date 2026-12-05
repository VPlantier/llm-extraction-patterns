# LLM extraction patterns

Bash scripts that extract, from a long Markdown document, what answers a
question, using a local model served by [ollama](https://ollama.com).
The document is first split into slices, once and for all, in a working
directory. Each question is then processed over these slices by one of four modes.
French documentation: [LISEZMOI.md](LISEZMOI.md). Code comments and messages are in French.

| Mode | Directory | Principle | Output (in `work/<series>/`) |
|------|-----------|-----------|--------|
| refine | `refine/` | Each slice is read together with the previous notes, which the model rewrites. | `NNN.md` (notes after slice NNN), `fusion_<from>-<to>.md` |
| map-reduce | `map-reduce/` | Each slice is processed on its own, without feeding back earlier results, then the answers are put one after the other. | `NNN.md` (answer for slice NNN), `final_<from>-<to>.md` |
| first-last (`premier-dernier`) | `premier-dernier/` | Finds the first and last items that meet a criterion. | `NNN.md` (slices analysed), `final_<from>-<to>.md` (two lines) |
| summary (`resume`) | `resume/` | Free-text summary with no format: each slice is summarised and appended to the summary, the previous summary weighing more than the slice. | `NNN.md` (summary after slice NNN; the last one is the final summary) |

Each directory holds one script and two agent definitions (`<mode>-fr.Modelfile`,
`<mode>-en.Modelfile`). The ollama model is named after the file.

## Setup

```bash
for d in refine map-reduce premier-dernier resume; do
  for l in fr en; do ollama create "$d-$l" -f "$d/$d-$l.Modelfile"; done
done
```

Recreate a model after editing its Modelfile. You need bash, awk (gawk), ollama, curl (7.76 or later) and jq.
The scripts call the ollama API at `OLLAMA_URL` (default `http://127.0.0.1:11434`).

## Usage

### 1. Split the document: `decouper.sh`

```bash
./decouper.sh [-t size] [-m model]... document.md working_directory
```

Slices are written to `working_directory/tranches/001.md`, `002.md`...
and the slicing parameters to `working_directory/decoupage.txt`.

- Without `-t`, the size (in characters) is the largest one that suits every
  installed model, for a question of at most `QUESTION_MAX` characters. The script
  prints each model's limits.
- With `-t`, the given size is refused if it exceeds that maximum.
- `-m` (repeatable) restricts the calculation to the models you plan to use.

A working directory is never re-split: slice numbers are stable references for
every series of results. For a different slicing, create another working directory.

Slices preferably break on a `#` or `##` heading once they reach a quarter of the
size. An overlong line is split between words.

### 2. Ask a question: one series per question

```bash
refine/refine.sh [-d from] [-a to] fr|en working_directory series "question"
map-reduce/map-reduce.sh [-d from] [-a to] fr|en working_directory series "question"
premier-dernier/premier-dernier.sh [-d from] [-a to] fr|en working_directory series "criterion"
resume/resume.sh [-d from] [-a to] fr|en working_directory series "request"
```

- Results go to `working_directory/series/`, one file per slice, named after the
  slice. Several questions can thus work on the same slices, each in its own series.
- The mode, language and question are saved in `series/question.txt`: a series
  cannot be resumed with a different question.
- `-d` and `-a` restrict processing to slices `from` to `to` (default: all).
- Before starting, the script checks that every slice in the range fits the model's
  context with this question. Otherwise it stops: shorten the question, or re-split
  into another working directory.

The scripts resume where they stopped: a slice whose output file already exists
is skipped. Delete a slice's file to redo it.

At startup, the script prints the hardware readings (number of temperature sensors,
the highest one, battery state). Before each call, it stops if the battery is below
20 % and unplugged, and pauses while the temperature is at or above `TEMP_MAX`; if it
stays there longer than `PAUSE_MAX` seconds, it stops (resuming restarts from the
current slice). Temperatures are read from every Linux sensor (`/sys/class/hwmon`:
CPU, AMD or Intel GPU, SSD...; `/sys/class/thermal`) and from `nvidia-smi` when
installed.

**No reliable reading, no model call**: the script stops with a message if no
temperature sensor is found (a non-Linux system, for instance), if a sensor is
unreadable or gives an impossible value (outside 1 to 124 °C, such as the 127 °C of a
faulty sensor), if `nvidia-smi` fails, or if a battery is unreadable. A computer
without a battery is accepted.

Every call prints the generation speed (tokens/s). When a call has just loaded the
model, the script checks ollama's journal (`journalctl -u ollama`) that the model fits
entirely in GPU memory, and warns otherwise: ollama then puts some layers on the CPU,
without any error, and the model slows down. `ollama ps` is not reliable for this (it
can wrongly show "100% GPU"). Without access to the journal (ollama started by hand with
`ollama serve`), the check is skipped with a message.

### 3. Dig into a range

Once an item shows up in slice n, you can ask a more precise question over a
narrow range around n, in a new series. In refine, the starting notes are the file
just before the first slice: `000.md` without `-d`, `011.md` with `-d 12`. If it
exists, it is used as is, so you can write or fix it by hand before running the
script. Otherwise it is created empty. The starting notes are not part of the
range's merge, which only keeps what the range's slices say (see "Merging").

Taking back control between passes, rather than chaining the model's outputs
automatically, avoids piling up its hallucinations.

## Example

`exemples/debats.md` is a short (French) record of debates. A small size splits it into 4 slices:

```bash
./decouper.sh -t 300 exemples/debats.md travail-debats
refine/refine.sh fr travail-debats temperature "Quels sujets sont débattus ? Pour chaque sujet, donne la VARIABLE TEMPERATURE du débat, entre 0° (calme) et 100° (très houleux)."
premier-dernier/premier-dernier.sh fr travail-debats nourriture "un mot qui désigne une forme de nourriture ou d'aliment"
# Then, on the 13 March session only (slices 3 and 4), with starting notes
# written by hand in travail-debats/fonciere/002.md:
refine/refine.sh -d 3 -a 4 fr travail-debats fonciere "Quelles positions sont exprimées sur la contribution foncière ?"
```

Three examples on whole books, each with its script, its result and a document
describing the test (the converted book is not versioned):

| Directory | Mode | Document | Description |
|-----------|------|----------|-------------|
| `exemples/broglie/` | resume | Broglie, *Questions de religion et d'histoire* (1860) | [Broglie.md](exemples/broglie/Broglie.md) (French) |
| `exemples/archives-parlementaires/` | first-last, refine | *Archives parlementaires*, volume XIX (1790) | [Archives-parlementaires.md](exemples/archives-parlementaires/Archives-parlementaires.md) (French) |
| `exemples/crisis-of-democracy/` | map-reduce (English) | Crozier, Huntington, Watanuki, *The Crisis of Democracy* (1975) | [Crisis-of-democracy.md](exemples/crisis-of-democracy/Crisis-of-democracy.md) |

## Output format

The refine agent produces a list, one line per item, with no title.

```
* **Land tax reform** distinction between productive and unproductive land (EXCERPT: 3; TEMPERATURE: 50°)
```

The parenthesis holds the item's VARIABLES, written as `NAME: value`, separated
by `;`:
- `EXCERPT` (`EXTRAIT` in French): the number of the slice where the line was
  written or, in refine, last updated. In refine, the model always writes it. In
  first-last, the script adds it to both lines of the final result;
- then the VARIABLES the question asks for each item, each with its value in that
  slice only. Name them in CAPITALS in the question (`TEMPERATURE`): the model
  reuses the name, and capitals tell it which words structure the message.

The message sent to the model starts with a `=== CONSTANTS ===` section, one per
line (`NAME=value`): `EXCERPT=<n>`.

### map-reduce format

The map-reduce agent produces, for each item, a level-3 title followed by a
paragraph: a list pushes the model to overly brief details. There are no VARIABLES: they serve the per-item merge, which
map-reduce does not use; the model does not write the excerpt number either. An
excerpt with nothing useful gives `NONE`.

```
### Land tax reform
Speakers disagree on whether productive and unproductive land should be taxed alike.
```

Paragraph length is not limited: it follows the question. As in resume, if the
answer is cut off by `num_predict`, the slice is run again with the constant
`PARAGRAPH_MAX=<n>` (`PARAGRAPHE_MAX` in French), in words: first
`PARAGRAPHE_RELANCE` (100), then reduced by 20 % at each try, up to
`PARAGRAPHE_ESSAIS` (3) retries. To cap paragraphs, set `PARAGRAPHE_MOTS`: a
paragraph exceeding it by more than 10 % also makes the slice run again, with
`PARAGRAPH_MAX` equal to `PARAGRAPHE_MOTS` on the first try. The script keeps
the answer whose longest paragraph is the shortest.

### Notes length in refine

The model appends new items at the end of the notes. When the previous notes
exceed the limit, the script itself removes the oldest lines, at the beginning,
before handing them to the model: it brings them down to `LIGNES_GARDE` (70 %) of
the limit, which leaves room for the excerpt's new items, however many. The merge keeps them, since they are in the
previous versions. A removed debate that comes back later gets a new line; the
merge joins it to the old one if the bold main idea is identical.

Removing lines is not left to the model: it copies faithfully, but does not remove
the lines it is asked to remove.

The limit is computed from the previous notes: average cost of a line in tokens
(characters / `CAR_PAR_TOKEN` / lines), and available room
`LIGNES_PART` × `num_predict` (80 %).

## Merging: `fusion.sh`

```bash
./fusion.sh [-o output.md] [-e name] (directory | file1.md file2.md ...)
```

The script reads the files in order and ignores titles and free text.
It assumes the model does not get the number wrong: in a file `NNN.md`, it only
keeps lines whose `EXCERPT` is NNN; a line without `EXCERPT` counts as NNN.
`-e` gives the name of that variable (`EXTRAIT` by default,
`EXCERPT` in English). In refine, the others are lines copied from an
earlier slice; a line with another number is a mistake, ignored as well. The number
of ignored lines is printed. A file whose name is not a number is read whole.

An item is identified by its bold main idea. Its distinct details are joined
with " / ", and its VARIABLES are gathered in file order: `EXCERPT` as ranges of
numbers, the others as a series of values.

```
003.md: * **Land tax** detail (EXCERPT: 3; TEMPERATURE: 20°)
004.md: * **Land tax** detail (EXCERPT: 3; TEMPERATURE: 20°)   ignored
005.md: * **Land tax** detail (EXCERPT: 5; TEMPERATURE: 50°)
merge:  * **Land tax** detail (EXCERPT: 1-3, 5; TEMPERATURE: 10°, 10°, 20°, 50°)
```

Whitespace and the `*`/`-` bullet are normalized. The result has no title:
title lines (`#`) are ignored.

- In refine, it runs automatically over the notes of the range's slices (`fusion_<from>-<to>.md`). This recovers lines the model removed or changed along the way.
- map-reduce does not use it: each slice is processed on its own, so two slices
  almost never give the same item, and grouping has nothing to gather. The *reduce*
  step (`final_<from>-<to>.md`) puts the answers one after the other, in slice
  order, each under a `## Excerpt n` title; `NONE` answers are left out.

## Context size guarantee

ollama silently truncates a prompt longer than `num_ctx`, so the slice size is
bounded, for each model:

```
max_chars = (num_ctx − k × num_predict − system − fixed text − MARGE_TOKENS) × CAR_PAR_TOKEN
```

- `num_ctx`, `num_predict` and the system prompt are read from the model (`ollama show`).
- The fixed text is the prompt built by `prompt_complet` (`lib/commun.sh`) without excerpt or notes, using 5-digit dummy constants: the leading `=== CONSTANTS ===` section (`EXCERPT=<n>`, slice number, 43 for `043.md`), section headers, question and instruction. When splitting, the question is not known yet: `QUESTION_MAX` characters are counted for it, plus 500 for the rest.
- `k = 1` reserves room for the answer. In refine, `k = 2`: the notes read back are a previous answer, so they are bounded by `num_predict`.
- `CAR_PAR_TOKEN` defaults to 2.5, a conservative ratio (about 4.3 chars/token measured on French text with gemma4).

This is why every Modelfile must set `num_predict`.

This hard limit prevents truncation, but not quality loss: a small model starts
missing items and making things up well before its window is full. A second cap
therefore limits the excerpt to a share of the context:

```
max_chars_target = CIBLE_CTX × num_ctx × CAR_PAR_TOKEN
```

A model's limit is the smaller of the two values. `decouper.sh` takes the smallest
limit among the selected models. With the default settings, `CIBLE_CTX` is the
binding one (about 10,700 characters).

This calculation is redone with the actual question whenever a mode starts: if a
slice in the range exceeds it, the script stops before any call.

It is an estimate. After each call, the script therefore reads the
ollama API response and **stops without saving anything** for the slice if:

- ollama rejects the request because it exceeds the context (the request sets
  `truncate: false` and `shift: false`; without them, ollama silently cuts a prompt that
  is too long down to half of `num_ctx`, or forgets the start of the context while writing);
- the answer was cut off by `num_predict` (`done_reason` = `length`); map-reduce
  then runs the slice again with shorter paragraphs (see "map-reduce format");
- the actual prompt (`prompt_eval_count`) + `num_predict` exceeds `num_ctx`: the estimate
  was wrong;
- the chars/token ratio exceeds `RATIO_MAX`: the model read far fewer tokens than the
  text contains, so the prompt was truncated (fallback check).

The message says which setting to change. Since nothing was saved, resuming
redoes that slice. Prompt and answer token counts are printed for every call,
along with the prompt's actual chars/token ratio. If that ratio is below
`CAR_PAR_TOKEN`, a warning suggests lowering `CAR_PAR_TOKEN`: the estimate is not
conservative for this document (numbers, tables, URLs, code...).

## Settings (environment variables)

| Variable | Default | Purpose |
|----------|---------|---------|
| `QUESTION_MAX` | 500 | expected max question length, in characters (slicing) |
| `CAR_PAR_TOKEN` | 2.5 | conservative chars/token ratio |
| `MARGE_TOKENS` | 256 | room for the chat template |
| `RATIO_MAX` | 8 | chars/token ratio above which the answer is rejected (truncated prompt) |
| `CIBLE_CTX` | 0.35 | max share of `num_ctx` taken by the excerpt (between 0 and 1) |
| `LIGNES_PART` | 0.8 | refine: share of `num_predict` the notes may take |
| `LIGNES_GARDE` | 0.7 | refine: beyond the limit, share of the limit the notes are brought down to |
| `TEMP_MAX` | 90 | temperature (°C) that triggers a pause |
| `PAUSE_MAX` | 600 | max length (s) of a temperature pause before stopping |
| `OLLAMA_URL` | `http://127.0.0.1:11434` | ollama server address |
| `DEBUG_DOSSIER` | (empty) | when set, every call saves its request (`.requete.json`, replayable with `curl`), the readable prompt (`.prompt.txt`) and ollama's raw response (`.reponse.json`) there |

## First-last: how it works

The model lists, in order, every item of the slice that meets the criterion, and
the script keeps the first (or last) one of that list.
For the first item, the range is scanned from the start until a slice contains an item.
For the last item, the scan starts from the end and never goes before the first item's slice.
Only the slices needed are analysed. A very dense slice (a dictionary, for example)
may hit the `num_predict` limit: the script then stops, and you should re-split with a smaller size.

## Summary: how it works

The prompt holds no answer format: the request is enough ("Summarise this text
in the author's style."), the rest is in the Modelfile.

The model never copies anything: it summarises a text in a given number of words
well, but copies unchanged a text it is asked to rewrite shorter. Its only task is therefore to summarise a text in `WORDS` words, and the
script does the rest:

- at each slice, the model summarises the slice, with the previous summary as
  context (without repeating it); the script appends its answer, separated by a
  space: the summary stays a single paragraph;
- weights: at slice n, the previous summary covers n−1 slices and counts n−1
  times more than the slice (equal weight at slice 2, double at slice 3...). The
  slice is therefore summarised in (previous summary words) / (n−1) words;
- when the summary would exceed `RESUME_MOTS` words, a prior call condenses it,
  passed as an excerpt to summarise, into `RESUME_REDUIT` × `RESUME_MOTS` words. If
  the result exceeds the target by more than 10 %, condensing is run again on the
  text obtained with a 20 % lower target, up to `CONDENSER_ESSAIS` times;
- a slice that adds nothing (title page, table): the model replies `NOTHING` and
  the summary is left unchanged.

| Variable | Default | Purpose |
|----------|---------|---------|
| `RESUME_MOTS` | 600 | max summary length, in words |
| `RESUME_REDUIT` | 0.7 | share of `RESUME_MOTS` after condensing |
| `RESUME_TRANCHE` | 150 | length of the first slice's summary |
| `MOTS_TRANCHE_MIN` | 20 | min length of a slice's summary |
| `CONDENSER_ESSAIS` | 3 | max attempts at condensing |

## Layout

```
decouper.sh          splits a document into a working directory
fusion.sh            merges each item's VARIABLES (refine)
lib/commun.sh        slicing, series, context budget, battery, temperature, ollama call
refine/              refine.sh, refine-fr.Modelfile, refine-en.Modelfile
map-reduce/          map-reduce.sh, map-reduce-fr.Modelfile, map-reduce-en.Modelfile
premier-dernier/     premier-dernier.sh, premier-dernier-fr.Modelfile, premier-dernier-en.Modelfile
resume/              resume.sh, resume-fr.Modelfile, resume-en.Modelfile
exemples/            test documents; broglie/, archives-parlementaires/,
                     crisis-of-democracy/: examples on whole books
```

Working directory:

```
work/
  decoupage.txt      document, size, selected models, number of slices
  tranches/          001.md, 002.md...
  <series>/          question.txt, 000.md (refine: starting notes), 001.md..., final_ or fusion_<from>-<to>.md
```
