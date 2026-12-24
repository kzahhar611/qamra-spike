//! Which side a line of Qomra's own texts starts from.
//!
//! Windows' text layout takes a line's direction from its first letter, and ignores the isolate marks. So an Arabic sentence that
//! starts with a Latin name ("Windows هو اللي بيمسحها.") was laid out left to right: the name at its left end and the full stop
//! at its right one. A right-to-left mark before it is a first letter that says otherwise.

use std::borrow::Cow;

/// The right-to-left mark: no width, and a letter of a right-to-left script to the layout.
pub const RLM: char = '\u{200F}';

/// Whether a character has a direction, and if so whether it is right to left. Digits, marks, spaces and punctuation have none.
fn strong(c: char) -> Option<bool> {
    match c {
        RLM => Some(true),
        '\u{200E}' => Some(false),
        // the digits, the vowel signs and the punctuation of the Arabic block take the direction around them
        '\u{0600}'..='\u{0607}' | '\u{060C}' | '\u{0610}'..='\u{061A}' | '\u{064B}'..='\u{066C}' | '\u{0670}' | '\u{06D6}'..='\u{06DC}' | '\u{06F0}'..='\u{06F9}' => None,
        '\u{0590}'..='\u{08FF}' | '\u{FB1D}'..='\u{FDFF}' | '\u{FE70}'..='\u{FEFC}' => Some(true),
        c if c.is_alphabetic() => Some(false),
        _ => None,
    }
}

/// Whether the text has a letter of a right-to-left script.
pub fn has_rtl(text: &str) -> bool {
    text.chars().any(|c| strong(c) == Some(true))
}

/// One line of text that starts from the right: a text with an Arabic letter gets the mark if its first letter is a Latin one.
/// A line without any (a path, a program's name) stays as it is.
pub fn from_right(line: &str) -> Cow<'_, str> {
    if has_rtl(line) && line.chars().find_map(strong) == Some(false) { Cow::Owned(format!("{RLM}{line}")) } else { Cow::Borrowed(line) }
}

/// The line of `text` (between line breaks) that the byte `at` is in.
pub fn line_at(text: &str, at: usize) -> &str {
    let start = text[..at].rfind('\n').map_or(0, |i| i + 1);
    let end = text[at..].find('\n').map_or(text.len(), |i| at + i);
    &text[start..end]
}

/// One row of a wrapped line: `row` is a piece of `line`. The row takes the direction of the whole line, whatever letters it has.
pub fn row_from_right<'a>(line: &str, row: &'a str) -> Cow<'a, str> {
    if has_rtl(line) && row.chars().find_map(strong) != Some(true) { Cow::Owned(format!("{RLM}{row}")) } else { Cow::Borrowed(row) }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_arabic_sentence_that_starts_with_a_latin_name_starts_from_the_right() {
        for s in ["Windows هو اللي بيمسحها من الإعدادات.", "Igor Pavlov، من غير توقيع", "7-Zip برنامج ضغط", "(Claude) مش متثبت"] {
            assert_eq!(from_right(s), format!("\u{200F}{s}"));
        }
    }

    #[test]
    fn what_reads_right_already_is_left_alone() {
        for s in ["بواقي تحديثات Windows", "328 م.ب", "، من غير توقيع", "\u{200F}ChatGPT أو Claude", "«Chrome» قفله الأول", ""] {
            assert_eq!(from_right(s), s.replace("«Chrome» قفله الأول", "\u{200F}«Chrome» قفله الأول"));
        }
    }

    #[test]
    fn a_text_without_arabic_stays_left_to_right() {
        for s in ["C:\\Users\\Public\\Documents", "7-Zip 26.06 (x64)", "12/14/2026", "50%", "Microsoft® Corporation", "٣٥٠", "Ctrl + ،"] {
            assert_eq!(from_right(s), s);
            assert_eq!(row_from_right(s, s), s);
        }
    }

    #[test]
    fn every_row_takes_the_side_of_its_line() {
        let line = "نزّل البرنامج من Microsoft Store. وبعدين افتحه";
        assert_eq!(row_from_right(line, "Microsoft Store."), "\u{200F}Microsoft Store.");
        assert_eq!(row_from_right(line, "42."), "\u{200F}42.");
        assert_eq!(row_from_right(line, "وبعدين افتحه"), "وبعدين افتحه");
    }

    #[test]
    fn a_text_of_several_lines_is_judged_line_by_line() {
        let t = "المكان:\nC:\\Temp\n\nWindows شغال";
        assert_eq!(line_at(t, 0), "المكان:");
        assert_eq!(line_at(t, t.find('T').unwrap()), "C:\\Temp");
        assert_eq!(line_at(t, t.find("\n\n").unwrap() + 1), "");
        assert_eq!(line_at(t, t.len()), "Windows شغال");
        assert_eq!(line_at("", 0), "");
    }
}
