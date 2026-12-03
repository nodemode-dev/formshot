use crate::error::{OcioError, Result};

/// A YAML node: its value, its tag (`!<ColorSpace>` gives `ColorSpace`) and the line it starts on.
#[derive(Clone, Debug, PartialEq)]
pub struct Node {
    pub value: Value,
    pub tag: Option<String>,
    pub line: usize,
}

/// The value of a YAML node. Scalars keep their text; `quoted` scalars are never null.
#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    Null,
    Scalar { text: String, quoted: bool },
    Seq(Vec<Node>),
    Map(Vec<(String, Node)>),
}

impl Node {
    fn new(value: Value, line: usize) -> Self {
        Self { value, tag: None, line }
    }

    pub fn is_null(&self) -> bool {
        matches!(self.value, Value::Null)
    }

    /// The text of a scalar; null is the empty string.
    pub fn as_str(&self) -> Option<&str> {
        match &self.value {
            Value::Scalar { text, .. } => Some(text),
            Value::Null => Some(""),
            _ => None,
        }
    }

    pub fn as_seq(&self) -> Option<&[Node]> {
        match &self.value {
            Value::Seq(v) => Some(v),
            Value::Null => Some(&[]),
            _ => None,
        }
    }

    pub fn as_map(&self) -> Option<&[(String, Node)]> {
        match &self.value {
            Value::Map(v) => Some(v),
            Value::Null => Some(&[]),
            _ => None,
        }
    }

    pub fn get(&self, key: &str) -> Option<&Node> {
        match &self.value {
            Value::Map(v) => v.iter().rev().find(|(k, _)| k == key).map(|(_, n)| n),
            _ => None,
        }
    }

    pub fn as_f64(&self) -> Option<f64> {
        let s = self.as_str()?.trim();
        parse_number(s)
    }

    pub fn as_bool(&self) -> Option<bool> {
        match self.as_str()?.trim() {
            "true" | "True" | "TRUE" | "yes" | "Yes" | "on" => Some(true),
            "false" | "False" | "FALSE" | "no" | "No" | "off" => Some(false),
            _ => None,
        }
    }
}

/// Parses a YAML number, including `.inf`, `-.inf` and `.nan`.
pub fn parse_number(s: &str) -> Option<f64> {
    match s {
        ".inf" | ".Inf" | ".INF" | "+.inf" => Some(f64::INFINITY),
        "-.inf" | "-.Inf" | "-.INF" => Some(f64::NEG_INFINITY),
        ".nan" | ".NaN" | ".NAN" => Some(f64::NAN),
        _ => s.parse::<f64>().ok(),
    }
}

#[derive(Clone, Debug)]
struct Line {
    no: usize,
    indent: usize,
    text: String,
}

impl Line {
    fn is_blank(&self) -> bool {
        let t = self.text.trim_start();
        t.is_empty() || t.starts_with('#')
    }
}

/// Parses one YAML document of the subset OpenColorIO configurations use.
pub fn parse(src: &str) -> Result<Node> {
    let mut lines = Vec::new();
    for (i, raw) in src.lines().enumerate() {
        let raw = raw.strip_suffix('\r').unwrap_or(raw);
        let indent = raw.len() - raw.trim_start_matches(' ').len();
        let text = &raw[indent..];
        if text.starts_with('\t') && !text.trim().is_empty() && !text.trim_start().starts_with('#') {
            return Err(OcioError::Yaml { line: i + 1, message: "tab used for indentation".into() });
        }
        lines.push(Line { no: i + 1, indent, text: text.to_string() });
    }
    let mut p = Parser { lines, pos: 0 };
    p.skip_directives();
    let root = p.node(0, 0)?;
    p.skip_blank();
    if let Some(l) = p.lines.get(p.pos) {
        let t = l.text.trim();
        if t != "..." && t != "---" {
            return Err(OcioError::Yaml { line: l.no, message: format!("unexpected content {:?}", short(t)) });
        }
    }
    Ok(root)
}

fn short(s: &str) -> String {
    s.chars().take(40).collect()
}

struct Parser {
    lines: Vec<Line>,
    pos: usize,
}

impl Parser {
    fn err<T>(&self, line: usize, message: impl Into<String>) -> Result<T> {
        Err(OcioError::Yaml { line, message: message.into() })
    }

    fn skip_directives(&mut self) {
        loop {
            self.skip_blank();
            match self.lines.get(self.pos) {
                Some(l) if l.indent == 0 && (l.text.starts_with('%') || l.text.trim_end() == "---") => self.pos += 1,
                _ => break,
            }
        }
    }

