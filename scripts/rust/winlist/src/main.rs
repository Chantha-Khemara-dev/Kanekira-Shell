//! Window-list snapshots for the Alt-Tab switcher and Orbit overview.
//! Replaces the inline `python3 -c` snippets that used to shell out to
//! `niri msg` (twice, sequentially) on every Alt-Tab press / overview open.
//! Same JSON shapes as the Python versions, so the QML UI is unchanged.
//!
//! Usage:
//!   winlist alt    -> JSON array of windows (+ ws_idx on niri, raw
//!                     `hyprctl clients -j` on Hyprland), "[]" on failure
//!   winlist orbit  -> {"wallpaper": path, "workspaces": [...]} for Orbit;
//!                     prints nothing (exit 1) when niri data is unavailable

use serde_json::{json, Map, Value};
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::SystemTime;

fn niri_json(what: &str) -> Option<Value> {
    let out = Command::new("niri").args(["msg", "-j", what]).output().ok()?;
    if !out.status.success() {
        return None;
    }
    serde_json::from_slice(&out.stdout).ok()
}

/// Fetch workspaces + windows concurrently (the Python core did both
/// sequentially inside one interpreter startup).
fn fetch_both() -> Option<(Value, Value)> {
    std::thread::scope(|s| {
        let ws = s.spawn(|| niri_json("workspaces"));
        let wins = s.spawn(|| niri_json("windows"));
        let ws_v = ws.join().ok().flatten();
        let win_v = wins.join().ok().flatten();
        match (ws_v, win_v) {
            (Some(a), Some(b)) => Some((a, b)),
            _ => None,
        }
    })
}

fn key_of(v: &Value) -> String {
    match v {
        Value::Number(n) => n.to_string(),
        Value::String(s) => s.clone(),
        _ => String::new(),
    }
}

fn v_i64(v: &Value, key: &str, default: i64) -> i64 {
    match v.get(key) {
        Some(Value::Number(n)) => n.as_i64().unwrap_or_else(|| n.as_f64().map(|f| f as i64).unwrap_or(default)),
        Some(Value::String(s)) => s.trim().parse::<i64>().unwrap_or(default),
        _ => default,
    }
}

fn v_bool(v: &Value, key: &str) -> bool {
    match v.get(key) {
        Some(Value::Bool(b)) => *b,
        Some(Value::Number(n)) => n.as_i64().map(|i| i != 0).unwrap_or(false),
        Some(Value::String(s)) => !s.is_empty(),
        _ => false,
    }
}

fn v_str(v: &Value, key: &str) -> String {
    v.get(key).and_then(|x| x.as_str()).unwrap_or("").to_string()
}

// ---- alt mode (AltSwitcher clientsProc) ----

fn alt_niri() -> Option<String> {
    let (ws_v, win_v) = fetch_both()?;
    let ws_arr = ws_v.as_array()?;
    let mut ws_map: HashMap<String, Value> = HashMap::new();
    for w in ws_arr {
        if let Some(id) = w.get("id") {
            let idx = w.get("idx").cloned().unwrap_or_else(|| id.clone());
            ws_map.insert(key_of(id), idx);
        }
    }
    let mut out: Vec<Value> = Vec::new();
    for win in win_v.as_array()? {
        let mut obj: Map<String, Value> = match win {
            Value::Object(m) => m.clone(),
            _ => continue,
        };
        let ws_idx = match obj.get("workspace_id") {
            Some(id) => ws_map.get(&key_of(id)).cloned().unwrap_or_else(|| id.clone()),
            None => Value::String(String::new()),
        };
        obj.insert("ws_idx".to_string(), ws_idx);
        out.push(Value::Object(obj));
    }
    serde_json::to_string(&Value::Array(out)).ok()
}

fn newest_hypr_sig() -> Option<String> {
    let mut bases: Vec<PathBuf> = Vec::new();
    if let Ok(uid) = std::env::var("UID") {
        if !uid.is_empty() {
            bases.push(PathBuf::from(format!("/run/user/{}/hypr", uid)));
        }
    }
    if bases.is_empty() {
        if let Ok(rd) = fs::read_dir("/run/user") {
            for e in rd.flatten() {
                bases.push(e.path().join("hypr"));
            }
        }
    }
    let mut best: Option<(SystemTime, String)> = None;
    for base in bases {
        if let Ok(rd) = fs::read_dir(&base) {
            for e in rd.flatten() {
                if e.path().is_dir() {
                    if let Ok(m) = e.metadata().and_then(|m| m.modified()) {
                        let name = e.file_name().to_string_lossy().into_owned();
                        if best.as_ref().map(|(t, _)| m > *t).unwrap_or(true) {
                            best = Some((m, name));
                        }
                    }
                }
            }
        }
    }
    best.map(|(_, n)| n)
}

