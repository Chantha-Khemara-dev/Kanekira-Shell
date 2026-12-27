//! App theming engine (Rust core).
//! Replaces src/scripts/theming/apptheme.py (backup: apptheme.py.bak).
//! Same CLI/JSON/state format: list | apply | undo | customize <id> | reset <id>,
//! state at <state>/matugen/apps-state.json (sorted keys, indent 2), matugen
//! render via a generated TOML config, line/ini/json/gsettings integrations
//! with faithful undo records.

use serde_json::{Map, Value};
use sha2::{Digest, Sha256};
use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

type AppResult<T> = Result<T, String>;

const CATEGORIES: [&str; 5] = ["system", "terminals", "editors", "tools", "apps"];
const MARK_BEGIN: &str = ">>> serpantinum theme >>>";
const MARK_END: &str = "<<< serpantinum theme <<<";
const MARK_DISABLED: &str = "serpantinum-disabled: ";
const STATE_VERSION: i64 = 1;

fn id_ok(s: &str) -> bool {
    // ^[a-z0-9][a-z0-9_-]{0,63}$
    let b = s.as_bytes();
    !b.is_empty()
        && b.len() <= 64
        && (b[0].is_ascii_lowercase() || b[0].is_ascii_digit())
        && b[1..]
            .iter()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || *c == b'_' || *c == b'-')
}

fn home_dir() -> PathBuf {
    std::env::var("HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(format!("/home/{}", std::env::var("USER").unwrap_or_default())))
}

fn xdg(name: &str, fallback: &str) -> PathBuf {
    match std::env::var(name) {
        Ok(v) if !v.is_empty() && Path::new(&v).is_absolute() => PathBuf::from(v),
        _ => home_dir().join(fallback),
    }
}

fn norm_path(p: &Path) -> PathBuf {
    // os.path.normpath (lexical)
    use std::path::Component;
    let mut out: Vec<std::ffi::OsString> = Vec::new();
    let mut root = false;
    for c in p.components() {
        match c {
            Component::RootDir => root = true,
            Component::CurDir => {}
            Component::ParentDir => {
                if matches!(out.last(), Some(v) if v != "..") && !out.is_empty() {
                    out.pop();
                } else if !root {
                    out.push("..".into());
                }
            }
            Component::Normal(s) => out.push(s.to_os_string()),
            Component::Prefix(pr) => out.push(pr.as_os_str().to_os_string()),
        }
    }
    let mut result = PathBuf::new();
    if root {
        result.push("/");
    }
    for s in out {
        result.push(s);
    }
    if result.as_os_str().is_empty() {
        result.push(".");
    }
    result
}

fn realpath(p: &Path) -> PathBuf {
    // os.path.realpath: resolve symlinks for existing prefix, lexical rest
    if let Ok(c) = fs::canonicalize(p) {
        return c;
    }
    let abs = if p.is_absolute() {
        p.to_path_buf()
    } else {
        std::env::current_dir().unwrap_or_default().join(p)
    };
    let abs = norm_path(&abs);
    let mut cur = PathBuf::from("/");
    let comps: Vec<_> = abs.components().collect();
    let mut idx = 0;
    while idx < comps.len() {
        let mut cand = cur.clone();
        cand.push(comps[idx].as_os_str());
        match fs::read_link(&cand) {
            Ok(target) => {
                let base = if target.is_absolute() {
                    target
                } else {
                    cur.join(target)
                };
                let mut rebuilt = norm_path(&base);
                for c in &comps[idx + 1..] {
                    rebuilt.push(c.as_os_str());
                }
                return realpath(&rebuilt);
            }
            Err(_) => {
                cur = cand;
                idx += 1;
            }
        }
    }
    cur
}

// ---- Python-compatible JSON dumping ----

fn py_escape_str(s: &str, ensure_ascii: bool) -> String {
    let mut out = String::from("\"");
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\x08' => out.push_str("\\b"),
            '\x0c' => out.push_str("\\f"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c if ensure_ascii && (c as u32) >= 0x7f => {
                let n = c as u32;
                if n > 0xffff {
                    let v = n - 0x10000;
                    out.push_str(&format!("\\u{:04x}\\u{:04x}", 0xd800 + (v >> 10), 0xdc00 + (v & 0x3ff)));
                } else {
                    out.push_str(&format!("\\u{:04x}", n));
                }
            }
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn py_dump(v: &Value, indent: Option<usize>, sort_keys: bool, ensure_ascii: bool, level: usize) -> String {
    match v {
        Value::Null => "null".to_string(),
        Value::Bool(b) => if *b { "true" } else { "false" }.to_string(),
        Value::Number(n) => n.to_string(),
        Value::String(s) => py_escape_str(s, ensure_ascii),
        Value::Array(arr) => {
            if arr.is_empty() {
                return "[]".to_string();
            }
            let items: Vec<String> = arr.iter().map(|x| py_dump(x, indent, sort_keys, ensure_ascii, level + 1)).collect();
            match indent {
                Some(n) => {
                    let pad = " ".repeat(n * (level + 1));
                    let close = " ".repeat(n * level);
                    format!("[\n{}{}\n{}]", pad, items.join(&format!(",\n{}", pad)), close)
                }
                None => format!("[{}]", items.join(", ")),
            }
        }
        Value::Object(map) => {
            if map.is_empty() {
                return "{}".to_string();
            }
            let mut keys: Vec<&String> = map.keys().collect();
            if sort_keys {
                keys.sort();
            }
            let items: Vec<String> = keys
                .iter()
                .map(|k| {
                    let vs = py_dump(&map[*k], indent, sort_keys, ensure_ascii, level + 1);
                    match indent {
                        Some(_) => format!("{}: {}", py_escape_str(k, ensure_ascii), vs),
                        None => format!("{}: {}", py_escape_str(k, ensure_ascii), vs),
                    }
                })
                .collect();
            match indent {
                Some(n) => {
                    let pad = " ".repeat(n * (level + 1));
                    let close = " ".repeat(n * level);
                    format!("{{\n{}{}\n{}}}", pad, items.join(&format!(",\n{}", pad)), close)
                }
                None => format!("{{{}}}", items.join(", ")),
            }
        }
    }
}

fn sha256_hex(data: &[u8]) -> String {
    let mut h = Sha256::new();
    h.update(data);
    h.finalize().iter().map(|b| format!("{:02x}", b)).collect()
}

fn file_hash(path: &Path) -> Option<String> {
    fs::read(path).ok().map(|b| sha256_hex(&b))
}

type Version = (u32, u32, u32);

struct Context {
    home: PathBuf,
    config_home: PathBuf,
    data_home: PathBuf,
    cache_home: PathBuf,
    state_home: PathBuf,
    state_dir: PathBuf,
    work: PathBuf,
    palette: PathBuf,
    state_file: PathBuf,
    settings: PathBuf,
    builtin_dir: PathBuf,
    user_dir: PathBuf,
    matugen: String,
    data_dirs: Vec<PathBuf>,
    config_dirs: Vec<PathBuf>,
    path_cache: RefCell<HashMap<String, Option<PathBuf>>>,
    version_cache: RefCell<HashMap<(String, Vec<String>), Option<Version>>>,
}

fn builtin_dir_default() -> PathBuf {
    if let Ok(v) = std::env::var("SERPANTINUM_APPTHEME_BUILTIN") {
        if !v.is_empty() {
            return PathBuf::from(v);
        }
    }
    // <src>/scripts/theming/apptheme -> <src>/assets/matugen/apps
    if let Ok(exe) = std::env::current_exe() {
        let mut dir = exe.parent().map(|p| p.to_path_buf());
        while let Some(d) = dir {
            let cand = d.join("assets/matugen/apps");
            if cand.is_dir() {
                // Prefer the layout-relative root: exe in scripts/theming
                if d.join("scripts/theming").is_dir() {
                    return cand;
                }
            }
            dir = d.parent().map(|p| p.to_path_buf());
        }
        if let Some(theming) = exe.parent() {
            if let Some(scripts) = theming.parent() {
                if let Some(src) = scripts.parent() {
                    return src.join("assets/matugen/apps");
                }
            }
        }
    }
    PathBuf::new()
}

impl Context {
    fn new() -> Context {
        let home = home_dir();
        let config_home = xdg("XDG_CONFIG_HOME", ".config");
        let data_home = xdg("XDG_DATA_HOME", ".local/share");
        let cache_home = xdg("XDG_CACHE_HOME", ".cache");
        let state_home = xdg("XDG_STATE_HOME", ".local/state");
        let qs_state = std::env::var("QS_STATE_DIR").unwrap_or_default();
        let state_dir = if !qs_state.is_empty() && Path::new(&qs_state).is_absolute() {
            PathBuf::from(qs_state)
        } else {
            state_home.join("serpantinum")
        };
        let work = state_dir.join("matugen");
        let settings_env = std::env::var("QS_SETTINGS").unwrap_or_default();
        let settings = if !settings_env.is_empty() && Path::new(&settings_env).is_absolute() {
            PathBuf::from(settings_env)
        } else {
            config_home.join("serpantinum/settings.json")
        };
        let data_dirs_env = std::env::var("XDG_DATA_DIRS").unwrap_or_default();
        let data_dirs_src = if data_dirs_env.is_empty() {
            "/usr/local/share:/usr/share".to_string()
        } else {
            data_dirs_env
        };
        let config_dirs_env = std::env::var("XDG_CONFIG_DIRS").unwrap_or_default();
        let config_dirs_src = if config_dirs_env.is_empty() {
            "/etc/xdg".to_string()
        } else {
            config_dirs_env
        };
        Context {
            home,
            config_home: config_home.clone(),
            data_home,
            cache_home,
            state_home,
            state_dir,
            work: work.clone(),
            palette: work.join("palette.json"),
            state_file: work.join("apps-state.json"),
            settings,
            builtin_dir: builtin_dir_default(),
            user_dir: config_home.join("serpantinum/matugen/apps"),
            matugen: std::env::var("SERPANTINUM_MATUGEN").ok().filter(|s| !s.is_empty()).unwrap_or_else(|| "matugen".to_string()),
            data_dirs: data_dirs_src.split(':').filter(|s| !s.is_empty() && Path::new(s).is_absolute()).map(PathBuf::from).collect(),
            config_dirs: config_dirs_src.split(':').filter(|s| !s.is_empty() && Path::new(s).is_absolute()).map(PathBuf::from).collect(),
            path_cache: RefCell::new(HashMap::new()),
            version_cache: RefCell::new(HashMap::new()),
        }
    }

    fn tilde(&self, path: &Path) -> String {
        match path.strip_prefix(&self.home) {
            Ok(rel) => format!("~/{}", rel.display()),
            Err(_) => path.display().to_string(),
        }
    }

    fn expand(&self, value: &str, mode: &str) -> AppResult<String> {
        let vars: HashMap<&str, String> = HashMap::from([
            ("XDG_CONFIG_HOME", self.config_home.display().to_string()),
            ("XDG_DATA_HOME", self.data_home.display().to_string()),
            ("XDG_CACHE_HOME", self.cache_home.display().to_string()),
            ("XDG_STATE_HOME", self.state_home.display().to_string()),
            ("HOME", self.home.display().to_string()),
            ("TILDE_CONFIG_HOME", self.tilde(&self.config_home)),
            ("TILDE_DATA_HOME", self.tilde(&self.data_home)),
            ("TILDE_CACHE_HOME", self.tilde(&self.cache_home)),
            ("MODE", mode.to_string()),
        ]);
        let mut out = String::new();
        let chars: Vec<char> = value.chars().collect();
        let mut i = 0;
        while i < chars.len() {
            if chars[i] == '$' {
                if i + 1 < chars.len() && chars[i + 1] == '{' {
                    let mut j = i + 2;
                    let mut name = String::new();
                    while j < chars.len() && chars[j] != '}' {
                        name.push(chars[j]);
                        j += 1;
                    }
                    if j < chars.len() {
                        match vars.get(name.as_str()) {
                            Some(v) => out.push_str(v),
                            None => {
                                // Python regex only matches [A-Z_]+ names; others stay literal
                                if !name.is_empty() && name.chars().all(|c| c.is_ascii_uppercase() || c == '_') {
                                    return Err(format!("unknown variable ${}", name));
                                }
                                out.push_str("${");
                                out.push_str(&name);
                                out.push('}');
                            }
                        }
                        i = j + 1;
                        continue;
                    }
                }
                // $NAME unbraced: [A-Z_]+ greedy
                let mut j = i + 1;
                let mut name = String::new();
                while j < chars.len() && (chars[j].is_ascii_uppercase() || chars[j] == '_') {
                    name.push(chars[j]);
                    j += 1;
                }
                if !name.is_empty() {
                    match vars.get(name.as_str()) {
                        Some(v) => out.push_str(v),
                        None => return Err(format!("unknown variable ${}", name)),
                    }
                    i = j;
                    continue;
                }
            }
            out.push(chars[i]);
            i += 1;
        }
        if out == "~" || out.starts_with("~/") {
            out = format!("{}{}", self.home.display(), &out[1..]);
        }
        Ok(out)
    }

    fn expand_path(&self, value: &str, mode: &str) -> AppResult<PathBuf> {
        let out = self.expand(value, mode)?;
        if !Path::new(&out).is_absolute() {
            return Err(format!("path must be absolute: {}", value));
        }
        Ok(norm_path(Path::new(&out)))
    }
}

fn read_json(path: &Path) -> Option<Value> {
    let text = fs::read_to_string(path).ok()?;
    serde_json::from_str(&text).ok()
}

fn read_json_default(path: &Path, default: Value) -> Value {
    read_json(path).unwrap_or(default)
}

fn atomic_write(path: &Path, data: &[u8], follow_symlink: bool) -> std::io::Result<()> {
    let mut target: PathBuf = path.to_path_buf();
    if follow_symlink && fs::symlink_metadata(&target).map(|m| m.file_type().is_symlink()).unwrap_or(false) {
        target = realpath(&target);
    }
    if let Some(parent) = target.parent() {
        fs::create_dir_all(parent)?;
    }
    let mode_existing = fs::metadata(&target).ok().map(|m| {
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            m.permissions().mode() & 0o7777
        }
        #[cfg(not(unix))]
        {
            0o644
        }
    });
    static COUNTER: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
    let n = COUNTER.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
    let nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos())
        .unwrap_or(0);
    let tmp_name = format!(
        ".{}.{}-{}.tmp",
        target.file_name().map(|s| s.to_string_lossy().to_string()).unwrap_or_default(),
        std::process::id(),
        nanos + n as u128
    );
    let tmp = target.parent().map(|p| p.join(&tmp_name)).unwrap_or_else(|| PathBuf::from(&tmp_name));
    let result = (|| -> std::io::Result<()> {
        let mut f = fs::File::create(&tmp)?;
        f.write_all(data)?;
        f.flush()?;
        f.sync_all()?;
        drop(f);
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(&tmp, fs::Permissions::from_mode(mode_existing.unwrap_or(0o644)))?;
        }
        fs::rename(&tmp, &target)
    })();
    if result.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    result
}

