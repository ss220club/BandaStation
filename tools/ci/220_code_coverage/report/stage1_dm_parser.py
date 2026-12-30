"""Stage 1 DM parser: comment/string sanitizer and linear proc header scanner."""

from __future__ import annotations

from .models import GLOBAL_TYPE_NAME, ActiveProc, ProcSpan

OPERATOR_CHARS = set('+-*/%&|^~<>=:![]"')


def is_dm_identifier(name: str) -> bool:
    return bool(name) and name.isascii() and name.isidentifier()


def is_operator_proc_name(name: str) -> bool:
    if not name.startswith("operator") or name == "operator":
        return False
    return all(ch in OPERATOR_CHARS for ch in name[len("operator"):])


def is_valid_proc_name(name: str) -> bool:
    return is_dm_identifier(name) or is_operator_proc_name(name)


def is_valid_type_path(path: str) -> bool:
    if not path.startswith("/") or len(path) < 2:
        return False
    for segment in path[1:].split("/"):
        if not is_dm_identifier(segment) or segment in ("var", "proc", "verb"):
            return False
    return True


def sanitize_dm_lines(text: str, keep_strings: bool = False) -> list[str]:
    """Strip DM comments (and string bodies unless keep_strings=True), keeping 1:1 lines."""
    sanitized: list[str] = []
    comment_depth = 0
    in_multiline_str = False

    for raw_line in text.splitlines():
        out: list[str] = []
        n = len(raw_line)
        i = 0

        while i < n:
            ch = raw_line[i]
            nxt = raw_line[i + 1] if i + 1 < n else ""

            if comment_depth > 0:
                if ch == "/" and nxt == "*":
                    comment_depth += 1
                    i += 2
                elif ch == "*" and nxt == "/":
                    comment_depth -= 1
                    if comment_depth == 0 and out:
                        out.append(" ")
                    i += 2
                else:
                    i += 1
            elif in_multiline_str:
                if ch == '"' and nxt == "}":
                    in_multiline_str = False
                    i += 2
                else:
                    i += 2 if (ch == "\\" and i + 1 < n) else 1
            elif ch == "/" and nxt == "/":
                break
            elif ch == "/" and nxt == "*":
                comment_depth = 1
                i += 2
            elif ch == "{" and nxt == '"':
                out.append('""')
                in_multiline_str = True
                i += 2
            elif ch in ('"', "'"):
                start = i
                i += 1
                while i < n and raw_line[i] != ch:
                    i += 2 if (raw_line[i] == "\\" and i + 1 < n) else 1
                if i < n:
                    i += 1
                out.append(raw_line[start:i] if keep_strings else ch * 2)
            else:
                out.append(ch)
                i += 1

        sanitized.append("".join(out))

    return sanitized


def parse_slash_proc_header(prefix: str) -> tuple[str, str] | None:
    """Parse `/proc/foo`, `/type/proc/foo`, `/type/verb/foo`, overrides, and `operator` procs."""
    if not prefix.startswith("/") or " " in prefix or "\t" in prefix:
        return None

    if prefix.startswith("/proc/"):
        tail = prefix[len("/proc/"):]
        return (GLOBAL_TYPE_NAME, "/proc/" + tail) if is_valid_proc_name(tail) else None

    for marker in ("/proc/", "/verb/"):
        if marker in prefix:
            type_path, tail = prefix.split(marker, 1)
            if is_valid_type_path(type_path) and is_valid_proc_name(tail):
                return type_path, marker[1:] + tail
            return None

    op_pos = prefix.rfind("/operator")
    if op_pos > 0:
        candidate_op = prefix[op_pos + 1:]
        if is_operator_proc_name(candidate_op) and is_valid_type_path(prefix[:op_pos]):
            return prefix[:op_pos], candidate_op

    slash_pos = prefix.rfind("/")
    if slash_pos > 0:
        type_path, proc_name = prefix[:slash_pos], prefix[slash_pos + 1:]
        if is_valid_type_path(type_path) and is_dm_identifier(proc_name):
            return type_path, proc_name
    return None


def parse_verb_macro_header(macro_name: str, args_text: str) -> tuple[str, str] | None:
    """Parse `ADMIN_VERB*` and `GAME_VERB*` proc-defining macros."""
    is_admin = macro_name == "ADMIN_VERB" or (
        macro_name.startswith("ADMIN_VERB_") and macro_name != "ADMIN_VERB_VISIBILITY"
    )
    if is_admin:
        first_arg = args_text.split(",", 1)[0].split(")", 1)[0].strip()
        if not is_dm_identifier(first_arg):
            return None
        if macro_name == "ADMIN_VERB_CUSTOM_EXIST_CHECK":
            return "/datum/admin_verb", f"{first_arg}/__avd_check_should_exist"
        return "/datum/admin_verb", first_arg

    if macro_name == "GAME_VERB" or macro_name.startswith("GAME_VERB_"):
        parts = args_text.split(",")
        first_arg = parts[0].split(")", 1)[0].strip()
        if is_valid_type_path(first_arg) and len(parts) >= 2:
            second_arg = parts[1].split(")", 1)[0].strip()
            if is_dm_identifier(second_arg):
                kind = "proc/" if "PROC" in macro_name else "verb/"
                return first_arg, kind + second_arg
            return None
        if is_dm_identifier(first_arg):
            return GLOBAL_TYPE_NAME, "/proc/" + first_arg

    return None


def parse_proc_header(sanitized_line: str) -> tuple[str, str] | None:
    paren_idx = sanitized_line.find("(")
    if paren_idx <= 0:
        return None
    prefix = sanitized_line[:paren_idx].rstrip()
    if prefix.startswith("/"):
        return parse_slash_proc_header(prefix)
    return parse_verb_macro_header(prefix, sanitized_line[paren_idx + 1:])


def finish_active_proc(spans: list[ProcSpan], active: ActiveProc | None) -> None:
    if active is not None:
        spans.append(ProcSpan(active.type_name, active.proc_name, active.start_line, active.last_line))


def parse_dm_procs(text: str) -> list[ProcSpan]:
    """Two-pass DM parser returning `[start_line, end_line]` spans for all procs/verbs."""
    spans: list[ProcSpan] = []
    active: ActiveProc | None = None
    in_preproc_cont = False

    for lineno, line in enumerate(sanitize_dm_lines(text), 1):
        stripped = line.strip()
        if not stripped:
            continue
        if in_preproc_cont:
            in_preproc_cont = stripped.endswith("\\")
            continue
        if stripped.startswith("#"):
            if stripped.startswith("#define"):
                finish_active_proc(spans, active)
                active = None
            in_preproc_cont = stripped.endswith("\\")
            continue

        is_indented = line[0] in ("\t", " ")
        paren_delta = line.count("(") - line.count(")")

        if active is not None:
            if active.paren_depth > 0 or active.line_continued or is_indented:
                active.paren_depth = max(0, active.paren_depth + paren_delta)
                active.line_continued = stripped.endswith("\\")
                active.last_line = lineno
                continue
            finish_active_proc(spans, active)
            active = None

        if not is_indented:
            header = parse_proc_header(line)
            if header is not None:
                active = ActiveProc(
                    header[0], header[1], lineno, lineno, max(0, paren_delta), stripped.endswith("\\")
                )

    finish_active_proc(spans, active)
    return spans