    fn skip_blank(&mut self) {
        while self.pos < self.lines.len() && self.lines[self.pos].is_blank() {
            self.pos += 1;
        }
    }

    fn peek(&mut self) -> Option<&Line> {
        self.skip_blank();
        self.lines.get(self.pos)
    }

    fn last_line(&self) -> usize {
        self.lines.get(self.pos).map(|l| l.no).unwrap_or_else(|| self.lines.last().map(|l| l.no).unwrap_or(1))
    }

    fn node(&mut self, min_indent: usize, owner: usize) -> Result<Node> {
        let Some(l) = self.peek() else {
            return Ok(Node::new(Value::Null, self.last_line()));
        };
        if l.indent < min_indent {
            let no = l.no;
            return Ok(Node::new(Value::Null, no));
        }
        let (indent, no) = (l.indent, l.no);
        if is_seq_item(&l.text) {
            return self.seq(indent);
        }
        if split_key(&l.text).is_some() {
            return self.map(indent);
        }
        let text = l.text.clone();
        self.pos += 1;
        self.inline(&text, owner.min(indent), no)
    }

    fn seq(&mut self, indent: usize) -> Result<Node> {
        let start = self.lines[self.pos].no;
        let mut items = Vec::new();
        loop {
            let Some(l) = self.peek() else { break };
            if l.indent != indent || !is_seq_item(&l.text) {
                if l.indent > indent {
                    let no = l.no;
                    return self.err(no, "unexpected indentation in a sequence");
                }
                break;
            }
            let no = l.no;
            let rest_full = l.text[1..].to_string();
            let rest = rest_full.trim_start();
            let col = indent + 1 + (rest_full.len() - rest.len());
            if rest.is_empty() || rest.starts_with('#') {
                self.pos += 1;
                items.push(self.node(indent + 1, indent)?);
            } else if is_seq_item(rest) || split_key(rest).is_some() {
                self.lines[self.pos] = Line { no, indent: col, text: rest.to_string() };
                items.push(self.node(col, indent)?);
            } else {
                let rest = rest.to_string();
                self.pos += 1;
                items.push(self.inline(&rest, indent, no)?);
            }
        }
        Ok(Node::new(Value::Seq(items), start))
    }

    fn map(&mut self, indent: usize) -> Result<Node> {
        let start = self.lines[self.pos].no;
        let mut entries: Vec<(String, Node)> = Vec::new();
        loop {
            let Some(l) = self.peek() else { break };
            if l.indent != indent {
                if l.indent > indent {
                    let no = l.no;
                    return self.err(no, "unexpected indentation in a mapping");
                }
                break;
            }
            if is_seq_item(&l.text) {
                break;
            }
            let no = l.no;
            let Some((key, rest)) = split_key(&l.text) else {
                let t = l.text.clone();
                return self.err(no, format!("expected a `key: value` line, found {:?}", short(&t)));
            };
            let key = unquote_key(&key).map_err(|m| OcioError::Yaml { line: no, message: m })?;
            let rest = strip_comment(&rest).trim().to_string();
            self.pos += 1;
            let value = if rest.is_empty() {
                match self.peek() {
                    Some(n) if n.indent > indent => self.node(indent + 1, indent)?,
                    Some(n) if n.indent == indent && is_seq_item(&n.text) => self.seq(indent)?,
                    _ => Node::new(Value::Null, no),
                }
            } else {
                self.inline(&rest, indent, no)?
            };
            if let Some(slot) = entries.iter_mut().find(|(k, _)| *k == key) {
                slot.1 = value;
            } else {
                entries.push((key, value));
            }
        }
        Ok(Node::new(Value::Map(entries), start))
    }

