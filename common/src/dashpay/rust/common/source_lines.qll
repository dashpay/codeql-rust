/**
 * Holds if a `cfg` or `cfg_attr` attribute starts at `line` in `file`, and
 * `content` is its text on one line, less comments.
 *
 * File paths are relative to the repository root. Rows come from
 * `contrib/gen_srclines.py`, and there are none by default.
 */
extensible predicate sourceLineContent(string file, int line, string content);