fn expanduser_str(s: &str) -> String {
    if s == "~" {
        home_dir().display().to_string()
    } else if let Some(rest) = s.strip_prefix("~/") {
        format!("{}/{}", home_dir().display(), rest)
    } else {
        s.to_string()
    }
}

fn search_path_str() -> String {
    if std::env::var_os("SERPANTINUM_APPTHEME_NO_EXTRA_PATH").is_some() {
        return std::env::var("PATH").unwrap_or_default();
    }
    let mut dirs: Vec<String> = std::env::var("PATH")
        .unwrap_or_default()
        .split(':')
        .filter(|s| !s.is_empty())
        .map(|s| s.to_string())
        .collect();
    let user = std::env::var("USER").unwrap_or_default();
    for extra in [
        "~/.local/bin",
        "~/.nix-profile/bin",
        "~/.cargo/bin",
        "/run/current-system/sw/bin",
        "/etc/profiles/per-user/{user}/bin",
        "/var/lib/flatpak/exports/bin",
        "~/.local/share/flatpak/exports/bin",
        "/usr/local/bin",
        "/usr/bin",
        "/bin",
        "/snap/bin",
    ] {
        dirs.push(expanduser_str(&extra.replace("{user}", &user)));
    }
    let mut seen: HashSet<String> = HashSet::new();
    let mut out: Vec<String> = Vec::new();
    for d in dirs {
        if seen.insert(d.clone()) {
            out.push(d);
        }
    }
    out.join(":")
}

fn is_executable_file(p: &Path) -> bool {
    if !p.is_file() {
        return false;
    }
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::metadata(p).map(|m| m.permissions().mode() & 0o111 != 0).unwrap_or(false)
    }
    #[cfg(not(unix))]
    {
        true
    }
}

fn which(ctx: &Context, name: &str) -> Option<PathBuf> {
    if let Some(cached) = ctx.path_cache.borrow().get(name) {
        return cached.clone();
    }
    let found = if name.contains('/') {
        let p = PathBuf::from(name);
        if is_executable_file(&p) {
            Some(p)
        } else {
            None
        }
    } else {
        let mut f = None;
        for dir in search_path_str().split(':') {
            if dir.is_empty() {
                continue;
            }
            let cand = Path::new(dir).join(name);
            if is_executable_file(&cand) {
                f = Some(cand);
                break;
            }
        }
        f
    };
    ctx.path_cache.borrow_mut().insert(name.to_string(), found.clone());
    found
}

fn run_capture(args: &[String], timeout_secs: u64, cwd: Option<&Path>) -> Option<(i32, Vec<u8>)> {
    if args.is_empty() {
        return None;
    }
    let mut cmd = Command::new(&args[0]);
    cmd.args(&args[1..]).stdout(Stdio::piped()).stderr(Stdio::piped()).stdin(Stdio::null());
    if let Some(cwd) = cwd {
        cmd.current_dir(cwd);
    }
    let mut child = cmd.spawn().ok()?;
    let deadline = Instant::now() + Duration::from_secs(timeout_secs.max(1));
    loop {
        match child.try_wait() {
            Ok(Some(_)) => break,
            Ok(None) => {
                if Instant::now() >= deadline {
                    let _ = child.kill();
                    let _ = child.wait();
                    return None;
                }
                std::thread::sleep(Duration::from_millis(10));
            }
            Err(_) => return None,
        }
    }
    let out = child.wait_with_output().ok()?;
    Some((out.status.code().unwrap_or(-1), out.stdout))
}

fn run_quiet(ctx: &Context, argv: &[&str], timeout: u64) -> (i32, String) {
    let resolved = match which(ctx, argv[0]) {
        Some(p) => p.display().to_string(),
        None => return (1, String::new()),
    };
    let mut args: Vec<String> = vec![resolved];
    args.extend(argv[1..].iter().map(|s| s.to_string()));
    match run_capture(&args, timeout, None) {
        Some((code, stdout)) => (code, String::from_utf8_lossy(&stdout).trim().to_string()),
        None => (1, String::new()),
    }
}

fn parse_version(text: &str) -> Option<Version> {
    let chars: Vec<char> = text.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        if chars[i].is_ascii_digit() {
            let mut nums: Vec<u32> = Vec::new();
            let mut j = i;
            let mut ok = true;
            for part in 0..3 {
                let mut n = String::new();
                while j < chars.len() && chars[j].is_ascii_digit() {
                    n.push(chars[j]);
                    j += 1;
                }
                if n.is_empty() {
                    if part < 2 {
                        ok = false;
                    }
                    break;
                }
                nums.push(n.parse().unwrap_or(0));
                if part < 2 {
                    if j < chars.len() && chars[j] == '.' {
                        j += 1;
                    } else {
                        // need at least major.minor
                        if part == 0 {
                            ok = false;
                        }
                        break;
                    }
                }
            }
            if ok && nums.len() >= 2 {
                while nums.len() < 3 {
                    nums.push(0);
                }
                return Some((nums[0], nums[1], nums[2]));
            }
            i = j.max(i + 1);
        } else {
            i += 1;
        }
    }
    None
}

fn vget<'a>(v: &'a Value, key: &str) -> Option<&'a Value> {
    v.get(key)
}
fn vstr(v: &Value, key: &str) -> String {
    v.get(key).and_then(|x| x.as_str()).unwrap_or("").to_string()
}
fn vlist(v: &Value, key: &str) -> Vec<Value> {
    match v.get(key) {
        Some(Value::Array(a)) => a.clone(),
        Some(other) => vec![other.clone()],
        None => Vec::new(),
    }
}
fn as_list(v: Option<&Value>) -> Vec<Value> {
    match v {
        None => Vec::new(),
        Some(Value::Array(a)) => a.clone(),
        Some(other) => vec![other.clone()],
    }
}
fn py_str(v: &Value) -> String {
    match v {
        Value::String(s) => s.clone(),
        Value::Bool(b) => if *b { "True" } else { "False" }.to_string(),
        Value::Null => "None".to_string(),
        Value::Number(n) => n.to_string(),
        other => py_dump(other, None, false, false, 0),
    }
}

fn version_ok(ctx: &Context, spec: &Value) -> bool {
    let bin = vstr(spec, "bin");
    let binary = match which(ctx, &bin) {
        Some(b) => b,
        None => return false,
    };
    let args: Vec<String> = {
        let raw = vlist(spec, "args");
        if spec.get("args").is_none() {
            vec!["--version".to_string()]
        } else {
            raw.iter().map(|v| py_str(v)).collect()
        }
    };
    let key = (binary.display().to_string(), args.clone());
    let found = {
        let mut cache = ctx.version_cache.borrow_mut();
        if let Some(f) = cache.get(&key) {
            *f
        } else {
            let mut argv: Vec<String> = vec![binary.display().to_string()];
            argv.extend(args.clone());
            let parsed = run_capture(&argv, 5, None).and_then(|(_c, out)| {
                let mut text = String::from_utf8_lossy(&out).to_string();
                text.push_str("");
                parse_version(&text)
            });
            cache.insert(key.clone(), parsed);
            parsed
        }
    };
    // Python merges stderr into the version probe; run_capture keeps them
    // separate — re-probe merged only if stdout had no version.
    let found = match found {
        Some(f) => Some(f),
        None => {
            let mut argv: Vec<String> = vec![binary.display().to_string()];
            argv.extend(args.iter().cloned());
            let mut cmd = Command::new(&argv[0]);
            cmd.args(&argv[1..]).stdout(Stdio::piped()).stderr(Stdio::piped()).stdin(Stdio::null());
            match cmd.spawn() {
                Ok(mut child) => {
                    let deadline = Instant::now() + Duration::from_secs(5);
                    loop {
                        match child.try_wait() {
                            Ok(Some(_)) => break,
                            Ok(None) => {
                                if Instant::now() >= deadline {
                                    let _ = child.kill();
                                }
                                std::thread::sleep(Duration::from_millis(10));
                            }
                            Err(_) => break,
                        }
                    }
                    child
                        .wait_with_output()
                        .ok()
                        .and_then(|o| parse_version(&format!("{}{}", String::from_utf8_lossy(&o.stdout), String::from_utf8_lossy(&o.stderr))))
                }
                Err(_) => None,
            }
        }
    };
    match found {
        None => spec.get("unknown").and_then(|v| v.as_bool()).unwrap_or(false),
        Some(f) => {
            if let Some(min) = spec.get("min") {
                if let Some(mn) = parse_version(&py_str(min)) {
                    if f < mn {
                        return false;
                    }
                }
            }
            if let Some(below) = spec.get("below") {
                if let Some(bl) = parse_version(&py_str(below)) {
                    if f >= bl {
                        return false;
                    }
                }
            }
            true
        }
    }
}

fn check_when(ctx: &Context, cond: Option<&Value>, mode: &str) -> AppResult<bool> {
    let cond = match cond {
        None => return Ok(true),
        Some(Value::Null) => return Ok(true),
        Some(c) if c.as_object().map(|o| o.is_empty()).unwrap_or(false) => return Ok(true),
        Some(c) => c,
    };
    if cond.get("version").is_some() {
        if !version_ok(ctx, cond.get("version").unwrap()) {
            return Ok(false);
        }
    }
    let has_any = ["bin", "flatpak", "path"]
        .iter()
        .any(|k| cond.get(k).map(|v| !as_list(Some(v)).is_empty()).unwrap_or(false));
    if !has_any {
        return Ok(true);
    }
    for name_v in as_list(cond.get("bin")) {
        if which(ctx, &py_str(&name_v)).is_some() {
            return Ok(true);
        }
    }
    for app_v in as_list(cond.get("flatpak")) {
        let app_id = py_str(&app_v);
        for base in [PathBuf::from("/var/lib/flatpak/app"), ctx.data_home.join("flatpak/app")] {
            if base.join(&app_id).is_dir() {
                return Ok(true);
            }
        }
    }
    for raw_v in as_list(cond.get("path")) {
        if ctx.expand_path(&py_str(&raw_v), mode)?.exists() {
            return Ok(true);
        }
    }
    Ok(false)
}

fn json_walk<'a>(data: &'a Value, keys: &[String], out: &mut Vec<&'a Value>) {
    if keys.is_empty() {
        out.push(data);
        return;
    }
    let head = &keys[0];
    let rest = &keys[1..];
    if head == "*" {
        match data {
            Value::Object(m) => {
                let vals: Vec<&Value> = m.values().collect();
                for child in vals {
                    json_walk(child, rest, out);
                }
            }
            Value::Array(a) => {
                for child in a {
                    json_walk(child, rest, out);
                }
            }
            _ => {}
        }
    } else if let Some(child) = data.get(head.as_str()) {
        json_walk(child, rest, out);
    }
}

fn glob_segment_match(pat: &str, s: &str) -> bool {
    // Convert one path segment pattern (* ? [..]) to a regex.
    let mut re = String::from("^");
    let chars: Vec<char> = pat.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        match chars[i] {
            '*' => {
                re.push_str(".*");
                i += 1;
            }
            '?' => {
                re.push('.');
                i += 1;
            }
            '[' => {
                let mut j = i + 1;
                if j < chars.len() && chars[j] == '!' {
                    j += 1;
                }
                if j < chars.len() && chars[j] == ']' {
                    j += 1;
                }
                while j < chars.len() && chars[j] != ']' {
                    j += 1;
                }
                if j >= chars.len() {
                    re.push_str("\\[");
                    i += 1;
                } else {
                    let inner: String = chars[i + 1..j].iter().collect();
                    let inner = if let Some(stripped) = inner.strip_prefix('!') {
                        format!("^{}", stripped)
                    } else {
                        inner
                    };
                    re.push('[');
                    re.push_str(&inner);
                    re.push(']');
                    i = j + 1;
                }
            }
            c => {
                re.push_str(&regex::escape(&c.to_string()));
                i += 1;
            }
        }
    }
    re.push('$');
    regex::Regex::new(&re).map(|r| r.is_match(s)).unwrap_or(false)
}

fn glob_path(pattern: &str) -> Vec<PathBuf> {
    // Absolute patterns only (expand_path guarantees this before use).
    let mut current: Vec<PathBuf> = vec![PathBuf::from("/")];
    let segments: Vec<&str> = pattern.split('/').filter(|s| !s.is_empty()).collect();
    for seg in &segments {
        let mut next: Vec<PathBuf> = Vec::new();
        if seg.contains('*') || seg.contains('?') || seg.contains('[') {
            for base in &current {
                if let Ok(rd) = fs::read_dir(base) {
                    let mut names: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
                    names.sort();
                    for p in names {
                        let name = p.file_name().map(|n| n.to_string_lossy().to_string()).unwrap_or_default();
                        if glob_segment_match(seg, &name) {
                            next.push(p);
                        }
                    }
                }
            }
        } else {
            for base in &current {
                next.push(base.join(seg));
            }
        }
        current = next;
        if current.is_empty() {
            break;
        }
    }
    // Python glob without ** returns existing paths only for literal tails too
    // when the pattern ends in a literal... glob returns matches that exist.
    current.retain(|p| p.exists());
    current.sort();
    current
}

fn each_dirs(ctx: &Context, spec: &Value, mode: &str) -> AppResult<Vec<String>> {
    let mut found: Vec<String> = Vec::new();
    for source in as_list(spec.get("each")) {
        match &source {
            Value::String(_) => {
                let pat = ctx.expand_path(source.as_str().unwrap(), mode)?;
                for m in glob_path(&pat.display().to_string()) {
                    if let Some(parent) = m.parent() {
                        found.push(parent.display().to_string());
                    } else {
                        found.push(String::new());
                    }
                }
            }
            Value::Object(_) => {
                let json_path = ctx.expand_path(&vstr(&source, "json"), mode)?;
                let data = read_json(&json_path).unwrap_or(Value::Null);
                let key = vstr(&source, "key");
                let keys: Vec<String> = key.split('.').map(|s| s.to_string()).collect();
                let mut vals: Vec<&Value> = Vec::new();
                json_walk(&data, &keys, &mut vals);
                for v in vals {
                    if let Value::String(s) = v {
                        let p = Path::new(s);
                        if p.is_absolute() && p.is_dir() {
                            found.push(norm_path(p).display().to_string());
                        }
                    }
                }
            }
            _ => {}
        }
    }
    let mut seen = HashSet::new();
    found.retain(|s| seen.insert(s.clone()));
    Ok(found)
}

fn substitute(v: &Value, each: &str) -> Value {
    match v {
        Value::String(s) => Value::String(s.replace("${EACH}", each).replace("$EACH", each)),
        Value::Array(a) => Value::Array(a.iter().map(|x| substitute(x, each)).collect()),
        Value::Object(m) => {
            let mut out = Map::new();
            for (k, val) in m {
                out.insert(k.clone(), substitute(val, each));
            }
            Value::Object(out)
        }
        other => other.clone(),
    }
}