    fn inline(&mut self, text: &str, owner: usize, no: usize) -> Result<Node> {
        let text = strip_comment(text);
        let text = text.trim();
        if let Some(after) = text.strip_prefix('!') {
            let (tag, rest) = split_tag(after);
            let rest = rest.trim();
            let mut node = if rest.is_empty() {
                match self.peek() {
                    Some(n) if n.indent > owner => self.node(owner + 1, owner)?,
                    _ => Node::new(Value::Null, no),
                }
            } else {
                self.inline(rest, owner, no)?
            };
            node.tag = Some(tag);
            node.line = no;
            return Ok(node);
        }
        if text.starts_with('&') || text.starts_with('*') {
            return self.err(no, "anchors and aliases are not supported");
        }
        if text.starts_with('|') || text.starts_with('>') {
            return self.block_scalar(text, owner, no);
        }
        if text.starts_with('[') || text.starts_with('{') {
            let mut joined = text.to_string();
            while !balanced(&joined) {
                if self.pos >= self.lines.len() {
                    return self.err(no, "unterminated flow collection");
                }
                let l = &self.lines[self.pos];
                joined.push(' ');
                joined.push_str(strip_comment(&l.text).trim());
                self.pos += 1;
            }
            let mut f = Flow { s: joined.chars().collect(), i: 0, line: no };
            let node = f.value()?;
            f.ws();
            if f.i < f.s.len() {
                return self.err(no, "unexpected text after a flow collection");
            }
            return Ok(node);
        }
        if text.starts_with('"') || text.starts_with('\'') {
            let mut joined = text.to_string();
            while quote_end(&joined).is_none() {
                if self.pos >= self.lines.len() {
                    return self.err(no, "unterminated quoted scalar");
                }
                let l = &self.lines[self.pos];
                if l.text.trim().is_empty() {
                    joined.push('\n');
                } else {
                    joined.push(' ');
                    joined.push_str(l.text.trim());
                }
                self.pos += 1;
            }
            let end = quote_end(&joined).unwrap_or(joined.len());
            if !strip_comment(&joined[end..]).trim().is_empty() {
                return self.err(no, "unexpected text after a quoted scalar");
            }
            let s = unquote(&joined[..end]).map_err(|m| OcioError::Yaml { line: no, message: m })?;
            return Ok(Node::new(Value::Scalar { text: s, quoted: true }, no));
        }
        let mut s = text.to_string();
        loop {
            let Some(l) = self.peek() else { break };
            if l.indent <= owner || is_seq_item(&l.text) || split_key(&l.text).is_some() {
                break;
            }
            let t = strip_comment(&l.text).trim().to_string();
            self.pos += 1;
            s.push(' ');
            s.push_str(&t);
        }
        Ok(plain(s, no))
    }

    fn block_scalar(&mut self, header: &str, owner: usize, no: usize) -> Result<Node> {
        let folded = header.starts_with('>');
        let mut chomp = 'c';
        let mut explicit = None;
        for ch in header[1..].trim().chars() {
            match ch {
                '-' | '+' => chomp = ch,
                '1'..='9' => explicit = Some(ch as usize - '0' as usize),
                _ => return self.err(no, format!("bad block scalar header {header:?}")),
            }
        }
        let mut content_indent = explicit.map(|e| owner + e);
        let mut out: Vec<String> = Vec::new();
        while self.pos < self.lines.len() {
            let l = &self.lines[self.pos];
            if l.text.trim().is_empty() {
                out.push(String::new());
                self.pos += 1;
                continue;
            }
            let ci = *content_indent.get_or_insert(l.indent);
            if l.indent < ci || l.indent <= owner {
                break;
            }
            out.push(format!("{}{}", " ".repeat(l.indent - ci), l.text.trim_end()));
            self.pos += 1;
        }
        let mut trailing = 0;
        while out.last().is_some_and(|s| s.is_empty()) {
            out.pop();
            trailing += 1;
        }
        let mut s = if folded {
            let mut acc = String::new();
            let mut prev_text = false;
            for line in &out {
                if line.is_empty() {
                    acc.push('\n');
                    prev_text = false;
                } else {
                    if prev_text {
                        acc.push(if line.starts_with(' ') { '\n' } else { ' ' });
                    }
                    acc.push_str(line);
                    prev_text = true;
                }
            }
            acc
        } else {
            out.join("\n")
        };
        match chomp {
            '-' => {}
            '+' => {
                if !out.is_empty() {
                    s.push('\n');
                }
                s.push_str(&"\n".repeat(trailing));
            }
            _ => {
                if !out.is_empty() {
                    s.push('\n');
                }
            }
        }
        Ok(Node::new(Value::Scalar { text: s, quoted: true }, no))
    }
}

fn plain(s: String, line: usize) -> Node {
    let t = s.trim();
    if t.is_empty() || t == "~" || t == "null" || t == "Null" || t == "NULL" {
        Node::new(Value::Null, line)
    } else {
        Node::new(Value::Scalar { text: t.to_string(), quoted: false }, line)
    }
}

fn is_seq_item(text: &str) -> bool {
    text == "-" || text.starts_with("- ") || text.starts_with("-\t")
}

fn split_tag(after_bang: &str) -> (String, &str) {
    if let Some(inner) = after_bang.strip_prefix('<') {
        if let Some(end) = inner.find('>') {
            return (inner[..end].to_string(), &inner[end + 1..]);
        }
    }
    let end = after_bang.find(|c: char| c.is_whitespace() || c == '{' || c == '[').unwrap_or(after_bang.len());
    let tag = after_bang[..end].trim_start_matches('!').to_string();
    (tag, &after_bang[end..])
}