fn hypr_clients() -> Option<String> {
    let mut cmd = Command::new("hyprctl");
    cmd.args(["clients", "-j"]);
    let sig_missing = std::env::var("HYPRLAND_INSTANCE_SIGNATURE")
        .map(|v| v.is_empty())
        .unwrap_or(true);
    if sig_missing {
        if let Some(sig) = newest_hypr_sig() {
            cmd.env("HYPRLAND_INSTANCE_SIGNATURE", sig);
        }
    }
    let out = cmd.output().ok()?;
    if out.status.success() {
        Some(String::from_utf8_lossy(&out.stdout).into_owned())
    } else {
        None
    }
}

fn mode_alt() {
    let niri = std::env::var_os("NIRI_SOCKET")
        .map(|v| !v.is_empty())
        .unwrap_or(false);
    if niri {
        match alt_niri() {
            Some(s) => print!("{}", s),
            None => print!("[]"),
        }
    } else {
        print!("{}", hypr_clients().unwrap_or_else(|| "[]".to_string()));
    }
}

// ---- orbit mode (OrbitOverview instantProc) ----

fn sorted_entries(dir: &Path) -> Vec<PathBuf> {
    let mut v: Vec<PathBuf> = Vec::new();
    if let Ok(rd) = fs::read_dir(dir) {
        for e in rd.flatten() {
            v.push(e.path());
        }
    }
    v.sort_by(|a, b| a.to_string_lossy().cmp(&b.to_string_lossy()));
    v
}

fn find_wallpaper(home: &Path) -> String {
    let dir = home.join(".cache/serpantinum/wallpaper");
    let entries = sorted_entries(&dir);
    // Phase 1: current_* pointer files hold the active wallpaper path.
    for f in &entries {
        let name = f.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        if !name.starts_with("current_") {
            continue;
        }
        if name.ends_with("_name") || name.ends_with(".png") || name.ends_with(".jpg")
            || name.ends_with(".json") || name.contains("search_session") {
            continue;
        }
        if let Ok(bytes) = fs::read(f) {
            let val = String::from_utf8_lossy(&bytes).trim().to_string();
            if !val.is_empty() && Path::new(&val).is_file() {
                let lower = val.to_lowercase();
                if ![".mp4", ".webm", ".mkv", ".mov"].iter().any(|e| lower.ends_with(e)) {
                    return val;
                }
            }
        }
    }
    // Phase 2: first static image in the cache dir.
    for f in &entries {
        let lower = f.to_string_lossy().to_lowercase();
        if (lower.ends_with(".jpg") || lower.ends_with(".jpeg") || lower.ends_with(".png"))
            && f.is_file()
        {
            return f.display().to_string();
        }
    }
    String::new()
}

fn mode_orbit() -> i32 {
    let (ws_v, win_v) = match fetch_both() {
        Some(p) => p,
        None => return 1,
    };
    let mut ws_arr: Vec<Value> = match ws_v.as_array() {
        Some(a) => a.clone(),
        None => return 1,
    };
    ws_arr.sort_by_key(|w| v_i64(w, "idx", 0));

    let home = std::env::var("HOME").unwrap_or_default();
    let home_p = PathBuf::from(&home);
    let pdir = home_p.join(".cache/serpantinum/window-previews");
    let wp = find_wallpaper(&home_p);

    let mut by_ws: HashMap<String, Vec<Value>> = HashMap::new();
    for w in &ws_arr {
        if let Some(id) = w.get("id") {
            by_ws.entry(key_of(id)).or_default();
        }
    }
    if let Some(wins) = win_v.as_array() {
        for w in wins {
            let wsid = match w.get("workspace_id") {
                Some(v) => v.clone(),
                None => continue,
            };
            let bucket = match by_ws.get_mut(&key_of(&wsid)) {
                Some(b) => b,
                None => continue,
            };
            let id = w.get("id").cloned().unwrap_or(Value::Null);
            let pfile = pdir.join(format!("window-{}.png", key_of(&id)));
            let mut title = v_str(w, "title");
            if title.is_empty() {
                title = v_str(w, "app_id");
            }
            if title.is_empty() {
                title = "Window".to_string();
            }
            bucket.push(json!({
                "id": id,
                "title": title,
                "app_id": v_str(w, "app_id"),
                "is_focused": v_bool(w, "is_focused"),
                "preview": if pfile.exists() { pfile.display().to_string() } else { String::new() },
            }));
        }
    }

    let mut out_ws: Vec<Value> = Vec::new();
    for w in &ws_arr {
        let id = w.get("id").cloned().unwrap_or(Value::Null);
        let windows = by_ws.get(&key_of(&id)).cloned().unwrap_or_default();
        out_ws.push(json!({
            "id": id,
            "idx": w.get("idx").cloned().unwrap_or_else(|| json!(1)),
            "name": v_str(w, "name"),
            "is_active": v_bool(w, "is_active") || v_bool(w, "is_focused"),
            "windows": windows,
        }));
    }

    print!("{}", json!({"wallpaper": wp, "workspaces": out_ws}));
    0
}