fn concrete(ctx: &Context, specs: &Value, mode: &str) -> AppResult<Vec<Value>> {
    let mut out: Vec<Value> = Vec::new();
    for spec in as_list(Some(specs)) {
        if spec.get("each").map(|e| as_list(Some(e)).is_empty()).unwrap_or(true) {
            out.push(spec);
            continue;
        }
        let dirs = each_dirs(ctx, &spec, mode)?;
        let rest = {
            let mut m = Map::new();
            if let Value::Object(src) = &spec {
                for (k, v) in src {
                    if k != "each" {
                        m.insert(k.clone(), v.clone());
                    }
                }
            }
            Value::Object(m)
        };
        for d in dirs {
            out.push(substitute(&rest, &d));
        }
    }
    Ok(out)
}

fn writable_target(path: &Path) -> bool {
    let real = realpath(path);
    let access_ok = |p: &Path| -> bool {
        let c = match std::ffi::CString::new(p.as_os_str().as_encoded_bytes()) {
            Ok(c) => c,
            Err(_) => return false,
        };
        unsafe { libc::access(c.as_ptr(), libc::W_OK) == 0 }
    };
    if real.exists() {
        let parent_ok = real.parent().map(access_ok).unwrap_or(false);
        return access_ok(&real) && parent_ok;
    }
    let mut parent = real.parent().map(|p| p.to_path_buf()).unwrap_or_else(|| PathBuf::from("/"));
    loop {
        if parent.exists() {
            return access_ok(&parent);
        }
        match parent.parent() {
            Some(p) if p != parent => parent = p.to_path_buf(),
            _ => return access_ok(&parent),
        }
    }
}

fn read_text_lossy(path: &Path) -> std::io::Result<String> {
    // Python read_text uses errors="surrogateescape": valid UTF-8 decodes
    // normally, invalid bytes round-trip losslessly. We mirror that by
    // mapping invalid bytes to U+E000+byte (private use) and back on write.
    Ok(decode_surrogateescape(&fs::read(path)?))
}

fn decode_surrogateescape(bytes: &[u8]) -> String {
    let mut out = String::new();
    let mut i = 0;
    while i < bytes.len() {
        let b = bytes[i];
        let width = if b < 0x80 {
            1
        } else if b >= 0xC2 && b <= 0xDF {
            2
        } else if b >= 0xE0 && b <= 0xEF {
            3
        } else if b >= 0xF0 && b <= 0xF4 {
            4
        } else {
            0
        };
        if width > 0 && i + width <= bytes.len() {
            if let Ok(s) = std::str::from_utf8(&bytes[i..i + width]) {
                out.push_str(s);
                i += width;
                continue;
            }
        }
        out.push(char::from_u32(0xE000 + b as u32).unwrap());
        i += 1;
    }
    out
}

fn encode_surrogateescape(s: &str) -> Vec<u8> {
    let mut out: Vec<u8> = Vec::with_capacity(s.len());
    for c in s.chars() {
        let cp = c as u32;
        if (0xE000..=0xE0FF).contains(&cp) {
            out.push((cp - 0xE000) as u8);
        } else {
            let mut buf = [0u8; 4];
            out.extend_from_slice(c.encode_utf8(&mut buf).as_bytes());
        }
    }
    out
}

fn has_surrogateescape(s: &str) -> bool {
    s.chars().any(|c| (0xE000..=0xE0FF).contains(&(c as u32)))
}

fn header_match(line: &str) -> Option<String> {
    // HEADER_RE = ^\[(.*)\]\s*(?:[#;].*)?$
    if !line.starts_with('[') {
        return None;
    }
    let close = line.rfind(']')?;
    let rest = &line[close + 1..];
    let rest_trim = rest.trim_start();
    if !(rest_trim.is_empty() || rest_trim.starts_with('#') || rest_trim.starts_with(';')) {
        return None;
    }
    // \s* then comment or end: rest must be all whitespace or ws+comment
    if !rest.is_empty() && !rest.starts_with(|c: char| c.is_whitespace()) && !rest.starts_with('#') && !rest.starts_with(';') {
        return None;
    }
    Some(line[1..close].trim().to_string())
}

fn compile_re(pat: &str) -> AppResult<regex::Regex> {
    regex::Regex::new(pat).map_err(|e| e.to_string())
}

fn validate_app(app_id: &str, data: &Value, directory: &Path) -> AppResult<()> {
    if !id_ok(app_id) {
        return Err("invalid id".into());
    }
    let obj = match data.as_object() {
        Some(o) => o,
        None => return Err("app.json must be an object".into()),
    };
    let name = obj.get("name").and_then(|v| v.as_str()).unwrap_or("");
    if name.trim().is_empty() {
        return Err("missing name".into());
    }
    let templates = match obj.get("templates") {
        None => vec![],
        Some(Value::Array(a)) => a.clone(),
        Some(_) => return Err("templates must be a non-empty list".into()),
    };
    if templates.is_empty() {
        return Err("templates must be a non-empty list".into());
    }
    let dir_real = realpath(directory);
    for tpl in &templates {
        let input = tpl.get("input").and_then(|v| v.as_str());
        let output = tpl.get("output").and_then(|v| v.as_str());
        if input.is_none() || output.is_none() {
            return Err("each template needs input and output".into());
        }
        let input = input.unwrap();
        let source = realpath(&directory.join(input));
        // must stay inside app folder: dir_real in source.parents
        let mut parent = source.parent().map(|p| p.to_path_buf());
        let mut inside = false;
        while let Some(p) = parent {
            if p == dir_real {
                inside = true;
                break;
            }
            parent = p.parent().map(|x| x.to_path_buf());
        }
        if !inside {
            return Err("template input must stay inside the app folder".into());
        }
        if !source.is_file() {
            return Err(format!("missing template file {}", input));
        }
    }
    for spec in as_list(data.get("integrate")) {
        let stype = spec.get("type").and_then(|v| v.as_str()).unwrap_or("");
        if !matches!(stype, "line" | "ini" | "gsettings" | "json") {
            return Err("unknown integration type".into());
        }
        if stype == "line" && as_list(spec.get("line")).is_empty() && spec.get("lines_from").map(|v| v.as_str().map(|s| !s.is_empty()).unwrap_or(false)).unwrap_or(false) == false {
            // mirror: not as_list(line) and not lines_from
            let has_lines_from = spec.get("lines_from").map(|v| !(v.as_str().map(|s| s.is_empty()).unwrap_or(true))).unwrap_or(false);
            if !has_lines_from {
                return Err("line integration needs line".into());
            }
        }
        if stype == "json" {
            let any = ["values", "values_from", "values_by_mode", "append"].iter().any(|k| spec.get(*k).map(|v| !v.is_null() && !(v.as_object().map(|o| o.is_empty()).unwrap_or(false))).unwrap_or(false));
            if !any {
                return Err("json integration needs values".into());
            }
        }
        if matches!(stype, "line" | "ini" | "json") && as_list(spec.get("file")).is_empty() {
            return Err("integration needs file".into());
        }
        for source in as_list(spec.get("each")) {
            let ok = source.as_str().is_some()
                || (source.as_object().map(|o| o.get("json").and_then(|v| v.as_str()).is_some()).unwrap_or(false));
            if !ok {
                return Err("each entries must be globs or json sources".into());
            }
        }
        for key in ["disable", "skip_if"] {
            if let Some(pat) = spec.get(key).and_then(|v| v.as_str()) {
                compile_re(pat)?;
            }
        }
        if let Some(pos) = spec.get("position").filter(|v| v.is_object()) {
            let before = pos.get("before").and_then(|v| v.as_str()).unwrap_or("");
            compile_re(before)?;
        }
    }
    for item in as_list(data.get("reload")) {
        if item.as_str().is_none() {
            return Err("reload entries must be strings".into());
        }
    }
    Ok(())
}

struct App {
    id: String,
    dir: PathBuf,
    data: Value,
    builtin: bool,
    custom: bool,
    error: Option<String>,
}

impl App {
    fn name(&self) -> String {
        let n = self.data.get("name").and_then(|v| v.as_str()).unwrap_or("");
        if n.is_empty() { self.id.clone() } else { n.to_string() }
    }
    fn raw_bytes(&self) -> String {
        let mut hasher = Sha256::new();
        hasher.update(py_dump(&self.data, None, true, true, 0).as_bytes());
        for tpl in as_list(self.data.get("templates")) {
            if let Some(input) = tpl.get("input").and_then(|v| v.as_str()) {
                hasher.update(input.as_bytes());
                if let Ok(bytes) = fs::read(self.dir.join(input)) {
                    hasher.update(&bytes);
                }
            }
        }
        hasher.finalize().iter().map(|b| format!("{:02x}", b)).collect()
    }
}

fn load_one(app_id: &str, directory: &Path, builtin: bool, custom: bool) -> App {
    let data = read_json(&directory.join("app.json"));
    match data {
        None => App { id: app_id.into(), dir: directory.to_path_buf(), data: Value::Object(Map::new()), builtin, custom, error: Some("app.json is missing or not valid JSON".into()) },
        Some(d) => match validate_app(app_id, &d, directory) {
            Ok(()) => App { id: app_id.into(), dir: directory.to_path_buf(), data: d, builtin, custom, error: None },
            Err(e) => App { id: app_id.into(), dir: directory.to_path_buf(), data: if d.is_object() { d } else { Value::Object(Map::new()) }, builtin, custom, error: Some(e) },
        },
    }
}

fn load_apps(ctx: &Context) -> HashMap<String, App> {
    let mut apps: HashMap<String, App> = HashMap::new();
    let mut builtin_ids: HashSet<String> = HashSet::new();
    if ctx.builtin_dir.is_dir() {
        if let Ok(rd) = fs::read_dir(&ctx.builtin_dir) {
            let mut entries: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
            entries.sort();
            for entry in entries {
                let name = entry.file_name().map(|n| n.to_string_lossy().to_string()).unwrap_or_default();
                if entry.is_dir() && id_ok(&name) {
                    builtin_ids.insert(name.clone());
                    apps.insert(name.clone(), load_one(&name, &entry, true, false));
                }
            }
        }
    }
    if ctx.user_dir.is_dir() {
        if let Ok(rd) = fs::read_dir(&ctx.user_dir) {
            let mut entries: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
            entries.sort();
            for entry in entries {
                let name = entry.file_name().map(|n| n.to_string_lossy().to_string()).unwrap_or_default();
                if builtin_ids.contains(&name) && entry.is_dir() && entry.join("app.json").is_file() {
                    apps.insert(name.clone(), load_one(&name, &entry, true, true));
                }
            }
        }
    }
    apps
}

fn installed(ctx: &Context, app: &App) -> bool {
    match app.data.get("detect") {
        None => true,
        Some(Value::Null) => true,
        Some(d) if d.as_object().map(|o| o.is_empty()).unwrap_or(false) => true,
        Some(d) => check_when(ctx, Some(d), "dark").unwrap_or(false),
    }
}

fn enabled_ids(ctx: &Context, apps: &HashMap<String, App>, override_: Option<&[String]>) -> HashSet<String> {
    if let Some(o) = override_ {
        return o.iter().filter(|s| !s.is_empty()).cloned().collect();
    }
    let settings = read_json_default(&ctx.settings, Value::Object(Map::new()));
    let chosen = settings.get("theme").and_then(|t| t.get("apps"));
    if let Some(Value::Array(a)) = chosen {
        return a.iter().filter_map(|v| v.as_str().map(|s| s.to_string())).collect();
    }
    apps.values().filter(|a| a.data.get("default") == Some(&Value::Bool(true)) && a.builtin).map(|a| a.id.clone()).collect()
}

fn load_state(ctx: &Context) -> Value {
    let mut state = read_json_default(&ctx.state_file, Value::Object(Map::new()));
    if !state.is_object() || state.get("version").and_then(|v| v.as_i64()) != Some(STATE_VERSION) {
        let mut m = Map::new();
        m.insert("version".into(), Value::Number(STATE_VERSION.into()));
        state = Value::Object(m);
    }
    if let Some(o) = state.as_object_mut() {
        o.entry("applied").or_insert_with(|| Value::Object(Map::new()));
        o.entry("results").or_insert_with(|| Value::Object(Map::new()));
    }
    state
}

fn save_state(ctx: &Context, state: &Value) {
    let text = format!("{}\n", py_dump(state, Some(2), true, true, 0));
    let _ = atomic_write(&ctx.state_file, text.as_bytes(), false);
}

fn split_lines(text: &str) -> (Vec<String>, bool) {
    let mut lines: Vec<String> = text.split('\n').map(|s| s.to_string()).collect();
    let trailing = lines.len() > 1 && lines.last().map(|l| l.is_empty()).unwrap_or(false);
    if trailing {
        lines.pop();
    }
    if lines.len() == 1 && lines[0].is_empty() {
        lines = Vec::new();
    }
    (lines, trailing)
}

fn join_lines(lines: &[String], trailing: bool) -> String {
    if lines.is_empty() {
        return String::new();
    }
    let mut s = lines.join("\n");
    if trailing {
        s.push('\n');
    }
    s
}

fn comment_pair(spec: &Value) -> (String, String) {
    match spec.get("comment") {
        Some(Value::Array(a)) => {
            let pre = a.first().and_then(|v| v.as_str()).unwrap_or("").to_string();
            let post = if a.len() > 1 {
                let second = a[1].as_str().unwrap_or("");
                if !second.is_empty() { format!(" {}", second) } else { String::new() }
            } else { String::new() };
            (pre, post)
        }
        Some(Value::String(s)) => (s.clone(), String::new()),
        _ => ("#".to_string(), String::new()),
    }
}

fn disabled_match(line: &str, pre: &str, post: &str) -> Option<(String, String)> {
    let indent_len = line.len() - line.trim_start().len();
    let indent = &line[..indent_len];
    let rest = &line[indent_len..];
    let marker = format!("{} {}", pre, MARK_DISABLED);
    let after = rest.strip_prefix(&marker)?;
    let captured = if post.is_empty() {
        after.to_string()
    } else {
        after.strip_suffix(post)?.to_string()
    };
    Some((indent.to_string(), captured))
}

fn strip_blocks(lines: &[String]) -> (Vec<String>, Option<usize>) {
    let mut out: Vec<String> = Vec::new();
    let mut first: Option<usize> = None;
    let mut i = 0;
    while i < lines.len() {
        if lines[i].contains(MARK_BEGIN) {
            let mut j = i + 1;
            while j < lines.len() && !lines[j].contains(MARK_END) {
                j += 1;
            }
            if j >= lines.len() {
                out.push(lines[i].clone());
                i += 1;
                continue;
            }
            if first.is_none() {
                first = Some(out.len());
            }
            i = j + 1;
            continue;
        }
        out.push(lines[i].clone());
        i += 1;
    }
    (out, first)
}