fn split_key(text: &str) -> Option<(String, String)> {
    let t = text;
    if t.starts_with('"') || t.starts_with('\'') {
        let end = quote_end(t)?;
        let after = t[end..].trim_start();
        let rest = after.strip_prefix(':')?;
        if !rest.is_empty() && !rest.starts_with(' ') && !rest.starts_with('\t') {
            return None;
        }
        return Some((t[..end].to_string(), rest.to_string()));
    }
    if t.starts_with(['[', '{', '!', '&', '*', '|', '>', '#', '%', '@', '`']) || is_seq_item(t) {
        return None;
    }
    let b = t.as_bytes();
    let mut i = 0;
    while i < b.len() {
        match b[i] {
            b'#' if i > 0 && (b[i - 1] == b' ' || b[i - 1] == b'\t') => return None,
            b':' if i + 1 == b.len() || b[i + 1] == b' ' || b[i + 1] == b'\t' => {
                let key = t[..i].trim_end();
                if key.is_empty() {
                    return None;
                }
                return Some((key.to_string(), t[i + 1..].to_string()));
            }
            _ => {}
        }
        i += 1;
    }
    None
}

fn unquote_key(k: &str) -> core::result::Result<String, String> {
    if k.starts_with('"') || k.starts_with('\'') {
        unquote(k)
    } else {
        Ok(k.to_string())
    }
}

fn quote_end(s: &str) -> Option<usize> {
    let b = s.as_bytes();
    let q = *b.first()?;
    let mut i = 1;
    while i < b.len() {
        if q == b'"' && b[i] == b'\\' {
            i += 2;
            continue;
        }
        if b[i] == q {
            if q == b'\'' && i + 1 < b.len() && b[i + 1] == b'\'' {
                i += 2;
                continue;
            }
            return Some(i + 1);
        }
        i += 1;
    }
    None
}

fn unquote(s: &str) -> core::result::Result<String, String> {
    let q = s.chars().next().ok_or("empty quoted scalar")?;
    let inner = &s[1..s.len() - 1];
    if q == '\'' {
        return Ok(inner.replace("''", "'"));
    }
    let mut out = String::new();
    let mut it = inner.chars();
    while let Some(c) = it.next() {
        if c != '\\' {
            out.push(c);
            continue;
        }
        let e = it.next().ok_or("dangling escape")?;
        let hex = |it: &mut core::str::Chars, n: usize| -> core::result::Result<char, String> {
            let h: String = it.take(n).collect();
            u32::from_str_radix(&h, 16).ok().and_then(char::from_u32).ok_or(format!("bad escape \\{e}{h}"))
        };
        match e {
            'n' => out.push('\n'),
            't' | '\t' => out.push('\t'),
            'r' => out.push('\r'),
            '0' => out.push('\0'),
            'a' => out.push('\u{7}'),
            'b' => out.push('\u{8}'),
            'e' => out.push('\u{1b}'),
            'f' => out.push('\u{c}'),
            'v' => out.push('\u{b}'),
            ' ' => out.push(' '),
            '"' => out.push('"'),
            '/' => out.push('/'),
            '\\' => out.push('\\'),
            'N' => out.push('\u{85}'),
            '_' => out.push('\u{a0}'),
            'x' => out.push(hex(&mut it, 2)?),
            'u' => out.push(hex(&mut it, 4)?),
            'U' => out.push(hex(&mut it, 8)?),
            other => return Err(format!("unknown escape \\{other}")),
        }
    }
    Ok(out)
}

fn strip_comment(s: &str) -> String {
    let b = s.as_bytes();
    let mut i = 0;
    let mut quote = 0u8;
    while i < b.len() {
        let c = b[i];
        if quote != 0 {
            if quote == b'"' && c == b'\\' {
                i += 2;
                continue;
            }
            if c == quote {
                quote = 0;
            }
        } else if (c == b'"' || c == b'\'') && (i == 0 || b" \t[{,:".contains(&b[i - 1])) {
            quote = c;
        } else if c == b'#' && (i == 0 || b[i - 1] == b' ' || b[i - 1] == b'\t') {
            return s[..i].to_string();
        }
        i += 1;
    }
    s.to_string()
}