// ---- avatar mode (replaces scripts/sync-avatar.py; backup: sync-avatar.py.bak) ----
// Same behaviour: push settings.json general.avatarPath to AccountsService
// via inir's set-avatar.sh only when the picture actually changed.

fn avatar_signature(path: &str) -> String {
    use sha1::{Digest, Sha1};
    use std::io::Read;
    let meta = match fs::metadata(path) {
        Ok(m) => m,
        Err(_) => return String::new(),
    };
    let mtime_ns = meta.modified().ok()
        .and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok())
        .map(|d| d.as_nanos())
        .unwrap_or(0);
    let f = match fs::File::open(path) {
        Ok(f) => f,
        Err(_) => return String::new(),
    };
    let mut h = Sha1::new();
    let mut r = std::io::BufReader::with_capacity(1 << 20, f);
    let mut buf = [0u8; 65536];
    loop {
        match r.read(&mut buf) {
            Ok(0) => break,
            Ok(n) => h.update(&buf[..n]),
            Err(_) => return String::new(),
        }
    }
    let hex: String = h.finalize().iter().map(|b| format!("{:02x}", b)).collect();
    format!("{}|{}|{}|{}", path, mtime_ns, meta.len(), hex)
}

fn mode_avatar() {
    use std::os::unix::fs::PermissionsExt;
    let home = std::env::var("HOME").ok().filter(|s| !s.is_empty())
        .unwrap_or_else(|| format!("/home/{}", std::env::var("USER").unwrap_or_default()));
    let home_p = PathBuf::from(&home);
    let settings = home_p.join(".config/serpantinum/settings.json");
    let set_avatar = home_p.join(".config/quickshell/serpantinum/modes/win11/scripts/accounts/set-avatar.sh");
    let state_file = home_p.join(".local/state/serpantinum/avatar-sync.txt");

    let data: serde_json::Value = match fs::read_to_string(&settings)
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
    {
        Some(v) => v,
        None => return,
    };
    let path = data.get("general")
        .and_then(|g| g.get("avatarPath"))
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .trim()
        .to_string();
    if path.is_empty() || !Path::new(&path).is_file() {
        return;
    }
    let executable = fs::metadata(&set_avatar)
        .map(|m| m.permissions().mode() & 0o111 != 0)
        .unwrap_or(false);
    if !executable {
        return;
    }

    let mut sig = avatar_signature(&path);
    if sig.is_empty() {
        return;
    }
    let old = fs::read_to_string(&state_file)
        .map(|s| s.trim().to_string())
        .unwrap_or_default();
    if old == sig {
        return;
    }

    // Debounce: wait for the file to finish being written/copied.
    std::thread::sleep(std::time::Duration::from_millis(400));
    let sig2 = avatar_signature(&path);
    if sig2 != sig {
        sig = sig2;
        if sig.is_empty() {
            return;
        }
    }

    let mut child = match Command::new(&set_avatar)
        .arg(&path)
        .stdout(std::process::Stdio::piped())
        .stderr(std::process::Stdio::piped())
        .spawn()
    {
        Ok(c) => c,
        Err(_) => return,
    };
    let deadline = std::time::Instant::now() + std::time::Duration::from_secs(90);
    let status = loop {
        match child.try_wait() {
            Ok(Some(s)) => break Some(s),
            Ok(None) => {
                if std::time::Instant::now() >= deadline {
                    let _ = child.kill();
                    break None;
                }
                std::thread::sleep(std::time::Duration::from_millis(100));
            }
            Err(_) => break None,
        }
    };
    let output = child.wait_with_output().ok();
    match (status, &output) {
        (Some(s), _) if s.success() => {}
        (_, Some(o)) => {
            eprint!("{}", String::from_utf8_lossy(&o.stderr));
            return;
        }
        _ => return,
    }

    if let Some(parent) = state_file.parent() {
        let _ = fs::create_dir_all(parent);
    }
    let tmp = PathBuf::from(format!("{}.tmp", state_file.display()));
    if fs::write(&tmp, &sig).is_ok() {
        let _ = fs::rename(&tmp, &state_file);
    }
}

fn main() {
    let mode = std::env::args().nth(1).unwrap_or_default();
    match mode.as_str() {
        "alt" => mode_alt(),
        "orbit" => std::process::exit(mode_orbit()),
        "avatar" => mode_avatar(),
        _ => {
            eprintln!("usage: winlist <alt|orbit|avatar>");
            std::process::exit(2);
        }
    }
}
