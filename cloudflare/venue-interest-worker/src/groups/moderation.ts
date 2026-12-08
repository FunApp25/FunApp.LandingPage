import {
  DataSet,
  RegExpMatcher,
  englishDataset,
  englishRecommendedTransformers,
  pattern,
} from 'obscenity';

/**
 * Server-side screening of submitted group names.
 *
 * - `reject`: a high-confidence prohibited term (slur or strong profanity). The
 *   registration is refused and nothing is stored.
 * - `review`: ambiguous (milder profanity, contact details, no letters). The
 *   group is created, its referral code works, and the name stays unpublished
 *   until an operator approves it.
 * - `clear`: nothing found. The name is still unpublished until an operator
 *   approves it; screening never publishes a name.
 *
 * Detection runs on a folded copy; the submitted text is stored unchanged.
 * This is a lexical screen, not semantic moderation: it misses unlisted
 * languages, coded phrases, and context. It is the boundary a future Azure AI
 * Content Safety call would slot into (see SPECIFICATIONS.md).
 *
 * Dependencies and attribution:
 * - `obscenity` (MIT) provides matching, leetspeak/confusable/repeat handling
 *   and its English dataset (derived from `cuss`, MIT, (c) 2016 Titus Wormer).
 * - The multilingual terms below are a small hand-picked subset (not a copy of
 *   any list), each verified present in the fr/es/de/it/pt/nl lists of
 *   "List of Dirty, Naughty, Obscene, and Otherwise Bad Words" (LDNOOBW),
 *   (c) 2012-2020 Shutterstock, Inc., licensed CC BY 4.0
 *   (https://creativecommons.org/licenses/by/4.0/,
 *   https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words).
 *   Changes: selection, accent folding, and a reject/review split.
 */
export type NameVerdict = 'clear' | 'review' | 'reject';

interface TermMetadata {
  originalWord: string;
}

// Slurs and strong profanity only. Every other dataset hit (including words
// that are legitimate in names, such as "sex" or "rape" in welfare societies)
// is a review, not a rejection.
const englishRejectTerms = [
  'abeed',
  'africoon',
  'arabush',
  'blowjob',
  'boonga',
  'chingchong',
  'chink',
  'cunt',
  'fag',
  'fuck',
  'gangbang',
  'kike',
  'nigger',
  'retard',
  'spastic',
  'tranny',
  'twat',
];

// Folded (accent-free) spellings; see the LDNOOBW note above.
const multilingualRejectTerms = [
  'arschloch',
  'caralho',
  'cazzo',
  'connard',
  'encule',
  'fotze',
  'hurensohn',
  'klootzak',
  'maricon',
  'pendejo',
  'puta',
  'putain',
  'puttana',
  'salope',
  'schlampe',
  'stronzo',
  'vaffanculo',
  'wichser',
];

const multilingualReviewTerms = [
  'cabron',
  'hoer',
  'merde',
  'mierda',
  'pute',
  'scheisse',
  'troia',
];

const rejectTerms = new Set([...englishRejectTerms, ...multilingualRejectTerms]);

// Real places and surnames the English dataset trips over.
const whitelistedTerms = ['penistone', 'fagan', 'fagin'];

let cached: { matcher: RegExpMatcher; dataset: DataSet<TermMetadata> } | null =
  null;

function getMatcher(): { matcher: RegExpMatcher; dataset: DataSet<TermMetadata> } {
  if (cached === null) {
    const dataset = new DataSet<TermMetadata>().addAll(
      englishDataset as DataSet<TermMetadata>,
    );
    for (const word of [...multilingualRejectTerms, ...multilingualReviewTerms]) {
      // The matcher collapses repeated letters except b, e, o, l, s and g (the
      // English preset), so the pattern must be collapsed the same way.
      const collapsed = word.replace(/([^beolsg])\1+/g, '$1');
      dataset.addPhrase((phrase) =>
        phrase
          .setMetadata({ originalWord: word })
          .addPattern(pattern`|${collapsed}[s]|`),
      );
    }
    for (const term of whitelistedTerms) {
      dataset.addPhrase((phrase) => phrase.addWhitelistedTerm(term));
    }
    cached = {
      dataset,
      matcher: new RegExpMatcher({
        ...dataset.build(),
        ...englishRecommendedTransformers,
      }),
    };
  }
  return cached;
}

/** Folds case, compatibility forms, accents, `ß` and invisible characters. */
export function foldName(name: string): string {
  return name
    .normalize('NFKD')
    .replace(/[\p{M}\p{Cf}]/gu, '')
    .replace(/ß/g, 'ss')
    .toLowerCase();
}

// "f u c k" and "f.u.c.k": runs of single characters, joined for matching.
const spacedLetters =
  /(?<![\p{L}\p{N}])[\p{L}\p{N}](?:[^\p{L}\p{N}]{1,2}[\p{L}\p{N}])+(?![\p{L}\p{N}])/gu;

export function moderateGroupName(name: string): NameVerdict {
  const folded = foldName(name);
  const joined = (folded.match(spacedLetters) ?? []).map((run) =>
    run.replace(/[^\p{L}\p{N}]/gu, ''),
  );
  const candidate = [folded, ...joined].join('\n');
  const { matcher, dataset } = getMatcher();
  const words = matcher
    .getAllMatches(candidate)
    .map(
      (match) =>
        dataset.getPayloadWithPhraseMetadata(match).phraseMetadata
          ?.originalWord ?? '',
    );

  if (words.some((word) => rejectTerms.has(word))) {
    return 'reject';
  } else if (
    words.length > 0 ||
    !/[\p{L}\p{N}]/u.test(folded) ||
    /https?:|www\.|@|\.(com|net|org|co|uk|io)\b/.test(folded) ||
    /\d{7,}/.test(folded.replace(/[\s().-]/g, ''))
  ) {
    return 'review';
  } else {
    return 'clear';
  }
}