fn section_range(lines: &[String], section: Option<&str>) -> Option<(usize, usize)> {
    // Python: section None means the whole file (0, len)
    let section = match section {
        None => return Some((0, lines.len())),
        Some(s) => s,
    };
    let headers: Vec<(usize, String)> = lines.iter().enumerate().filter_map(|(i, l)| header_match(l).map(|n| (i, n))).collect();
    if section.is_empty() {
        return Some((0, headers.first().map(|h| h.0).unwrap_or(lines.len())));
    }
    for (idx, (i, name)) in headers.iter().enumerate() {
        if name == section {
            let end = if idx + 1 < headers.len() { headers[idx + 1].0 } else { lines.len() };
            return Some((i + 1, end));
        }
    }
    None
}

fn resolve_file(ctx: &Context, spec: &Value, mode: &str) -> AppResult<(PathBuf, bool)> {
    let files = as_list(spec.get("file"));
    let mut candidates: Vec<PathBuf> = Vec::new();
    for p in &files {
        candidates.push(ctx.expand_path(&py_str(p), mode)?);
    }
    for path in &candidates {
        if path.exists() {
            return Ok((path.clone(), true));
        }
    }
    if let Some(create) = spec.get("create_at").and_then(|v| v.as_str()) {
        if !create.is_empty() {
            return Ok((ctx.expand_path(create, mode)?, false));
        }
    }
    if candidates.is_empty() {
        return Err("integration needs file".into());
    }
    Ok((candidates[0].clone(), false))
}

fn hidden_by_system(ctx: &Context, path: &Path) -> Option<PathBuf> {
    let rel = path.strip_prefix(&ctx.config_home).ok()?;
    for base in &ctx.config_dirs {
        let cand = base.join(rel);
        if cand.is_file() {
            return Some(cand);
        }
    }
    None
}

fn write_text(path: &Path, text: &str) {
    let _ = atomic_write(path, &encode_surrogateescape(text), true);
}

fn ensure_obj<'a>(v: &'a mut Value, key: &str) -> &'a mut Map<String, Value> {
    if v.as_object().is_none() {
        *v = Value::Object(Map::new());
    }
    v.as_object_mut().unwrap().entry(key.to_string()).or_insert_with(|| Value::Object(Map::new())).as_object_mut().unwrap()
}

fn ensure_arr<'a>(v: &'a mut Value, key: &str) -> &'a mut Vec<Value> {
    if v.as_object().is_none() {
        *v = Value::Object(Map::new());
    }
    v.as_object_mut().unwrap().entry(key.to_string()).or_insert_with(|| Value::Array(Vec::new())).as_array_mut().unwrap()
}

fn push_unique_str(arr: &mut Vec<Value>, s: &str) {
    if !arr.iter().any(|v| v.as_str() == Some(s)) {
        arr.push(Value::String(s.to_string()));
    }
}

fn issue(code: &str, file: &str, line: &str) -> Value {
    let mut m = Map::new();
    m.insert("code".into(), Value::String(code.into()));
    m.insert("file".into(), Value::String(file.into()));
    m.insert("line".into(), Value::String(line.into()));
    Value::Object(m)
}

fn apply_line(ctx: &Context, spec: &Value, mode: &str, record: &mut Value) -> AppResult<(bool, Option<Value>)> {
    let (pre, post) = comment_pair(spec);
    let mut want: Vec<String> = Vec::new();
    for l in as_list(spec.get("line")) {
        want.push(ctx.expand(&py_str(&l), mode)?);
    }
    if let Some(lf) = spec.get("lines_from").and_then(|v| v.as_str()).filter(|s| !s.is_empty()) {
        let source = ctx.expand_path(lf, mode)?;
        match read_text_lossy(&source) {
            Ok(t) => {
                let t = t.replace("\r\n", "\n");
                let t = t.trim_end_matches('\n');
                for part in t.split('\n') {
                    want.push(part.to_string());
                }
            }
            Err(_) => return Err(format!("missing {}", ctx.tilde(&source))),
        }
    }
    let (path, exists) = resolve_file(ctx, spec, mode)?;
    let path_str = path.display().to_string();
    let hint_file = path_str.clone();
    let hint_line = want.join("\n");
    let mut hint = issue("", &hint_file, &hint_line);
    if !exists {
        if !matches!(spec.get("create"), Some(Value::Bool(true))) {
            if let Some(o) = hint.as_object_mut() {
                o.insert("code".into(), Value::String("missing_config".into()));
            }
            return Ok((false, Some(hint)));
        }
        if let Some(hidden) = hidden_by_system(ctx, &path) {
            if let Some(o) = hint.as_object_mut() {
                o.insert("code".into(), Value::String("system_config".into()));
                o.insert("file".into(), Value::String(hidden.display().to_string()));
            }
            return Ok((false, Some(hint)));
        }
    }
    if !writable_target(&path) {
        if let Some(o) = hint.as_object_mut() {
            o.insert("code".into(), Value::String("read_only".into()));
        }
        return Ok((false, Some(hint)));
    }
    let original = if exists { read_text_lossy(&path).unwrap_or_default() } else { String::new() };
    let crlf = original.contains("\r\n");
    let (mut lines0, mut trailing) = split_lines(&original.replace("\r\n", "\n"));
    let (mut lines, block_at) = strip_blocks(&lines0);
    lines0.clear();
    let section_opt: Option<String> = match spec.get("section") {
        None => None,
        Some(Value::Null) => None,
        Some(v) => Some(py_str(v)),
    };
    let scope = section_range(&lines, section_opt.as_deref());
    let mut issue_val: Option<Value> = None;
    let mut insert = true;
    if let Some(scope) = scope {
        let active: Vec<usize> = (scope.0..scope.1).filter(|&i| disabled_match(&lines[i], &pre, &post).is_none()).collect();
        let skip_re = match spec.get("skip_if").and_then(|v| v.as_str()) {
            Some(pat) if !pat.is_empty() => Some(compile_re(pat)?),
            _ => None,
        };
        if let Some(re_) = &skip_re {
            if active.iter().any(|&i| re_.is_match(&lines[i])) {
                let mut h = issue("manual", &hint_file, &hint_line);
                issue_val = Some(h.clone());
                hint = h;
                insert = false;
            }
        }
        if insert {
            let all_present = want.iter().all(|w| active.iter().any(|&i| lines[i].trim() == w.trim()));
            if all_present {
                insert = false;
            }
        }
    }
    let mut insert_at: Option<usize> = None;
    let mut pad = false;
    if insert {
        if let Some(ba) = block_at {
            if scope.is_none() || (scope.unwrap().0 <= ba && ba <= scope.unwrap().1) {
                insert_at = Some(ba);
            }
        }
        if insert_at.is_none() {
            if scope.is_none() {
                insert_at = Some(lines.len());
                pad = true;
            } else if let Some(pos) = spec.get("position").filter(|v| v.is_object()) {
                let before_pat = pos.get("before").and_then(|v| v.as_str()).unwrap_or("");
                let re_ = compile_re(before_pat)?;
                let found = (scope.unwrap().0..scope.unwrap().1).find(|&i| re_.is_match(&lines[i]));
                match found {
                    Some(f) => insert_at = Some(f),
                    None => {
                        issue_val = Some(issue("manual", &hint_file, &hint_line));
                        insert = false;
                    }
                }
            } else if matches!(spec.get("position"), Some(Value::String(s)) if s == "start")
                || (section_opt.is_some() && !matches!(spec.get("position"), Some(Value::String(s)) if s == "end"))
            {
                insert_at = Some(scope.unwrap().0);
            } else {
                let mut at = scope.unwrap().1;
                while at > scope.unwrap().0 && lines[at - 1].trim().is_empty() {
                    at -= 1;
                }
                insert_at = Some(at);
                pad = true;
            }
        }
    }
    if insert {
        let at = insert_at.unwrap_or(lines.len());
        if let Some(disable_pat) = spec.get("disable").and_then(|v| v.as_str()).filter(|s| !s.is_empty()) {
            let disable_re = compile_re(disable_pat)?;
            let range: Vec<usize> = match scope { Some((a, b)) => (a..b).collect(), None => Vec::new() };
            for i in range {
                let line = lines[i].clone();
                if disabled_match(&line, &pre, &post).is_some() || !disable_re.is_match(&line) {
                    continue;
                }
                if want.iter().any(|w| line.trim() == w.trim()) {
                    continue;
                }
                let indent_len = line.len() - line.trim_start().len();
                let indent = &line[..indent_len];
                lines[i] = format!("{}{} {}{}", indent, pre, MARK_DISABLED, line.trim_start()) + &post;
                // python: indent + pre + " " + MARK_DISABLED + line.lstrip() + post
                // MARK_DISABLED already ends with space
            }
        }
        let mut body: Vec<String> = Vec::new();
        if scope.is_none() {
            if let Some(sec) = &section_opt {
                body.push(format!("[{}]", sec));
            }
        }
        body.extend(want.clone());
        let mut block: Vec<String> = vec![format!("{} {}{}", pre, MARK_BEGIN, post)];
        block.extend(body);
        block.push(format!("{} {}{}", pre, MARK_END, post));
        let mut padded_here = false;
        if pad && at > 0 && !lines[at - 1].trim().is_empty() {
            block.insert(0, String::new());
            padded_here = true;
        }
        if padded_here {
            let arr = ensure_arr(record, "padded");
            push_unique_str(arr, &path_str);
        }
        for (k, item) in block.iter().enumerate() {
            lines.insert(at + k, item.clone());
        }
        trailing = true;
    } else {
        for i in 0..lines.len() {
            if let Some((indent, captured)) = disabled_match(&lines[i], &pre, &post) {
                lines[i] = format!("{}{}", indent, captured);
            }
        }
    }
    let mut new_text = join_lines(&lines, trailing);
    if crlf {
        new_text = new_text.replace('\n', "\r\n");
    }
    {
        let comment_val = spec.get("comment").cloned().unwrap_or_else(|| Value::String("#".into()));
        let lines_map = ensure_obj(record, "lines");
        lines_map.insert(path_str.clone(), comment_val);
    }
    if insert && exists && !original.is_empty() && !original.ends_with('\n') && block_at.is_none() {
        let arr = ensure_arr(record, "no_eol");
        push_unique_str(arr, &path_str);
    }
    if !exists && insert {
        let arr = ensure_arr(record, "created");
        push_unique_str(arr, &path_str);
    }
    if new_text != original {
        write_text(&path, &new_text);
        return Ok((true, issue_val));
    }
    Ok((false, issue_val))
}

fn restore_eol(text: &str, no_eol: bool) -> String {
    if no_eol && text.ends_with("\r\n") {
        return text[..text.len() - 2].to_string();
    }
    if no_eol && text.ends_with('\n') {
        return text[..text.len() - 1].to_string();
    }
    text.to_string()
}

fn undo_line(comment: &Value, path_in: &str, created: bool, no_eol: bool, padded: bool) -> bool {
    let spec = serde_json::json!({"comment": comment});
    let (pre, post) = comment_pair(&spec);
    let path = PathBuf::from(path_in);
    if !path.exists() || !writable_target(&path) {
        return false;
    }
    let original = match read_text_lossy(&path) { Ok(t) => t, Err(_) => return false };
    let (stripped_input, trailing) = split_lines(&original.replace("\r\n", "\n"));
    let (mut lines, block_at) = strip_blocks(&stripped_input);
    for i in 0..lines.len() {
        if let Some((indent, captured)) = disabled_match(&lines[i], &pre, &post) {
            lines[i] = format!("{}{}", indent, captured);
        }
    }
    if let Some(ba) = block_at {
        if ba > 0 && ba <= lines.len() && lines[ba - 1].trim().is_empty() {
            if padded || ba == lines.len() || lines.get(ba).map(|l| l.trim().is_empty()).unwrap_or(true) {
                lines.remove(ba - 1);
            }
        }
    }
    let mut new_text = join_lines(&lines, trailing);
    if original.contains("\r\n") {
        new_text = new_text.replace('\n', "\r\n");
    }
    new_text = restore_eol(&new_text, no_eol);
    if created && new_text.trim().is_empty() {
        let _ = fs::remove_file(&path);
        return true;
    }
    if new_text != original {
        write_text(&path, &new_text);
        return true;
    }
    false
}

fn parse_ini_values(text: &str) -> Vec<(String, Vec<(String, String)>)> {
    let mut sections: Vec<(String, Vec<(String, String)>)> = Vec::new();
    let mut current = String::new();
    let ensure = |sections: &mut Vec<(String, Vec<(String, String)>)>, name: &str| {
        if !sections.iter().any(|(s, _)| s == name) {
            sections.push((name.to_string(), Vec::new()));
        }
    };
    ensure(&mut sections, "");
    for line in text.replace("\r\n", "\n").split('\n') {
        let stripped = line.trim();
        if stripped.is_empty() || stripped.starts_with('#') || stripped.starts_with(';') {
            continue;
        }
        if let Some(name) = header_match(line) {
            current = name;
            ensure(&mut sections, &current);
            continue;
        }
        if let Some(eq) = line.find('=') {
            let k = line[..eq].trim().to_string();
            let v = line[eq + 1..].trim().to_string();
            ensure(&mut sections, &current);
            if let Some((_, kv)) = sections.iter_mut().find(|(s, _)| *s == current) {
                if let Some(slot) = kv.iter_mut().find(|(kk, _)| *kk == k) {
                    slot.1 = v;
                } else {
                    kv.push((k, v));
                }
            }
        }
    }
    sections
}

fn ini_get(lines: &[String], section: &str, key: &str) -> (Option<usize>, Option<String>) {
    let scope = match section_range(lines, Some(section)) { Some(s) => s, None => return (None, None) };
    let prefix = format!("{}=", key);
    for i in scope.0..scope.1 {
        let line = &lines[i];
        let trimmed_start_len = line.len() - line.trim_start().len();
        let rest = &line[trimmed_start_len..];
        // ^\s*key\s*=
        if let Some(after_key) = rest.strip_prefix(key) {
            let after_trim = after_key.trim_start();
            if after_trim.starts_with('=') {
                let value = after_trim[1..].trim().to_string();
                return (Some(i), Some(value));
            }
        }
        let _ = prefix;
    }
    (None, None)
}

fn ini_set(lines: &mut Vec<String>, section: &str, key: &str, value: &str, sep: &str) {
    let (idx, _) = ini_get(lines, section, key);
    if let Some(i) = idx {
        lines[i] = format!("{}{}{}", key, sep, value);
        return;
    }
    let scope = section_range(lines, Some(section));
    if scope.is_none() {
        if lines.last().map(|l| !l.trim().is_empty()).unwrap_or(false) {
            lines.push(String::new());
        }
        lines.push(format!("[{}]", section));
        lines.push(format!("{}{}{}", key, sep, value));
        return;
    }
    let scope = scope.unwrap();
    let mut insert_at = scope.1;
    while insert_at > scope.0 && lines[insert_at - 1].trim().is_empty() {
        insert_at -= 1;
    }
    lines.insert(insert_at, format!("{}{}{}", key, sep, value));
}

fn ini_remove(lines: &mut Vec<String>, section: &str, key: &str) {
    if let (Some(i), _) = ini_get(lines, section, key) {
        lines.remove(i);
    }
}