fn balanced(s: &str) -> bool {
    let mut depth = 0i32;
    let mut quote = 0u8;
    let b = s.as_bytes();
    let mut i = 0;
    while i < b.len() {
        let c = b[i];
        if quote != 0 {
            if quote == b'"' && c == b'\\' {
                i += 2;
                continue;
            }
            if c == quote {
                quote = 0;
            }
        } else {
            match c {
                b'"' | b'\'' if i == 0 || b" \t[{,:".contains(&b[i - 1]) => quote = c,
                b'[' | b'{' => depth += 1,
                b']' | b'}' => depth -= 1,
                _ => {}
            }
        }
        i += 1;
    }
    depth <= 0 && quote == 0
}

struct Flow {
    s: Vec<char>,
    i: usize,
    line: usize,
}

impl Flow {
    fn err<T>(&self, message: impl Into<String>) -> Result<T> {
        Err(OcioError::Yaml { line: self.line, message: message.into() })
    }

    fn ws(&mut self) {
        while self.i < self.s.len() && self.s[self.i].is_whitespace() {
            self.i += 1;
        }
    }

    fn peek(&self) -> Option<char> {
        self.s.get(self.i).copied()
    }

    fn value(&mut self) -> Result<Node> {
        self.ws();
        let mut tag = None;
        if self.peek() == Some('!') {
            self.i += 1;
            let rest: String = self.s[self.i..].iter().collect();
            let (t, after) = split_tag(&rest);
            self.i = self.s.len() - after.chars().count();
            tag = Some(t);
            self.ws();
        }
        let mut node = match self.peek() {
            Some('[') => self.seq()?,
            Some('{') => self.map()?,
            Some('"') | Some('\'') => {
                let rest: String = self.s[self.i..].iter().collect();
                let Some(end) = quote_end(&rest) else { return self.err("unterminated quoted scalar") };
                let text = unquote(&rest[..end]).map_err(|m| OcioError::Yaml { line: self.line, message: m })?;
                self.i += rest[..end].chars().count();
                Node::new(Value::Scalar { text, quoted: true }, self.line)
            }
            Some('&') | Some('*') => return self.err("anchors and aliases are not supported"),
            _ => {
                let start = self.i;
                while let Some(c) = self.peek() {
                    if matches!(c, ',' | ']' | '}' | '[' | '{') {
                        break;
                    }
                    if c == ':' {
                        let next = self.s.get(self.i + 1).copied();
                        if next.is_none_or(|n| n.is_whitespace() || matches!(n, ',' | ']' | '}')) {
                            break;
                        }
                    }
                    self.i += 1;
                }
                let text: String = self.s[start..self.i].iter().collect();
                plain(text, self.line)
            }
        };
        if tag.is_some() {
            node.tag = tag;
        }
        Ok(node)
    }

    fn seq(&mut self) -> Result<Node> {
        self.i += 1;
        let mut items = Vec::new();
        loop {
            self.ws();
            match self.peek() {
                None => return self.err("unterminated flow sequence"),
                Some(']') => {
                    self.i += 1;
                    break;
                }
                _ => {}
            }
            items.push(self.value()?);
            self.ws();
            match self.peek() {
                Some(',') => self.i += 1,
                Some(']') => {}
                Some(c) => return self.err(format!("expected `,` or `]` in a flow sequence, found {c:?}")),
                None => return self.err("unterminated flow sequence"),
            }
        }
        Ok(Node::new(Value::Seq(items), self.line))
    }

    fn map(&mut self) -> Result<Node> {
        self.i += 1;
        let mut entries: Vec<(String, Node)> = Vec::new();
        loop {
            self.ws();
            match self.peek() {
                None => return self.err("unterminated flow mapping"),
                Some('}') => {
                    self.i += 1;
                    break;
                }
                _ => {}
            }
            let k = self.value()?;
            let key = match &k.value {
                Value::Scalar { text, .. } => text.clone(),
                Value::Null => String::new(),
                _ => return self.err("flow mapping keys must be scalars"),
            };
            self.ws();
            let value = if self.peek() == Some(':') {
                self.i += 1;
                self.ws();
                if matches!(self.peek(), Some(',') | Some('}')) {
                    Node::new(Value::Null, self.line)
                } else {
                    self.value()?
                }
            } else {
                Node::new(Value::Null, self.line)
            };
            if let Some(slot) = entries.iter_mut().find(|(k, _)| *k == key) {
                slot.1 = value;
            } else {
                entries.push((key, value));
            }
            self.ws();
            match self.peek() {
                Some(',') => self.i += 1,
                Some('}') => {}
                Some(c) => return self.err(format!("expected `,` or `}}` in a flow mapping, found {c:?}")),
                None => return self.err("unterminated flow mapping"),
            }
        }
        Ok(Node::new(Value::Map(entries), self.line))
    }
}
