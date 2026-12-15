/**
 * Holds if `line` in `file` contains look-out keywords.
 *
 * `content` is the trimmed source text. File paths are relative to the
 * repository root. Rows come from `contrib/gen_srclines.py`, and there are
 * none by default.
 */
extensible predicate sourceLineContent(string file, int line, string content);