fn ini_values(ctx: &Context, spec: &Value, mode: &str) -> AppResult<Vec<(String, Vec<(String, String)>)>> {
    let mut values: Vec<(String, Vec<(String, String)>)> = Vec::new();
    let mut put = |values: &mut Vec<(String, Vec<(String, String)>)>, section: &str, k: &str, v: &str| {
        if !values.iter().any(|(s, _)| s == section) {
            values.push((section.to_string(), Vec::new()));
        }
        let kv = &mut values.iter_mut().find(|(s, _)| s == section).unwrap().1;
        if let Some(slot) = kv.iter_mut().find(|(kk, _)| kk == k) {
            slot.1 = v.to_string();
        } else {
            kv.push((k.to_string(), v.to_string()));
        }
    };
    if let Some(vf) = spec.get("values_from").and_then(|v| v.as_str()).filter(|s| !s.is_empty()) {
        let source = ctx.expand_path(vf, mode)?;
        let parsed = read_text_lossy(&source).map(|t| parse_ini_values(&t)).unwrap_or_default();
        let only = match spec.get("sections").and_then(|v| v.as_str()) {
            Some(pat) if !pat.is_empty() => Some(compile_re(pat)?),
            _ => None,
        };
        for (section, pairs) in parsed {
            if only.as_ref().map(|r| r.is_match(&section)).unwrap_or(true) {
                for (k, v) in pairs {
                    put(&mut values, &section, &k, &v);
                }
            }
        }
    }
    if let Some(obj) = spec.get("values").and_then(|v| v.as_object()) {
        for (section, pairs) in obj {
            if let Some(pairs) = pairs.as_object() {
                for (k, v) in pairs {
                    let expanded = ctx.expand(&py_norm_value(v), mode)?;
                    put(&mut values, section, k, &expanded);
                }
            }
        }
    }
    Ok(values)
}

fn py_norm_value(v: &Value) -> String {
    // str(value) in python for ini/json expand single values: strings as-is, others py_str-ish
    match v {
        Value::String(s) => s.clone(),
        Value::Bool(b) => if *b { "True".into() } else { "False".into() },
        Value::Null => "None".into(),
        Value::Number(n) => {
            // python str(int/float): serde number to_string close enough for ints
            n.to_string()
        }
        other => py_dump(other, None, false, false, 0),
    }
}

fn norm_opt(v: &Option<String>) -> Option<String> {
    v.clone().map(|s| s.trim().to_string())
}

fn apply_ini(ctx: &Context, spec: &Value, mode: &str, record: &mut Value) -> AppResult<(bool, Option<Value>)> {
    let (path, exists) = resolve_file(ctx, spec, mode)?;
    let path_str = path.display().to_string();
    let values = ini_values(ctx, spec, mode)?;
    let sep = spec.get("sep").and_then(|v| v.as_str()).unwrap_or("=").to_string();
    let mut wanted: Vec<String> = Vec::new();
    for (section, pairs) in &values {
        if !section.is_empty() && !pairs.is_empty() {
            wanted.push(format!("[{}]", section));
        }
        for (k, v) in pairs {
            wanted.push(format!("{}{}{}", k, sep, v));
        }
    }
    let hint = if wanted.len() <= 6 { wanted.join("\n") } else { String::new() };
    if !exists && !matches!(spec.get("create"), Some(Value::Bool(true))) {
        return Ok((false, Some(issue("missing_config", &path_str, &hint))));
    }
    if !exists && matches!(spec.get("create"), Some(Value::Bool(true))) {
        // python apply_ini has no system_config check
    }
    if !writable_target(&path) {
        return Ok((false, Some(issue("read_only", &path_str, &hint))));
    }
    let original = if exists { read_text_lossy(&path).unwrap_or_default() } else { String::new() };
    let (mut lines, _trailing) = split_lines(&original.replace("\r\n", "\n"));
    // saved map init; no_eol condition needs saved emptiness before loop
    let saved_empty_before = {
        let m = record.as_object();
        m.and_then(|o| o.get("ini")).and_then(|v| v.as_object()).and_then(|o| o.get(&path_str)).map(|v| v.as_object().map(|x| x.is_empty()).unwrap_or(false)).unwrap_or(true)
    };
    if exists && !original.is_empty() && !original.ends_with('\n') && saved_empty_before {
        let arr = ensure_arr(record, "no_eol");
        push_unique_str(arr, &path_str);
    }
    for (section, pairs) in &values {
        if !section.is_empty() && section_range(&lines, Some(section)).is_none() {
            let per_file = ensure_obj(record, "ini_sections");
            let arr = per_file.entry(path_str.clone()).or_insert_with(|| Value::Array(Vec::new())).as_array_mut().unwrap();
            push_unique_str(arr, section);
        }
        for (key, value) in pairs {
            let slot = format!("{}\u{1f}{}", section, key);
            let (_, current) = ini_get(&lines, section, key);
            let saved_map = ensure_obj(record, "ini");
            let file_map = saved_map.entry(path_str.clone()).or_insert_with(|| Value::Object(Map::new())).as_object_mut().unwrap();
            if !file_map.contains_key(&slot) {
                let mut info = Map::new();
                info.insert("prev".into(), match &current { Some(v) => Value::String(v.clone()), None => Value::Null });
                info.insert("ours".into(), Value::String(value.clone()));
                file_map.insert(slot.clone(), Value::Object(info));
            } else {
                file_map.get_mut(&slot).and_then(|v| v.as_object_mut()).map(|o| o.insert("ours".into(), Value::String(value.clone())));
            }
            if norm_opt(&current) != norm_opt(&Some(value.clone())) {
                ini_set(&mut lines, section, key, value, &sep);
            }
        }
    }
    {
        let sep_map = ensure_obj(record, "ini_sep");
        sep_map.insert(path_str.clone(), Value::String(sep.clone()));
    }
    if !exists && values.iter().any(|(_, pairs)| !pairs.is_empty()) {
        let arr = ensure_arr(record, "created");
        push_unique_str(arr, &path_str);
    }
    let mut new_text = join_lines(&lines, true);
    let _ = _trailing;
    if original.contains("\r\n") {
        new_text = new_text.replace('\n', "\r\n");
    }
    if new_text != original {
        write_text(&path, &new_text);
        return Ok((true, None));
    }
    Ok((false, None))
}

fn drop_empty_section(lines: &mut Vec<String>, section: &str) {
    let mut idx_found: Option<usize> = None;
    for i in 0..lines.len() {
        if let Some(name) = header_match(&lines[i]) {
            if name == section {
                idx_found = Some(i);
                break;
            }
        }
    }
    let idx = match idx_found { Some(v) => v, None => return };
    let mut end = idx + 1;
    while end < lines.len() && header_match(&lines[end]).is_none() {
        end += 1;
    }
    if lines[idx + 1..end].iter().any(|l| !l.trim().is_empty()) {
        return;
    }
    lines.drain(idx..end);
    if idx > 0 && lines.get(idx - 1).map(|l| l.trim().is_empty()).unwrap_or(false)
        && (idx >= lines.len() || header_match(&lines[idx]).is_some()) {
        lines.remove(idx - 1);
    }
    if idx >= lines.len() {
        while lines.last().map(|l| l.trim().is_empty()).unwrap_or(false) {
            lines.pop();
        }
    }
}

fn undo_ini(path_in: &str, saved: &Value, sep: &str, new_sections: &[String], no_eol: bool, created: bool) -> bool {
    let path = PathBuf::from(path_in);
    if !path.exists() || !writable_target(&path) {
        return false;
    }
    let original = match read_text_lossy(&path) { Ok(t) => t, Err(_) => return false };
    let (mut lines, trailing) = split_lines(&original.replace("\r\n", "\n"));
    if let Some(saved_obj) = saved.as_object() {
        for (slot, info) in saved_obj {
            let parts: Vec<&str> = slot.splitn(2, '\u{1f}').collect();
            if parts.len() != 2 {
                continue;
            }
            let (section, key) = (parts[0], parts[1]);
            let (_, current) = ini_get(&lines, section, key);
            let ours = info.get("ours").and_then(|v| v.as_str()).map(|s| s.to_string());
            if norm_opt(&current) != norm_opt(&ours) {
                continue;
            }
            match info.get("prev") {
                None | Some(Value::Null) => ini_remove(&mut lines, section, key),
                Some(Value::String(prev)) => ini_set(&mut lines, section, key, prev, sep),
                Some(other) => ini_set(&mut lines, section, key, &py_norm_value(other), sep),
            }
        }
    }
    for section in new_sections {
        drop_empty_section(&mut lines, section);
    }
    let mut new_text = join_lines(&lines, trailing);
    if original.contains("\r\n") {
        new_text = new_text.replace('\n', "\r\n");
    }
    new_text = restore_eol(&new_text, no_eol);
    if created && new_text.trim().is_empty() {
        let _ = fs::remove_file(&path);
        return true;
    }
    if new_text != original {
        write_text(&path, &new_text);
        return true;
    }
    false
}

fn json_values(ctx: &Context, spec: &Value, mode: &str) -> AppResult<Vec<(String, Value)>> {
    let mut values: Vec<(String, Value)> = Vec::new();
    let mut set = |values: &mut Vec<(String, Value)>, k: &str, v: Value| {
        if let Some(slot) = values.iter_mut().find(|(kk, _)| kk == k) {
            slot.1 = v;
        } else {
            values.push((k.to_string(), v));
        }
    };
    if let Some(vf) = spec.get("values_from").and_then(|v| v.as_str()).filter(|s| !s.is_empty()) {
        let data = ctx.expand_path(vf, mode).ok().and_then(|p| read_json(&p));
        match data {
            Some(Value::Object(o)) => {
                for (k, v) in o {
                    set(&mut values, &k, v);
                }
            }
            _ => return Err("rendered values are not a JSON object".into()),
        }
    }
    let mut pairs: Vec<(String, Value)> = Vec::new();
    if let Some(obj) = spec.get("values").and_then(|v| v.as_object()) {
        for (k, v) in obj {
            pairs.push((k.clone(), v.clone()));
        }
    }
    let by_mode = spec.get("values_by_mode").and_then(|v| v.as_object());
    if let Some(bm) = by_mode {
        let src = bm.get(mode).or_else(|| bm.get("dark"));
        if let Some(obj) = src.and_then(|v| v.as_object()) {
            for (k, v) in obj {
                pairs.push((k.clone(), v.clone()));
            }
        }
    }
    for (k, v) in pairs {
        let val = if let Value::String(s) = &v {
            Value::String(ctx.expand(s, mode)?)
        } else {
            v.clone()
        };
        set(&mut values, &k, val);
    }
    Ok(values)
}

fn json_indent_of(text: &str) -> String {
    for line in text.lines() {
        let t = line.trim_start();
        if (line.starts_with(' ') || line.starts_with('\t')) && t.starts_with('"') {
            let indent_len = line.len() - t.len();
            return line[..indent_len].to_string();
        }
    }
    "    ".to_string()
}

fn dump_json_file(data: &Value, indent_str: &str) -> String {
    let size = indent_str.len();
    if indent_str.starts_with('\t') {
        // python json.dumps indent can be string; our py_dump uses spaces count.
        // Approximate tabs by converting leading spaces groups — rare; use indent size 1 fallback via manual:
        // py_dump with Some(size) where size==1 for tab char count would emit 1 space per level — wrong but rare.
        // Handle by post-processing: replace leading groups.
        let raw = py_dump(data, Some(1), false, false, 0);
        // convert: lines at level L start with L spaces -> L tabs
        let mut out = String::new();
        for line in raw.lines() {
            let mut spaces = 0;
            while line.as_bytes().get(spaces) == Some(&b' ') {
                spaces += 1;
            }
            out.push_str(&"\t".repeat(spaces));
            out.push_str(&line[spaces..]);
            out.push('\n');
        }
        return out;
    }
    format!("{}\n", py_dump(data, Some(size), false, false, 0))
}

fn json_equal(a: &Value, b: &Value) -> bool {
    a == b
}

fn apply_json(ctx: &Context, spec: &Value, mode: &str, record: &mut Value) -> AppResult<(bool, Option<Value>)> {
    let (path, exists) = resolve_file(ctx, spec, mode)?;
    let path_str = path.display().to_string();
    let values = json_values(ctx, spec, mode)?;
    let mut append_pairs: Vec<(String, Value)> = Vec::new();
    if let Some(obj) = spec.get("append").and_then(|v| v.as_object()) {
        for (k, v) in obj {
            let val = if let Value::String(s) = v { Value::String(ctx.expand(s, mode)?) } else { v.clone() };
            append_pairs.push((k.clone(), val));
        }
    }
    let mut shown = Map::new();
    for (k, v) in &values {
        shown.insert(k.clone(), v.clone());
    }
    for (k, v) in &append_pairs {
        shown.insert(k.clone(), Value::Array(vec![v.clone()]));
    }
    let mut hint = py_dump(&Value::Object(shown.clone()), None, false, false, 0);
    if hint.len() > 300 {
        hint = shown.keys().map(|k| py_escape_str(k, false)).collect::<Vec<_>>().join(", ");
    }
    if !exists {
        if !matches!(spec.get("create"), Some(Value::Bool(true))) {
            return Ok((false, Some(issue("missing_config", &path_str, &hint))));
        }
        if let Some(hidden) = hidden_by_system(ctx, &path) {
            return Ok((false, Some(issue("system_config", &hidden.display().to_string(), &hint))));
        }
    }
    if !writable_target(&path) {
        return Ok((false, Some(issue("read_only", &path_str, &hint))));
    }
    let original = if exists { read_text_lossy(&path).unwrap_or_default() } else { String::new() };
    let mut data: Value = Value::Object(Map::new());
    if !original.trim().is_empty() {
        // Python json.loads would fail on surrogate-escaped text -> manual
        if has_surrogateescape(&original) {
            return Ok((false, Some(issue("manual", &path_str, &hint))));
        }
        match serde_json::from_str::<Value>(&original) {
            Ok(v) if v.is_object() => data = v,
            _ => return Ok((false, Some(issue("manual", &path_str, &hint)))),
        }
    }
    let before = data.clone();
    if exists {
        let jt = ensure_obj(record, "json_text");
        jt.entry(path_str.clone()).or_insert_with(|| Value::String(original.clone()));
    }
    for (key, value) in &values {
        let saved_map = ensure_obj(record, "json");
        let file_map = saved_map.entry(path_str.clone()).or_insert_with(|| Value::Object(Map::new())).as_object_mut().unwrap();
        let had_prev = data.as_object().map(|o| o.contains_key(key)).unwrap_or(false);
        let prev_val = data.get(key).cloned();
        let slot = file_map.entry(key.clone()).or_insert_with(|| {
            let mut m = Map::new();
            if had_prev {
                m.insert("prev".into(), prev_val.clone().unwrap());
            }
            Value::Object(m)
        });
        if let Some(o) = slot.as_object_mut() {
            o.insert("ours".into(), value.clone());
        }
        if let Some(o) = data.as_object_mut() {
            o.insert(key.clone(), value.clone());
        }
    }
    for (key, item) in &append_pairs {
        let current = data.get(key).cloned();
        let had = matches!(&current, Some(Value::Array(a)) if a.iter().any(|x| x == item));
        let missing = current.is_none();
        let saved_map = ensure_obj(record, "json");
        let file_map = saved_map.entry(path_str.clone()).or_insert_with(|| Value::Object(Map::new())).as_object_mut().unwrap();
        let slot_key = format!("+{}", key);
        file_map.entry(slot_key).or_insert_with(|| {
            let mut m = Map::new();
            m.insert("item".into(), item.clone());
            m.insert("had".into(), Value::Bool(had));
            m.insert("missing".into(), Value::Bool(missing));
            Value::Object(m)
        });
        let cur2 = data.get(key).cloned();
        match cur2 {
            None | Some(Value::Null) => {
                if let Some(o) = data.as_object_mut() {
                    o.insert(key.clone(), Value::Array(vec![item.clone()]));
                }
            }
            Some(Value::Array(mut a)) => {
                if !a.iter().any(|x| x == item) {
                    a.push(item.clone());
                    if let Some(o) = data.as_object_mut() {
                        o.insert(key.clone(), Value::Array(a));
                    }
                }
            }
            _ => {}
        }
    }
    if !exists {
        let arr = ensure_arr(record, "created");
        push_unique_str(arr, &path_str);
    }
    if !json_equal(&data, &before) || !exists {
        write_text(&path, &dump_json_file(&data, &json_indent_of(&original)));
        return Ok((true, None));
    }
    Ok((false, None))
}

fn undo_json(path_in: &str, saved: &Value, created: bool, text: Option<String>) -> bool {
    let path = PathBuf::from(path_in);
    if !path.exists() || !writable_target(&path) {
        return false;
    }
    let original = match read_text_lossy(&path) { Ok(t) => t, Err(_) => return false };
    let mut data: Value = if original.trim().is_empty() {
        Value::Object(Map::new())
    } else if has_surrogateescape(&original) {
        return false;
    } else {
        match serde_json::from_str::<Value>(&original) {
            Ok(v) if v.is_object() => v,
            _ => return false,
        }
    };
    let before = data.clone();
    if let Some(saved_obj) = saved.as_object() {
        for (key, info) in saved_obj {
            if let Some(name) = key.strip_prefix('+') {
                let had = info.get("had").and_then(|v| v.as_bool()).unwrap_or(false);
                let missing = info.get("missing").and_then(|v| v.as_bool()).unwrap_or(false);
                let item = info.get("item").cloned();
                if let Some(arr) = data.get_mut(name).and_then(|v| v.as_array_mut()) {
                    if !had {
                        if let Some(pos) = arr.iter().position(|x| Some(x) == item.as_ref()) {
                            arr.remove(pos);
                        }
                        if arr.is_empty() && missing {
                            if let Some(o) = data.as_object_mut() {
                                o.remove(name);
                            }
                        }
                    }
                }
                continue;
            }
            let ours = info.get("ours").cloned();
            if data.get(key).is_none() || ours.as_ref().map(|o| data.get(key) != Some(o)).unwrap_or(false) {
                continue;
            }
            if let Some(prev) = info.get("prev") {
                if let Some(o) = data.as_object_mut() {
                    o.insert(key.clone(), prev.clone());
                }
            } else if info.as_object().map(|o| !o.contains_key("prev")).unwrap_or(false) {
                if let Some(o) = data.as_object_mut() {
                    o.remove(key);
                }
            }
        }
    }
    if created && data.as_object().map(|o| o.is_empty()).unwrap_or(false) {
        let _ = fs::remove_file(&path);
        return true;
    }
    if json_equal(&data, &before) {
        return false;
    }
    let mut restored = dump_json_file(&data, &json_indent_of(&original));
    if let Some(text) = text {
        let parsed: Option<Value> = if text.trim().is_empty() { Some(Value::Object(Map::new())) } else { serde_json::from_str(&text).ok() };
        if parsed.as_ref().map(|p| json_equal(p, &data)).unwrap_or(false) {
            restored = text;
        }
    }
    write_text(&path, &restored);
    true
}

fn theme_installed(ctx: &Context, name: &str) -> bool {
    let mut bases: Vec<PathBuf> = vec![
        ctx.home.join(".themes"),
        ctx.data_home.join("themes"),
        PathBuf::from("/usr/share/themes"),
    ];
    for d in &ctx.data_dirs {
        bases.push(d.join("themes"));
    }
    bases.iter().any(|b| b.join(name).is_dir())
}

fn gsettings_value(ctx: &Context, spec: &Value, mode: &str) -> AppResult<String> {
    let mut value = spec.get("value").cloned().unwrap_or(Value::Null);
    if let Value::Object(o) = &value.clone() {
        value = o.get(mode).or_else(|| o.get("dark")).cloned().unwrap_or(Value::Null);
    }
    ctx.expand(&py_norm_value(&value), mode)
}

fn apply_gsettings(ctx: &Context, spec: &Value, mode: &str, record: &mut Value) -> AppResult<(bool, Option<Value>)> {
    if which(ctx, "gsettings").is_none() {
        return Ok((false, None));
    }
    let schema = spec.get("schema").and_then(|v| v.as_str()).unwrap_or("").to_string();
    let key = spec.get("key").and_then(|v| v.as_str()).unwrap_or("").to_string();
    let value = gsettings_value(ctx, spec, mode)?;
    if matches!(spec.get("requires_theme"), Some(Value::Bool(true))) {
        let name = value.trim_matches(|c| c == '\'' || c == '"');
        if !theme_installed(ctx, name) {
            return Ok((false, Some(issue("no_theme", "", name))));
        }
    }
    let (code, current) = run_quiet(ctx, &["gsettings", "get", &schema, &key], 10);
    if code != 0 {
        return Ok((false, None));
    }
    let slot = format!("{}\u{1f}{}", schema, key);
    {
        let gmap = ensure_obj(record, "gsettings");
        if !gmap.contains_key(&slot) {
            let mut info = Map::new();
            info.insert("prev".into(), Value::String(current.clone()));
            info.insert("ours".into(), Value::String(value.clone()));
            gmap.insert(slot.clone(), Value::Object(info));
        } else if let Some(o) = gmap.get_mut(&slot).and_then(|v| v.as_object_mut()) {
            o.insert("ours".into(), Value::String(value.clone()));
        }
    }
    if current == value {
        return Ok((false, None));
    }
    let (code2, _) = run_quiet(ctx, &["gsettings", "set", &schema, &key, &value], 10);
    Ok((code2 == 0, None))
}

fn sync_color_scheme(ctx: &Context, mode: &str) {
    if which(ctx, "gsettings").is_none() {
        return;
    }
    let value = if mode == "dark" { "'prefer-dark'" } else { "'default'" };
    let (code, current) = run_quiet(ctx, &["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"], 10);
    if code == 0 && current != value {
        let _ = run_quiet(ctx, &["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", value], 10);
    }
}

fn undo_gsettings(ctx: &Context, saved: &Value) -> bool {
    if which(ctx, "gsettings").is_none() {
        return false;
    }
    let mut changed = false;
    if let Some(obj) = saved.as_object() {
        for (slot, info) in obj {
            let parts: Vec<&str> = slot.splitn(2, '\u{1f}').collect();
            if parts.len() != 2 {
                continue;
            }
            let (schema, key) = (parts[0], parts[1]);
            let (code, current) = run_quiet(ctx, &["gsettings", "get", schema, key], 10);
            let ours = info.get("ours").and_then(|v| v.as_str());
            let prev = info.get("prev").and_then(|v| v.as_str());
            if code != 0 || Some(current.as_str()) != ours || prev.is_none() {
                continue;
            }
            if run_quiet(ctx, &["gsettings", "set", schema, key, prev.unwrap()], 10).0 == 0 {
                changed = true;
            }
        }
    }
    changed
}

fn toml_str(value: &str) -> String {
    py_escape_str(value, false)
}

struct Job {
    app: String,
    key: String,
    input: String,
    stage: String,
    dest: PathBuf,
}

fn render(ctx: &Context, jobs: &[Job], stage: &Path) -> AppResult<HashMap<String, String>> {
    if jobs.is_empty() {
        return Ok(HashMap::new());
    }
    if stage.exists() {
        let _ = fs::remove_dir_all(stage);
    }
    fs::create_dir_all(stage).map_err(|e| e.to_string())?;
    let mut config: Vec<String> = vec!["[config]".into(), String::new()];
    for job in jobs {
        config.push(format!("[templates.{}]", toml_str(&job.key)));
        config.push(format!("input_path = {}", toml_str(&job.input)));
        config.push(format!("output_path = {}", toml_str(&job.stage)));
        config.push(String::new());
    }
    let config_path = stage.join("render.toml");
    fs::write(&config_path, config.join("\n")).map_err(|e| e.to_string())?;
    let matugen_bin = which(ctx, &ctx.matugen).map(|p| p.display().to_string()).unwrap_or_else(|| ctx.matugen.clone());
    let (code, message): (i32, String) = {
        let stdout = Command::new(&matugen_bin)
            .args(["-c", &config_path.display().to_string(), "json", &ctx.palette.display().to_string()])
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .stdin(Stdio::null())
            .current_dir(stage)
            .spawn()
            .map(|mut child| {
                let deadline = Instant::now() + Duration::from_secs(60);
                loop {
                    match child.try_wait() {
                        Ok(Some(_)) => break,
                        Ok(None) => {
                            if Instant::now() >= deadline {
                                let _ = child.kill();
                                let _ = child.wait();
                                return (1, "matugen timed out".to_string());
                            }
                            std::thread::sleep(Duration::from_millis(20));
                        }
                        Err(_) => break,
                    }
                }
                match child.wait_with_output() {
                    Ok(o) => {
                        let mut text = String::from_utf8_lossy(&o.stdout).to_string();
                        text.push_str(&String::from_utf8_lossy(&o.stderr));
                        (o.status.code().unwrap_or(1), strip_ansi(&text))
                    }
                    Err(_) => (1, String::new()),
                }
            });
        match stdout {
            Ok(r) => r,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Err("matugen is not installed".into()),
            Err(e) => return Err(e.to_string()),
        }
    };
    let message = message.trim().to_string();
    let mut errors: HashMap<String, String> = HashMap::new();
    let mut app_ids: Vec<String> = jobs.iter().map(|j| j.app.clone()).collect();
    app_ids.sort();
    app_ids.dedup();
    if code != 0 && app_ids.len() > 1 {
        for app_id in &app_ids {
            let sub: Vec<Job> = jobs.iter().filter(|j| &j.app == app_id).map(|j| Job { app: j.app.clone(), key: j.key.clone(), input: j.input.clone(), stage: j.stage.clone(), dest: j.dest.clone() }).collect();
            let sub_stage = stage.join(format!("isolate-{}", app_id));
            match render(ctx, &sub, &sub_stage) {
                Ok(e) => errors.extend(e),
                Err(e) => {
                    errors.insert(app_id.clone(), e);
                }
            }
        }
        return Ok(errors);
    }
    if code != 0 {
        if let Some(first) = jobs.first() {
            errors.insert(first.app.clone(), summarize_error(&message));
        }
    }
    for job in jobs {
        if !errors.contains_key(&job.app) && !Path::new(&job.stage).exists() {
            let s = summarize_error(&message);
            errors.insert(job.app.clone(), if s.is_empty() { "template was not rendered".into() } else { s });
        }
    }
    Ok(errors)
}

fn strip_ansi(s: &str) -> String {
    let mut out = String::new();
    let chars: Vec<char> = s.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        if chars[i] == '\x1b' && i + 1 < chars.len() && chars[i + 1] == '[' {
            let mut j = i + 2;
            while j < chars.len() && chars[j] != 'm' {
                j += 1;
            }
            i = (j + 1).min(chars.len());
            continue;
        }
        out.push(chars[i]);
        i += 1;
    }
    out
}

fn summarize_error(message: &str) -> String {
    let bad_chars = ['│', '╭', '╰', '─', '┬', '┤', '├', '╯', '╮'];
    let mut lines: Vec<String> = Vec::new();
    for l in message.lines() {
        let cleaned: String = l.chars().map(|c| if bad_chars.contains(&c) { ' ' } else { c }).collect();
        let cleaned = cleaned.trim();
        if !cleaned.is_empty() {
            lines.push(cleaned.split_whitespace().collect::<Vec<_>>().join(" "));
        }
    }
    let re_err = regex::Regex::new(r"(?i)error|does not exist|not found|failed|invalid").unwrap();
    let keep: Vec<String> = lines.iter().filter(|l| re_err.is_match(l) && !l.starts_with("Backtrace")).cloned().collect();
    let source: Vec<String> = if !keep.is_empty() { keep } else { lines.iter().skip(lines.len().saturating_sub(2)).cloned().collect() };
    let mut seen: HashSet<String> = HashSet::new();
    let mut uniq: Vec<String> = Vec::new();
    for l in source {
        if seen.insert(l.clone()) {
            uniq.push(l);
        }
    }
    let text = uniq.join("; ");
    text.chars().take(400).collect()
}

fn reload_app(commands: &[String]) {
    for command in commands {
        let mut cmd = Command::new("bash");
        cmd.args(["-c", command])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null());
        cmd.env("PATH", search_path_str());
        #[cfg(unix)]
        {
            use std::os::unix::process::CommandExt;
            unsafe {
                cmd.pre_exec(|| {
                    libc::setsid();
                    Ok(())
                });
            }
        }
        let _ = cmd.spawn();
    }
}

fn spec_active(ctx: &Context, spec: &Value, mode: &str) -> bool {
    check_when(ctx, spec.get("when"), mode).unwrap_or(false)
}

fn str_set(record: &Value, key: &str) -> HashSet<String> {
    match record.get(key) {
        Some(Value::Array(a)) => a.iter().filter_map(|v| v.as_str().map(|s| s.to_string())).collect(),
        _ => HashSet::new(),
    }
}

fn undo_record_ctx(ctx: &Context, record: &Value) -> bool {
    // Full version including gsettings (undo_record above lacks ctx).
    let mut changed = false;
    let created = str_set(record, "created");
    let no_eol = str_set(record, "no_eol");
    let padded = str_set(record, "padded");
    if let Some(lines_map) = record.get("lines").and_then(|v| v.as_object()) {
        for (path, comment) in lines_map {
            if undo_line(comment, path, created.contains(path), no_eol.contains(path), padded.contains(path)) {
                changed = true;
            }
        }
    }
    if let Some(ini_map) = record.get("ini").and_then(|v| v.as_object()) {
        for (path, saved) in ini_map {
            let sep = record.get("ini_sep").and_then(|v| v.get(path)).and_then(|v| v.as_str()).unwrap_or("=").to_string();
            let sections: Vec<String> = record.get("ini_sections").and_then(|v| v.get(path)).and_then(|v| v.as_array()).map(|a| a.iter().filter_map(|x| x.as_str().map(|s| s.to_string())).collect()).unwrap_or_default();
            if undo_ini(path, saved, &sep, &sections, no_eol.contains(path), created.contains(path)) {
                changed = true;
            }
        }
    }
    if let Some(json_map) = record.get("json").and_then(|v| v.as_object()) {
        for (path, saved) in json_map {
            let text = record.get("json_text").and_then(|v| v.get(path)).and_then(|v| v.as_str()).map(|s| s.to_string());
            if undo_json(path, saved, created.contains(path), text) {
                changed = true;
            }
        }
    }
    if let Some(g) = record.get("gsettings") {
        if undo_gsettings(ctx, g) {
            changed = true;
        }
    }
    if let Some(outs) = record.get("outputs").and_then(|v| v.as_array()) {
        for out in outs {
            if let Some(p) = out.as_str() {
                let pb = PathBuf::from(p);
                if pb.is_file() || fs::symlink_metadata(&pb).map(|m| m.file_type().is_symlink()).unwrap_or(false) {
                    if fs::remove_file(&pb).is_ok() {
                        changed = true;
                    }
                }
            }
        }
    }
    changed
}

struct Lock {
    file: fs::File,
}

impl Lock {
    fn new(ctx: &Context) -> AppResult<Lock> {
        fs::create_dir_all(&ctx.work).map_err(|e| e.to_string())?;
        let path = ctx.work.join("apptheme.lock");
        let file = fs::OpenOptions::new().write(true).create(true).truncate(false).open(&path).map_err(|e| e.to_string())?;
        #[cfg(unix)]
        {
            let fd = {
                use std::os::unix::io::AsRawFd;
                file.as_raw_fd()
            };
            let rc = unsafe { libc::flock(fd, libc::LOCK_EX) };
            if rc != 0 {
                return Err("could not lock".into());
            }
        }
        Ok(Lock { file })
    }
}

impl Drop for Lock {
    fn drop(&mut self) {
        #[cfg(unix)]
        {
            use std::os::unix::io::AsRawFd;
            unsafe { libc::flock(self.file.as_raw_fd(), libc::LOCK_UN) };
        }
    }
}

fn palette_mode(ctx: &Context, explicit: Option<&str>) -> String {
    if let Some(m) = explicit {
        if m == "dark" || m == "light" {
            return m.to_string();
        }
    }
    let data = read_json_default(&ctx.palette, Value::Object(Map::new()));
    if let Some(mode) = data.get("mode").and_then(|v| v.as_str()) {
        let lower = mode.to_lowercase();
        if lower == "dark" || lower == "light" {
            return lower;
        }
    }
    let settings = read_json_default(&ctx.settings, Value::Object(Map::new()));
    let mode = settings.get("theme").and_then(|t| t.get("mode")).and_then(|v| v.as_str()).unwrap_or("");
    if mode == "dark" || mode == "light" {
        mode.to_string()
    } else {
        "dark".to_string()
    }
}

fn apply_cmd(ctx: &Context, enabled_override: Option<&[String]>, mode_opt: Option<&str>, force: bool, only: Option<&HashSet<String>>, color_scheme: bool) -> AppResult<Value> {
    let _lock = Lock::new(ctx)?;
    _apply(ctx, enabled_override, mode_opt, force, only, color_scheme)
}

fn _apply(ctx: &Context, enabled_override: Option<&[String]>, mode_opt: Option<&str>, force: bool, only: Option<&HashSet<String>>, color_scheme: bool) -> AppResult<Value> {
    let apps = load_apps(ctx);
    let enabled = enabled_ids(ctx, &apps, enabled_override);
    let mut state = load_state(ctx);
    let mode = palette_mode(ctx, mode_opt);
    let mut results: Map<String, Value> = Map::new();

    // undo previously-applied apps no longer enabled (and not restricted by --only)
    let applied_ids: Vec<String> = state.get("applied").and_then(|v| v.as_object()).map(|o| o.keys().cloned().collect()).unwrap_or_default();
    for app_id in applied_ids {
        if enabled.contains(&app_id) {
            continue;
        }
        if let Some(only_set) = only {
            if !only_set.contains(&app_id) {
                continue;
            }
        }
        let record = state.as_object_mut()
            .and_then(|o| o.get_mut("applied"))
            .and_then(|v| v.as_object_mut())
            .and_then(|o| o.remove(&app_id))
            .unwrap_or(Value::Object(Map::new()));
        if undo_record_ctx(ctx, &record) {
            let reloads: Vec<String> = record.get("reload").and_then(|v| v.as_array()).map(|a| a.iter().filter_map(|x| x.as_str().map(|s| s.to_string())).collect()).unwrap_or_default();
            reload_app(&reloads);
        }
        if let Some(r) = state.as_object_mut().and_then(|o| o.get_mut("results")).and_then(|v| v.as_object_mut()) {
            r.remove(&app_id);
        }
    }

    let palette_bytes: Option<Vec<u8>> = if ctx.palette.is_file() { fs::read(&ctx.palette).ok() } else { None };
    let palette: Option<Value> = palette_bytes.as_ref().and_then(|b| serde_json::from_slice::<Value>(b).ok());
    let palette_ok = palette.as_ref().map(|p| p.is_object() && p.get("colors").map(|c| c.is_object()).unwrap_or(false)).unwrap_or(false);
    if !palette_ok {
        save_state(ctx, &state);
        let mut out = Map::new();
        out.insert("ok".into(), Value::Bool(false));
        out.insert("error".into(), Value::String(if palette_bytes.is_none() { "no_palette".into() } else { "bad_palette".into() }));
        out.insert("apps".into(), Value::Object(results));
        return Ok(Value::Object(out));
    }
    let mut ph_input = palette_bytes.clone().unwrap();
    ph_input.extend_from_slice(mode.as_bytes());
    let palette_hash = sha256_hex(&ph_input);

    let mut targets: Vec<&App> = Vec::new();
    let mut sorted_enabled: Vec<String> = enabled.iter().cloned().collect();
    sorted_enabled.sort();
    for app_id in &sorted_enabled {
        if let Some(only_set) = only {
            if !only_set.contains(app_id) {
                continue;
            }
        }
        match apps.get(app_id) {
            None => continue,
            Some(app) => {
                if let Some(err) = &app.error {
                    let mut r = Map::new();
                    r.insert("ok".into(), Value::Bool(false));
                    r.insert("error".into(), Value::String("invalid".into()));
                    r.insert("detail".into(), Value::String(err.clone()));
                    results.insert(app_id.clone(), Value::Object(r));
                    continue;
                }
                if installed(ctx, app) {
                    targets.push(app);
                }
            }
        }
    }
    if color_scheme && !targets.iter().any(|a| a.id == "gtk") {
        sync_color_scheme(ctx, &mode);
    }

    struct Plan {
        fingerprint: String,
        fresh: bool,
        jobs: Vec<Job>,
    }
    let mut plans: HashMap<String, Plan> = HashMap::new();
    let mut jobs: Vec<Job> = Vec::new();
    let stage = ctx.work.join("stage");

    for app in &targets {
        let outputs: Vec<(usize, PathBuf, PathBuf)>;
        match concrete(ctx, &app.data.get("templates").cloned().unwrap_or(Value::Array(vec![])), &mode) {
            Ok(tpls) => {
                let mut outs: Vec<(usize, PathBuf, PathBuf)> = Vec::new();
                let mut expand_err: Option<String> = None;
                for (index, tpl) in tpls.iter().enumerate() {
                    if spec_active(ctx, tpl, &mode) {
                        let input = tpl.get("input").and_then(|v| v.as_str()).unwrap_or("");
                        match ctx.expand_path(tpl.get("output").and_then(|v| v.as_str()).unwrap_or(""), &mode) {
                            Ok(dest) => outs.push((index, app.dir.join(input), dest)),
                            Err(e) => {
                                expand_err = Some(e);
                                break;
                            }
                        }
                    }
                }
                if let Some(e) = expand_err {
                    let mut r = Map::new();
                    r.insert("ok".into(), Value::Bool(false));
                    r.insert("error".into(), Value::String("invalid".into()));
                    r.insert("detail".into(), Value::String(e));
                    results.insert(app.id.clone(), Value::Object(r));
                    continue;
                }
                outputs = outs;
            }
            Err(e) => {
                let mut r = Map::new();
                r.insert("ok".into(), Value::Bool(false));
                r.insert("error".into(), Value::String("invalid".into()));
                r.insert("detail".into(), Value::String(e));
                results.insert(app.id.clone(), Value::Object(r));
                continue;
            }
        }
        let dest_strs: Vec<String> = outputs.iter().map(|o| o.2.display().to_string()).collect();
        let fp_input = format!("{}{}{}", palette_hash, app.raw_bytes(), py_dump(&Value::Array(dest_strs.iter().map(|s| Value::String(s.clone())).collect()), None, false, true, 0));
        let fingerprint = sha256_hex(fp_input.as_bytes());
        let previous = state.get("applied").and_then(|v| v.get(&app.id)).cloned().unwrap_or(Value::Object(Map::new()));
        let prev_hashes: HashMap<String, String> = previous.get("hashes").and_then(|v| v.as_object()).map(|o| o.iter().filter_map(|(k, v)| v.as_str().map(|s| (k.clone(), s.to_string()))).collect()).unwrap_or_default();
        let fresh = !force
            && previous.get("fingerprint").and_then(|v| v.as_str()) == Some(fingerprint.as_str())
            && outputs.iter().all(|(_, _, dest)| {
                let ds = dest.display().to_string();
                file_hash(dest) == prev_hashes.get(&ds).cloned()
            });
        let mut plan_jobs: Vec<Job> = Vec::new();
        if !fresh {
            for (index, src, dest) in &outputs {
                let job = Job {
                    app: app.id.clone(),
                    key: format!("{}--{}", app.id, index),
                    input: src.display().to_string(),
                    stage: stage.join(&app.id).join(index.to_string()).display().to_string(),
                    dest: dest.clone(),
                };
                jobs.push(Job { app: job.app.clone(), key: job.key.clone(), input: job.input.clone(), stage: job.stage.clone(), dest: job.dest.clone() });
                plan_jobs.push(job);
            }
        }
        plans.insert(app.id.clone(), Plan { fingerprint, fresh, jobs: plan_jobs });
    }

    let errors: HashMap<String, String> = if jobs.is_empty() {
        HashMap::new()
    } else {
        match render(ctx, &jobs, &stage) {
            Ok(e) => e,
            Err(e) => jobs.iter().map(|j| (j.app.clone(), e.clone())).collect(),
        }
    };

    for app in &targets {
        let plan = match plans.get(&app.id) {
            Some(p) => p,
            None => continue,
        };
        if let Some(detail) = errors.get(&app.id) {
            let mut r = Map::new();
            r.insert("ok".into(), Value::Bool(false));
            r.insert("error".into(), Value::String("render".into()));
            r.insert("detail".into(), Value::String(detail.clone()));
            results.insert(app.id.clone(), Value::Object(r));
            continue;
        }
        let mut record: Value = state.get("applied").and_then(|v| v.get(&app.id)).cloned().unwrap_or_else(|| Value::Object(Map::new()));
        if !record.is_object() {
            record = Value::Object(Map::new());
        }
        let mut changed = false;
        let mut out_set: HashSet<String> = record.get("outputs").and_then(|v| v.as_array()).map(|a| a.iter().filter_map(|x| x.as_str().map(|s| s.to_string())).collect()).unwrap_or_default();
        let mut hashes: Map<String, Value> = record.get("hashes").and_then(|v| v.as_object()).cloned().unwrap_or_default();
        let mut write_error: Option<String> = None;
        for job in &plan.jobs {
            let data = match fs::read(&job.stage) {
                Ok(d) => d,
                Err(e) => {
                    write_error = Some(format!("{}: {}", ctx.tilde(&job.dest), e));
                    break;
                }
            };
            let dest_str = job.dest.display().to_string();
            let is_link = fs::symlink_metadata(&job.dest).map(|m| m.file_type().is_symlink()).unwrap_or(false);
            if is_link || file_hash(&job.dest) != Some(sha256_hex(&data)) {
                if let Err(e) = atomic_write(&job.dest, &data, false) {
                    write_error = Some(format!("{}: {}", ctx.tilde(&job.dest), e));
                    break;
                }
                changed = true;
            }
            out_set.insert(dest_str.clone());
            hashes.insert(dest_str.clone(), Value::String(sha256_hex(&data)));
        }
        let mut sorted_outs: Vec<String> = out_set.iter().cloned().collect();
        sorted_outs.sort();
        if let Some(o) = record.as_object_mut() {
            o.insert("outputs".into(), Value::Array(sorted_outs.iter().map(|s| Value::String(s.clone())).collect()));
            o.insert("hashes".into(), Value::Object(hashes.clone()));
        }
        if let Some(we) = write_error {
            if let Some(o) = record.as_object_mut() {
                o.remove("fingerprint");
                o.insert("reload".into(), Value::Array(as_list(app.data.get("reload")).iter().map(|v| Value::String(py_str(v))).collect()));
            }
            let has_any = ["outputs", "lines", "ini", "gsettings", "json"].iter().any(|k| record.get(*k).map(|v| !(v.as_object().map(|o| o.is_empty()).unwrap_or(false)) && !(v.as_array().map(|a| a.is_empty()).unwrap_or(false))).unwrap_or(false));
            if has_any {
                if let Some(ap) = state.as_object_mut().and_then(|o| o.get_mut("applied")).and_then(|v| v.as_object_mut()) {
                    ap.insert(app.id.clone(), record.clone());
                }
            }
            let mut r = Map::new();
            r.insert("ok".into(), Value::Bool(false));
            r.insert("error".into(), Value::String("write".into()));
            r.insert("detail".into(), Value::String(we));
            results.insert(app.id.clone(), Value::Object(r));
            continue;
        }
        let mut issues: Vec<Value> = Vec::new();
        let specs: Vec<Value> = match concrete(ctx, &app.data.get("integrate").cloned().unwrap_or(Value::Array(vec![])), &mode) {
            Ok(s) => s,
            Err(e) => {
                issues.push(issue("failed", "", &e));
                Vec::new()
            }
        };
        for spec in &specs {
            if !spec_active(ctx, spec, &mode) {
                continue;
            }
            let stype = spec.get("type").and_then(|v| v.as_str()).unwrap_or("");
            let res: AppResult<(bool, Option<Value>)> = match stype {
                "line" => apply_line(ctx, spec, &mode, &mut record),
                "ini" => apply_ini(ctx, spec, &mode, &mut record),
                "json" => apply_json(ctx, spec, &mode, &mut record),
                _ => apply_gsettings(ctx, spec, &mode, &mut record),
            };
            let (did, iss) = match res {
                Ok(r) => r,
                Err(e) => (false, Some(issue("failed", "", &e))),
            };
            changed |= did;
            if let Some(i) = iss {
                issues.push(i);
            }
        }
        let reload_list: Vec<Value> = as_list(app.data.get("reload")).iter().map(|v| Value::String(py_str(v))).collect();
        if let Some(o) = record.as_object_mut() {
            o.insert("fingerprint".into(), Value::String(plan.fingerprint.clone()));
            o.insert("reload".into(), Value::Array(reload_list.clone()));
        }
        let reload_cmds: Vec<String> = reload_list.iter().filter_map(|v| v.as_str().map(|s| s.to_string())).collect();
        if let Some(ap) = state.as_object_mut().and_then(|o| o.get_mut("applied")).and_then(|v| v.as_object_mut()) {
            ap.insert(app.id.clone(), record.clone());
        }
        if changed {
            reload_app(&reload_cmds);
        }
        let mut r = Map::new();
        r.insert("ok".into(), Value::Bool(true));
        r.insert("changed".into(), Value::Bool(changed));
        r.insert("issues".into(), Value::Array(issues));
        results.insert(app.id.clone(), Value::Object(r));
    }

    // prune results for disabled apps (respecting --only)
    let result_ids: Vec<String> = state.get("results").and_then(|v| v.as_object()).map(|o| o.keys().cloned().collect()).unwrap_or_default();
    for app_id in result_ids {
        if !enabled.contains(&app_id) {
            if let Some(only_set) = only {
                if only_set.contains(&app_id) {
                    continue;
                }
            }
            if let Some(r) = state.as_object_mut().and_then(|o| o.get_mut("results")).and_then(|v| v.as_object_mut()) {
                r.remove(&app_id);
            }
        }
    }
    if let Some(r) = state.as_object_mut().and_then(|o| o.get_mut("results")).and_then(|v| v.as_object_mut()) {
        for (k, v) in results.clone() {
            r.insert(k, v);
        }
    }
    save_state(ctx, &state);
    let all_ok = results.values().all(|r| r.get("ok") == Some(&Value::Bool(true)));
    let mut out = Map::new();
    out.insert("ok".into(), Value::Bool(all_ok));
    out.insert("mode".into(), Value::String(mode));
    out.insert("apps".into(), Value::Object(results));
    Ok(Value::Object(out))
}

fn undo_cmd(ctx: &Context, ids: &[String]) -> AppResult<Value> {
    let _lock = Lock::new(ctx)?;
    let mut state = load_state(ctx);
    let apps = load_apps(ctx);
    let mut done: Vec<String> = Vec::new();
    for app_id in ids {
        let record = state.as_object_mut()
            .and_then(|o| o.get_mut("applied"))
            .and_then(|v| v.as_object_mut())
            .and_then(|o| o.remove(app_id));
        let record = match record {
            Some(r) => r,
            None => continue,
        };
        if undo_record_ctx(ctx, &record) {
            let reloads: Vec<String> = match apps.get(app_id) {
                Some(app) if app.error.is_none() => as_list(app.data.get("reload")).iter().map(|v| py_str(v)).collect(),
                _ => record.get("reload").and_then(|v| v.as_array()).map(|a| a.iter().filter_map(|x| x.as_str().map(|s| s.to_string())).collect()).unwrap_or_default(),
            };
            reload_app(&reloads);
        }
        if let Some(r) = state.as_object_mut().and_then(|o| o.get_mut("results")).and_then(|v| v.as_object_mut()) {
            r.remove(app_id);
        }
        done.push(app_id.clone());
    }
    save_state(ctx, &state);
    let mut out = Map::new();
    out.insert("ok".into(), Value::Bool(true));
    out.insert("undone".into(), Value::Array(done.iter().map(|s| Value::String(s.clone())).collect()));
    Ok(Value::Object(out))
}

fn list_apps(ctx: &Context) -> AppResult<Value> {
    let apps = load_apps(ctx);
    let enabled = enabled_ids(ctx, &apps, None);
    let state = load_state(ctx);
    let cat_index = |cat: &str| CATEGORIES.iter().position(|c| *c == cat).unwrap_or(CATEGORIES.len());
    let mut sorted: Vec<&App> = apps.values().collect();
    sorted.sort_by(|a, b| {
        let ca = a.data.get("category").and_then(|v| v.as_str()).unwrap_or("");
        let cb = b.data.get("category").and_then(|v| v.as_str()).unwrap_or("");
        cat_index(ca).cmp(&cat_index(cb)).then_with(|| a.name().to_lowercase().cmp(&b.name().to_lowercase()))
    });
    let mut out_apps: Vec<Value> = Vec::new();
    for app in sorted {
        let is_installed = if app.error.is_some() { true } else { installed(ctx, app) };
        let mut outputs: Vec<Value> = Vec::new();
        if app.error.is_none() {
            let templates = concrete(ctx, &app.data.get("templates").cloned().unwrap_or(Value::Array(vec![])), "dark").unwrap_or_default();
            for tpl in &templates {
                if spec_active(ctx, tpl, "dark") {
                    if let Ok(p) = ctx.expand_path(tpl.get("output").and_then(|v| v.as_str()).unwrap_or(""), "dark") {
                        outputs.push(Value::String(ctx.tilde(&p)));
                    }
                }
            }
        }
        let result = state.get("results").and_then(|v| v.get(&app.id)).cloned().unwrap_or(Value::Object(Map::new()));
        let mut issues: Vec<Value> = if enabled.contains(&app.id) {
            result.get("issues").and_then(|v| v.as_array()).cloned().unwrap_or_default()
        } else {
            Vec::new()
        };
        let requires = app.data.get("requires").cloned().unwrap_or(Value::Object(Map::new()));
        if requires.as_object().map(|o| !o.is_empty()).unwrap_or(false) && app.error.is_none() {
            let mut cond = Map::new();
            cond.insert("bin".into(), requires.get("bin").cloned().unwrap_or(Value::Array(vec![])));
            if !check_when(ctx, Some(&Value::Object(cond)), "dark").unwrap_or(false) {
                issues.push(issue("requires", "", requires.get("name").and_then(|v| v.as_str()).unwrap_or("")));
            }
        }
        if let Some(env_obj) = app.data.get("require_env").and_then(|v| v.as_object()) {
            for (var, accepted) in env_obj {
                if let Some(acc) = accepted.as_array() {
                    if !acc.is_empty() {
                        let cur = std::env::var(var).unwrap_or_default();
                        let ok = acc.iter().any(|v| v.as_str() == Some(cur.as_str()));
                        if !ok {
                            issues.push(issue("env", var, &format!("{}={}", var, acc[0].as_str().unwrap_or(""))));
                        }
                    }
                }
            }
        }
        for iss in &mut issues {
            if let Some(o) = iss.as_object_mut() {
                let path = o.get("file").and_then(|v| v.as_str()).unwrap_or("").to_string();
                let disp = if Path::new(&path).is_absolute() { ctx.tilde(Path::new(&path)) } else { path };
                o.insert("display".into(), Value::String(disp));
            }
        }
        let mut error = app.error.clone().unwrap_or_default();
        if error.is_empty() && result.as_object().map(|o| !o.is_empty()).unwrap_or(false) && result.get("ok") != Some(&Value::Bool(true)) {
            error = result.get("detail").and_then(|v| v.as_str()).map(|s| s.to_string())
                .or_else(|| result.get("error").and_then(|v| v.as_str()).map(|s| s.to_string()))
                .unwrap_or_default();
        }
        let category = app.data.get("category").and_then(|v| v.as_str()).unwrap_or("");
        let mut a = Map::new();
        a.insert("id".into(), Value::String(app.id.clone()));
        a.insert("name".into(), Value::String(app.name()));
        a.insert("category".into(), Value::String(if CATEGORIES.contains(&category) { category.to_string() } else { "apps".into() }));
        a.insert("icon".into(), Value::String(app.data.get("icon").and_then(|v| v.as_str()).unwrap_or("").to_string()));
        a.insert("hint".into(), Value::String(app.data.get("hint").and_then(|v| v.as_str()).unwrap_or("").to_string()));
        a.insert("installed".into(), Value::Bool(is_installed));
        a.insert("enabled".into(), Value::Bool(enabled.contains(&app.id)));
        a.insert("default".into(), Value::Bool(matches!(app.data.get("default"), Some(Value::Bool(true))) && app.builtin));
        a.insert("applied".into(), Value::Bool(state.get("applied").and_then(|v| v.as_object()).map(|o| o.contains_key(&app.id)).unwrap_or(false)));
        a.insert("builtin".into(), Value::Bool(app.builtin));
        a.insert("custom".into(), Value::Bool(app.custom));
        a.insert("dir".into(), Value::String(app.dir.display().to_string()));
        a.insert("outputs".into(), Value::Array(outputs));
        a.insert("error".into(), Value::String(error));
        a.insert("issues".into(), Value::Array(issues));
        out_apps.push(Value::Object(a));
    }
    let mut out = Map::new();
    out.insert("ok".into(), Value::Bool(true));
    out.insert("userDir".into(), Value::String(ctx.user_dir.display().to_string()));
    out.insert("apps".into(), Value::Array(out_apps));
    Ok(Value::Object(out))
}

fn copy_tree(src: &Path, dst: &Path) -> AppResult<()> {
    fs::create_dir_all(dst).map_err(|e| e.to_string())?;
    for entry in fs::read_dir(src).map_err(|e| e.to_string())? {
        let entry = entry.map_err(|e| e.to_string())?;
        let from = entry.path();
        let to = dst.join(entry.file_name());
        if from.is_dir() {
            copy_tree(&from, &to)?;
        } else {
            fs::copy(&from, &to).map_err(|e| e.to_string())?;
        }
    }
    Ok(())
}

fn customize(ctx: &Context, app_id: &str) -> AppResult<Value> {
    if !id_ok(app_id) {
        return Err("invalid id".into());
    }
    let target = ctx.user_dir.join(app_id);
    if target.exists() {
        let mut o = Map::new();
        o.insert("ok".into(), Value::Bool(true));
        o.insert("dir".into(), Value::String(target.display().to_string()));
        return Ok(Value::Object(o));
    }
    let source = ctx.builtin_dir.join(app_id);
    if !source.is_dir() {
        return Err("unknown app".into());
    }
    fs::create_dir_all(&ctx.user_dir).map_err(|e| e.to_string())?;
    let tmp = ctx.user_dir.join(format!(".{}.tmp", app_id));
    if tmp.exists() {
        let _ = fs::remove_dir_all(&tmp);
    }
    copy_tree(&source, &tmp)?;
    fn chmod_tree(dir: &Path, is_root: bool) {
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let _ = fs::set_permissions(dir, fs::Permissions::from_mode(0o755));
            if let Ok(rd) = fs::read_dir(dir) {
                for e in rd.flatten() {
                    let p = e.path();
                    if p.is_dir() {
                        chmod_tree(&p, false);
                    } else {
                        let _ = fs::set_permissions(&p, fs::Permissions::from_mode(0o644));
                    }
                }
            }
            let _ = is_root;
        }
    }
    chmod_tree(&tmp, true);
    fs::rename(&tmp, &target).map_err(|e| e.to_string())?;
    let mut o = Map::new();
    o.insert("ok".into(), Value::Bool(true));
    o.insert("dir".into(), Value::String(target.display().to_string()));
    Ok(Value::Object(o))
}

fn reset_cmd(ctx: &Context, app_id: &str) -> AppResult<Value> {
    if !id_ok(app_id) {
        return Err("invalid id".into());
    }
    let target = ctx.user_dir.join(app_id);
    if !target.is_dir() {
        let mut o = Map::new();
        o.insert("ok".into(), Value::Bool(true));
        o.insert("backup".into(), Value::String(String::new()));
        return Ok(Value::Object(o));
    }
    let backup_root = ctx.work.join("backup");
    fs::create_dir_all(&backup_root).map_err(|e| e.to_string())?;
    let ts = {
        let mut tm = std::mem::MaybeUninit::<libc::tm>::uninit();
        let t = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs() as libc::time_t).unwrap_or(0);
        unsafe {
            libc::localtime_r(&t, tm.as_mut_ptr());
            let tm = tm.assume_init();
            format!("{:04}{:02}{:02}-{:02}{:02}{:02}", tm.tm_year + 1900, tm.tm_mon + 1, tm.tm_mday, tm.tm_hour, tm.tm_min, tm.tm_sec)
        }
    };
    let mut backup = backup_root.join(format!("{}-{}", app_id, ts));
    let mut n = 1;
    while backup.exists() {
        backup = backup_root.join(format!("{}-{}-{}", app_id, ts, n));
        n += 1;
    }
    fs::rename(&target, &backup).map_err(|e| e.to_string())?;
    let mut o = Map::new();
    o.insert("ok".into(), Value::Bool(true));
    o.insert("backup".into(), Value::String(backup.display().to_string()));
    Ok(Value::Object(o))
}

fn opt_arg(args: &[String], name: &str) -> Option<String> {
    for a in args {
        if let Some(v) = a.strip_prefix(&format!("{}=", name)) {
            return Some(v.to_string());
        }
    }
    args.windows(2).find(|w| w[0] == name).map(|w| w[1].clone())
}

fn has_flag(args: &[String], name: &str) -> bool {
    args.iter().any(|a| a == name)
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let ctx = Context::new();
    let result: Value = (|| -> AppResult<Value> {
        match args.first().map(|s| s.as_str()) {
            Some("list") => list_apps(&ctx),
            Some("apply") => {
                let enabled: Option<Vec<String>> = opt_arg(&args, "--enabled").map(|v| v.split(',').filter(|s| !s.is_empty()).map(|s| s.to_string()).collect());
                let only: Option<HashSet<String>> = opt_arg(&args, "--only").filter(|s| !s.is_empty()).map(|v| v.split(',').map(|s| s.to_string()).collect());
                let mode = opt_arg(&args, "--mode");
                let force = has_flag(&args, "--force");
                let cs = has_flag(&args, "--sync-color-scheme");
                apply_cmd(&ctx, enabled.as_deref(), mode.as_deref(), force, only.as_ref(), cs)
            }
            Some("undo") => {
                let ids: Vec<String> = args.iter().skip(1).filter(|a| !a.starts_with('-')).cloned().collect();
                undo_cmd(&ctx, &ids)
            }
            Some("customize") => {
                let id = args.get(1).cloned().unwrap_or_default();
                customize(&ctx, &id)
            }
            Some("reset") => {
                let id = args.get(1).cloned().unwrap_or_default();
                reset_cmd(&ctx, &id)
            }
            _ => Err("usage: apptheme <list|apply|undo|customize|reset>".into()),
        }
    })()
    .unwrap_or_else(|e| {
        let mut m = Map::new();
        m.insert("ok".into(), Value::Bool(false));
        m.insert("error".into(), Value::String(e));
        Value::Object(m)
    });
    println!("{}", py_dump(&result, None, false, false, 0));
    std::process::exit(if result.get("ok") == Some(&Value::Bool(false)) { 1 } else { 0 });
}
