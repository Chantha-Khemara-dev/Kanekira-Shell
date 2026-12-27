//! One wallpaper everywhere, changed in realtime (Rust core).
//! Replaces scripts/bin/sync-wallpaper.py (backup: sync-wallpaper.py.bak).
//! Same CLI: --watch | --apply <path> | --resolve-apply | --apply-sddm [--theme T]
//!           --sddm-info | --sddm-style <theme> <style>

use serde_json::{Map, Value};
use std::collections::HashMap;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant, SystemTime};

fn home_dir() -> PathBuf {
    std::env::var("HOME").map(PathBuf::from).unwrap_or_else(|_| {
        let user = std::env::var("USER").unwrap_or_default();
        PathBuf::from(format!("/home/{}", user))
    })
}

struct Paths {
    serp_dir: PathBuf,
    cae_wp: PathBuf,
    cae_link: PathBuf,
    inir_cfg: PathBuf,
    win11_cfg: PathBuf,
    settings: PathBuf,
    stills_dir: PathBuf,
    canonical: PathBuf,
}

fn paths() -> Paths {
    let h = home_dir();
    Paths {
        serp_dir: h.join(".cache/serpantinum/wallpaper"),
        cae_wp: h.join(".local/state/caelestia/wallpaper/path.txt"),
        cae_link: h.join(".local/state/caelestia/wallpaper/current"),
        inir_cfg: h.join(".config/illogical-impulse/config.json"),
        win11_cfg: h.join(".config/serpantinum/win11-config.json"),
        settings: h.join(".config/serpantinum/settings.json"),
        stills_dir: h.join("Pictures/Wallpapers/video-stills"),
        canonical: h.join(".local/state/serpantinum/wallpaper-canonical.txt"),
    }
}

const LOG: &str = "/tmp/sync-wallpaper.log";
const VIDEO_EXTS: [&str; 7] = [".mp4", ".webm", ".mkv", ".avi", ".mov", ".m4v", ".gif"];

fn log(msg: &str) {
    let (h, m, s) = {
        let mut tm = std::mem::MaybeUninit::<libc::tm>::uninit();
        let t = std::time::SystemTime::now()
            .duration_since(SystemTime::UNIX_EPOCH)
            .map(|d| d.as_secs() as libc::time_t)
            .unwrap_or(0);
        unsafe {
            libc::localtime_r(&t, tm.as_mut_ptr());
            let tm = tm.assume_init();
            (tm.tm_hour, tm.tm_min, tm.tm_sec)
        }
    };
    let line = format!("[{:02}:{:02}:{:02}] {}\n", h, m, s, msg);
    let _ = fs::OpenOptions::new().append(true).create(true).open(LOG).map(|mut f| {
        let _ = f.write_all(line.as_bytes());
    });
}

fn clean(p: &str) -> String {
    if p.is_empty() {
        return String::new();
    }
    p.trim().replace("file://", "").trim().to_string()
}

fn is_video(p: &str) -> bool {
    let l = p.to_lowercase();
    VIDEO_EXTS.iter().any(|e| l.ends_with(e))
}

fn read_text(path: &Path) -> String {
    fs::read_to_string(path).unwrap_or_default()
}

fn write_text_atomic(path: &Path, content: &str) -> std::io::Result<()> {
    if let Some(d) = path.parent() {
        if !d.as_os_str().is_empty() {
            fs::create_dir_all(d)?;
        }
    }
    let tmp = PathBuf::from(format!("{}.tmp", path.display()));
    fs::write(&tmp, content)?;
    fs::rename(&tmp, path)
}

fn read_json(path: &Path) -> Value {
    match fs::read_to_string(path).ok().and_then(|s| serde_json::from_str(&s).ok()) {
        Some(Value::Object(_)) => serde_json::from_str(&fs::read_to_string(path).unwrap_or_default()).unwrap_or(Value::Object(Map::new())),
        _ => Value::Object(Map::new()),
    }
}

fn get_str<'a>(v: &'a Value, key: &str) -> &'a str {
    v.get(key).and_then(|x| x.as_str()).unwrap_or("")
}

fn dump_json(path: &Path, data: &Value) -> std::io::Result<()> {
    let s = serde_json::to_string_pretty(data).unwrap_or_default();
    write_text_atomic(path, &format!("{}\n", s))
}

fn sddm_sync_enabled(p: &Paths) -> bool {
    let d = read_json(&p.settings);
    if let Some(sddm) = d.get("sddm") {
        if sddm.is_object() && sddm.get("syncWallpaper").is_some() {
            return sddm["syncWallpaper"].as_bool().unwrap_or(false);
        }
    }
    if d.get("sddmSyncWallpaper").is_some() {
        return d["sddmSyncWallpaper"].as_bool().unwrap_or(false);
    }
    true
}

/// Run a command (stdout/stderr to null), killing it after `timeout`.
/// Returns the exit code, or None on spawn failure/timeout.
fn run_status(args: &[&str], timeout_secs: u64, stdin_data: Option<&[u8]>) -> Option<i32> {
    if args.is_empty() {
        return None;
    }
    let mut cmd = Command::new(args[0]);
    cmd.args(&args[1..])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .stdin(if stdin_data.is_some() { Stdio::piped() } else { Stdio::null() });
    let mut child = cmd.spawn().ok()?;
    if let Some(data) = stdin_data {
        if let Some(mut si) = child.stdin.take() {
            let _ = si.write_all(data);
        }
    }
    let deadline = Instant::now() + Duration::from_secs(timeout_secs.max(1));
    loop {
        match child.try_wait() {
            Ok(Some(s)) => return s.code(),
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
}

fn mtime_secs(path: &Path) -> f64 {
    fs::metadata(path)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok())
        .map(|d| d.as_secs_f64())
        .unwrap_or(0.0)
}

fn md5_of(path: &Path) -> String {
    match fs::read(path) {
        Ok(bytes) => format!("{:x}", md5::compute(&bytes)),
        Err(_) => String::new(),
    }
}

// ---- sources ----

fn serp_files(p: &Paths) -> Vec<PathBuf> {
    let mut out = Vec::new();
    if let Ok(rd) = fs::read_dir(&p.serp_dir) {
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_string();
            if !name.starts_with("current_") || name.ends_with("_name") {
                continue;
            }
            let rest = &name["current_".len()..];
            if rest.contains('.') || rest.contains("search_session") {
                continue;
            }
            out.push(e.path());
        }
    }
    out.sort();
    out
}

fn get_serp(p: &Paths) -> (String, f64) {
    let mut files = serp_files(p);
    files.sort_by(|a, b| {
        let ka = if a.ends_with("current_eDP-1") { 0 } else { 1 };
        let kb = if b.ends_with("current_eDP-1") { 0 } else { 1 };
        ka.cmp(&kb).then(a.cmp(b))
    });
    for f in files {
        let v = clean(&read_text(&f));
        if !v.is_empty() && Path::new(&v).exists() {
            return (v, mtime_secs(&f));
        }
    }
    (String::new(), 0.0)
}

fn get_cae(p: &Paths) -> (String, f64) {
    let v = clean(&read_text(&p.cae_wp));
    if !v.is_empty() && Path::new(&v).exists() {
        (v, mtime_secs(&p.cae_wp))
    } else {
        (String::new(), 0.0)
    }
}

fn inir_wallpaper(d: &Value) -> String {
    let bg = match d.get("background") {
        Some(b) if b.is_object() => b,
        _ => return String::new(),
    };
    if let Some(mons) = bg.get("wallpapersByMonitor").and_then(|m| m.as_array()) {
        for m in mons {
            if get_str(m, "monitor") == "eDP-1" && !get_str(m, "path").is_empty() {
                return clean(get_str(m, "path"));
            }
        }
        if let Some(first) = mons.first() {
            if !get_str(first, "path").is_empty() {
                return clean(get_str(first, "path"));
            }
        }
    }
    clean(get_str(bg, "wallpaperPath"))
}

fn get_inir(p: &Paths) -> (String, f64) {
    if !p.inir_cfg.exists() {
        return (String::new(), 0.0);
    }
    let v = inir_wallpaper(&read_json(&p.inir_cfg));
    if !v.is_empty() && Path::new(&v).exists() {
        (v, mtime_secs(&p.inir_cfg))
    } else {
        (String::new(), 0.0)
    }
}

fn win11_wallpaper(d: &Value) -> String {
    let bg = d.get("background");
    let v = bg.filter(|b| b.is_object()).map(|b| clean(get_str(b, "wallpaperPath"))).unwrap_or_default();
    if !v.is_empty() {
        return v;
    }
    match d.get("waffles").and_then(|w| w.get("background")) {
        Some(waf) if waf.is_object() => clean(get_str(waf, "wallpaperPath")),
        _ => String::new(),
    }
}

fn get_win11(p: &Paths) -> (String, f64) {
    if !p.win11_cfg.exists() {
        return (String::new(), 0.0);
    }
    let v = win11_wallpaper(&read_json(&p.win11_cfg));
    if !v.is_empty() && Path::new(&v).exists() {
        (v, mtime_secs(&p.win11_cfg))
    } else {
        (String::new(), 0.0)
    }
}

fn resolve(p: &Paths) -> String {
    let mut best = String::new();
    let mut best_m = -1.0f64;
    for (_name, (v, m)) in [
        ("serpantinum", get_serp(p)),
        ("caelestia", get_cae(p)),
        ("inir", get_inir(p)),
        ("win11", get_win11(p)),
    ] {
        if !v.is_empty() && m > best_m {
            best = v;
            best_m = m;
        }
    }
    if !best.is_empty() {
        return best;
    }
    clean(&read_text(&p.canonical))
}

fn ensure_still(p: &Paths, video: &str) -> String {
    if video.is_empty() || !Path::new(video).exists() {
        return String::new();
    }
    let _ = fs::create_dir_all(&p.stills_dir);
    let base = Path::new(video)
        .file_stem()
        .map(|s| s.to_string_lossy().to_string())
        .unwrap_or_default();
    let out = p.stills_dir.join(format!("{}.png", base));
    let fresh = out.exists()
        && fs::metadata(&out).map(|m| m.len() > 0).unwrap_or(false)
        && mtime_secs(&out) >= mtime_secs(Path::new(video));
    if fresh {
        return out.to_string_lossy().to_string();
    }
    for seek in [true, false] {
        let mut args: Vec<&str> = vec!["ffmpeg", "-y"];
        if seek {
            args.extend(["-ss", "00:00:02"]);
        }
        args.extend(["-i", video, "-vframes", "1", "-q:v", "2", out.to_str().unwrap_or("")]);
        let _ = run_status(&args, 20, None);
        if out.exists() && fs::metadata(&out).map(|m| m.len() > 0).unwrap_or(false) {
            return out.to_string_lossy().to_string();
        }
    }
    String::new()
}

fn update_awww_cache(image_path: &str) {
    if image_path.is_empty() || !Path::new(image_path).exists() {
        return;
    }
    let alive = run_status(&["awww", "query"], 1, None) == Some(0);
    if alive {
        let _ = run_status(&["awww", "img", "--transition-type", "none", image_path], 2, None);
    }
    let base = home_dir().join(".cache/awww");
    if base.is_dir() {
        let mut stack = vec![base];
        while let Some(dir) = stack.pop() {
            if let Ok(rd) = fs::read_dir(&dir) {
                for e in rd.flatten() {
                    let path = e.path();
                    if path.is_dir() {
                        stack.push(path);
                    } else {
                        let mut data = b"\x00crop:center\x00Lanczos3\x00".to_vec();
                        data.extend_from_slice(image_path.as_bytes());
                        let _ = fs::write(&path, &data);
                    }
                }
            }
        }
    }
}

// ---- tiny INI reader: {section_lower: {key_lower: (key, value)}} ----

type IniMap = HashMap<String, HashMap<String, (String, String)>>;
// Ordered sections as encountered: (section_lower, [(orig_key, value, key_lower)])
type IniOrdered = Vec<(String, Vec<(String, String, String)>)>;

fn parse_ini(path: &Path) -> IniMap {
    let mut sections: IniMap = HashMap::new();
    let mut section = String::new();
    for line in read_text(path).lines() {
        let s = line.trim();
        if s.is_empty() || s.starts_with('#') || s.starts_with(';') {
            continue;
        }
        if s.starts_with('[') {
            if let Some(end) = s.find(']') {
                section = s[1..end].trim().to_lowercase();
                sections.entry(section.clone()).or_default();
                continue;
            }
        }
        if let Some(eq) = s.find('=') {
            let k = s[..eq].trim();
            let v = s[eq + 1..].trim().trim_matches(|c| c == '"' || c == '\'');
            sections
                .entry(section.clone())
                .or_default()
                .insert(k.to_lowercase(), (k.to_string(), v.to_string()));
        }
    }
    sections
}

fn parse_ini_ordered(path: &Path) -> IniOrdered {
    let mut out: IniOrdered = Vec::new();
    let mut section = String::new();
    let ensure = |out: &mut IniOrdered, sec: &str| {
        if !out.iter().any(|(s, _)| s == sec) {
            out.push((sec.to_string(), Vec::new()));
        }
    };
    ensure(&mut out, &section);
    for line in read_text(path).lines() {
        let s = line.trim();
        if s.is_empty() || s.starts_with('#') || s.starts_with(';') {
            continue;
        }
        if s.starts_with('[') {
            if let Some(end) = s.find(']') {
                section = s[1..end].trim().to_lowercase();
                ensure(&mut out, &section);
                continue;
            }
        }
        if let Some(eq) = s.find('=') {
            let k = s[..eq].trim();
            let v = s[eq + 1..].trim().trim_matches(|c| c == '"' || c == '\'');
            ensure(&mut out, &section);
            if let Some((_, kv)) = out.iter_mut().find(|(s2, _)| *s2 == section) {
                kv.push((k.to_string(), v.to_string(), k.to_lowercase()));
            }
        }
    }
    out
}

fn ini_get(sections: &IniMap, section: &str, key: &str) -> String {
    sections
        .get(&section.to_lowercase())
        .and_then(|m| m.get(&key.to_lowercase()))
        .map(|(_, v)| v.clone())
        .unwrap_or_default()
}

const THEME_ROOTS: [&str; 2] = ["/usr/share/sddm/themes", "/usr/local/share/sddm/themes"];

fn sddm_current_theme() -> String {
    let mut confs: Vec<PathBuf> = vec![PathBuf::from("/etc/sddm.conf")];
    if let Ok(rd) = fs::read_dir("/etc/sddm.conf.d") {
        let mut names: Vec<String> = rd
            .flatten()
            .map(|e| e.file_name().to_string_lossy().to_string())
            .filter(|n| n.ends_with(".conf"))
            .collect();
        names.sort();
        for n in names {
            confs.push(PathBuf::from(format!("/etc/sddm.conf.d/{}", n)));
        }
    }
    let mut theme = String::new();
    for conf in confs {
        let v = ini_get(&parse_ini(&conf), "Theme", "Current");
        if !v.is_empty() {
            theme = v.trim().to_string();
        }
    }
    theme
}

fn repo_root() -> PathBuf {
    // exe is <repo>/scripts/bin/sync-wallpaper; walk ancestors so a binary
    // built/run from scripts/rust/<crate>/target still finds the vendored tree.
    let exe = std::env::current_exe().unwrap_or_default();
    let mut dir = exe.parent().map(|p| p.to_path_buf());
    while let Some(d) = dir {
        if d.join("config/sddm/themes").is_dir() {
            return d;
        }
        dir = d.parent().map(|p| p.to_path_buf());
    }
    // Python semantics fallback: two levels above scripts/bin
    exe.parent()
        .and_then(|b| b.parent())
        .and_then(|s| s.parent())
        .map(|r| r.to_path_buf())
        .unwrap_or_default()
}

fn theme_dir(name: &str) -> String {
    if name.is_empty() {
        return String::new();
    }
    for root in THEME_ROOTS {
        let d = format!("{}/{}", root, name);
        if Path::new(&d).is_dir() {
            return d;
        }
    }
    let d = repo_root().join("config/sddm/themes").join(name);
    if d.is_dir() {
        d.to_string_lossy().to_string()
    } else {
        String::new()
    }
}

fn valid_theme_dir(d: &str) -> bool {
    Path::new(d).is_dir()
        && ["metadata.desktop", "theme.conf", "Main.qml"]
            .iter()
            .any(|f| Path::new(d).join(f).exists())
}

fn vendored_themes() -> Vec<String> {
    let cand = repo_root().join("config/sddm/themes");
    let mut out = Vec::new();
    if let Ok(rd) = fs::read_dir(&cand) {
        for e in rd.flatten() {
            if e.path().is_dir() {
                out.push(e.file_name().to_string_lossy().to_string());
            }
        }
    }
    out
}

fn list_sddm_themes() -> Vec<(String, String)> {
    // (name, dir) in Python dict insertion order
    let mut seen: Vec<(String, String)> = Vec::new();
    for root in ["/usr/local/share/sddm/themes", "/usr/share/sddm/themes"] {
        if let Ok(rd) = fs::read_dir(root) {
            let mut names: Vec<String> = rd.flatten().map(|e| e.file_name().to_string_lossy().to_string()).collect();
            names.sort();
            for name in names {
                let d = format!("{}/{}", root, name);
                if valid_theme_dir(&d) && !seen.iter().any(|(n, _)| *n == name) {
                    seen.push((name, d));
                }
            }
        }
    }
    for name in vendored_themes() {
        let d = theme_dir(&name);
        if !d.is_empty() && !seen.iter().any(|(n, _)| *n == name) {
            seen.push((name, d));
        }
    }
    seen
}

const BG_KEYS: [&str; 7] = [
    "background",
    "defaultbackground",
    "backgroundimage",
    "backgroundvideo",
    "videobackground",
    "video",
    "wallpapervideo",
];

fn theme_conf_values(tdir: &str) -> HashMap<String, String> {
    let mut merged: HashMap<String, String> = HashMap::new();
    for fname in ["theme.conf", "theme.conf.user"] {
        let parsed = parse_ini(&Path::new(tdir).join(fname));
        if let Some(general) = parsed.get("general") {
            for (lk, (_, v)) in general {
                merged.insert(lk.clone(), v.clone());
            }
        }
    }
    merged
}

fn theme_background(name: &str) -> String {
    let tdir = theme_dir(name);
    if tdir.is_empty() {
        return String::new();
    }
    let vals = theme_conf_values(&tdir);
    for key in ["background", "defaultbackground", "backgroundimage"] {
        let v = vals.get(key).cloned().unwrap_or_default();
        if !v.is_empty() {
            return if Path::new(&v).is_absolute() {
                v
            } else {
                format!("{}/{}", tdir, v)
            };
        }
    }
    for cand in [
        "assets/background.png",
        "assets/background.jpg",
        "background.png",
        "background.jpg",
        "background.jpeg",
    ] {
        let p = format!("{}/{}", tdir, cand);
        if Path::new(&p).exists() {
            return p;
        }
    }
    String::new()
}

fn theme_metadata(name: &str) -> HashMap<String, String> {
    let mut plain: HashMap<String, String> = HashMap::new();
    let collect = |path: PathBuf, plain: &mut HashMap<String, String>| {
        for (_sec, kv) in parse_ini_ordered(&path) {
            let _ = kv;
        }
        // Python iterates meta.values() (sections in file order)
        for (_sec, pairs) in parse_ini_ordered(&path) {
            for (k2, v, lk) in pairs {
                let _ = k2;
                if !lk.contains('[') {
                    plain.entry(lk).or_insert(v);
                }
            }
        }
    };
    collect(Path::new(&theme_dir(name)).join("metadata.desktop"), &mut plain);
    if plain.get("name").map(|s| s.is_empty()).unwrap_or(true) {
        collect(Path::new(&theme_dir(name)).join("theme.conf"), &mut plain);
    }
    let mut out = HashMap::new();
    for k in ["name", "description", "author", "version", "type", "mainscript", "website"] {
        out.insert(k.to_string(), plain.get(k).cloned().unwrap_or_default());
    }
    out
}

fn theme_conf_summary(name: &str) -> HashMap<String, String> {
    let vals = theme_conf_values(&theme_dir(name));
    let mut keep = HashMap::new();
    for (lk, v) in vals {
        if BG_KEYS.contains(&lk.as_str())
            || lk.contains("color")
            || lk.starts_with("iris")
            || ["appearance", "blurred", "blur", "blurradius", "font", "fontfamily"].contains(&lk.as_str())
        {
            keep.insert(lk, v);
        }
    }
    keep
}

fn sddm_bg_path(theme: Option<&str>) -> String {
    let t = theme.map(|s| s.to_string()).unwrap_or_else(sddm_current_theme);
    theme_background(&t)
}

fn copy_file_fallback(src: &str, dst: &str) -> bool {
    if let Some(d) = Path::new(dst).parent() {
        let _ = fs::create_dir_all(d);
    }
    let tmp = format!("{}.tmp", dst);
    if fs::copy(src, &tmp).is_ok() && fs::rename(&tmp, dst).is_ok() {
        return true;
    }
    // Root-owned theme installs: passwordless sudo only, never prompt.
    if run_status(&["sudo", "-n", "cp", src, &tmp], 15, None) == Some(0) {
        return run_status(&["sudo", "-n", "mv", &tmp, dst], 15, None) == Some(0);
    }
    false
}

fn write_text_fallback(path: &str, content: &str) -> bool {
    if write_text_atomic(Path::new(path), content).is_ok() {
        return true;
    }
    if let Some(d) = Path::new(path).parent() {
        let _ = fs::create_dir_all(d);
    }
    let tmp = format!("{}.tmp", path);
    if run_status(&["sudo", "-n", "tee", &tmp], 15, Some(content.as_bytes())) == Some(0) {
        return run_status(&["sudo", "-n", "mv", &tmp, path], 15, None) == Some(0);
    }
    false
}

#[cfg(unix)]
fn ensure_readable(path: &str) {
    use std::os::unix::fs::PermissionsExt;
    if fs::set_permissions(path, fs::Permissions::from_mode(0o644)).is_err() {
        let _ = run_status(&["sudo", "-n", "chmod", "644", path], 10, None);
    }
}
#[cfg(not(unix))]
fn ensure_readable(_path: &str) {}

fn write_theme_conf_user(tdir: &str, updates: &[(String, String)]) -> bool {
    let path = format!("{}/theme.conf.user", tdir);
    let existing = parse_ini_ordered(Path::new(&path));
    // [General] merged: existing original keys, updates replace by key (Python: dict by original key)
    let mut general: Vec<(String, String)> = Vec::new();
    for (sec, kv) in &existing {
        if sec == "general" {
            for (k, v, _lk) in kv {
                general.push((k.clone(), v.clone()));
            }
        }
    }
    for (k, v) in updates {
        if let Some(slot) = general.iter_mut().find(|(k2, _)| k2 == k) {
            slot.1 = v.clone();
        } else {
            general.push((k.clone(), v.clone()));
        }
    }
    let mut lines: Vec<String> = Vec::new();
    let mut written_general = false;
    if existing.is_empty() {
        // Python: parse of missing file -> {}; general section not written -> prepended below.
    }
    for (sec, kv) in &existing {
        if sec == "general" {
            written_general = true;
            lines.push("[General]".to_string());
            for (k, v) in &general {
                lines.push(format!("{}={}", k, v));
            }
        } else {
            lines.push(format!("[{}]", sec));
            for (k, v, _lk) in kv {
                lines.push(format!("{}={}", k, v));
            }
        }
    }
    if !written_general {
        let mut pre = vec!["[General]".to_string()];
        for (k, v) in &general {
            pre.push(format!("{}={}", k, v));
        }
        pre.extend(lines);
        lines = pre;
    }
    write_text_fallback(&path, &format!("{}\n", lines.join("\n")))
}

const PIXEL_STYLES: [&str; 4] = ["classic", "cover", "frame", "lens"];

fn theme_supported_styles(name: &str) -> Vec<String> {
    let tdir = theme_dir(name);
    if tdir.is_empty() {
        return Vec::new();
    }
    if theme_conf_values(&tdir).contains_key("appearance") {
        return PIXEL_STYLES.iter().map(|s| s.to_string()).collect();
    }
    let main = read_text(&Path::new(&tdir).join("Main.qml"));
    if main.contains("irisStyles") || main.contains("LoginLens") {
        return PIXEL_STYLES.iter().map(|s| s.to_string()).collect();
    }
    Vec::new()
}

fn set_sddm_style(theme: &str, style: &str) -> bool {
    let style_l = style.trim().to_lowercase();
    if !PIXEL_STYLES.contains(&style_l.as_str()) {
        return false;
    }
    let tdir = theme_dir(theme);
    if tdir.is_empty() || !theme_supported_styles(theme).iter().any(|s| *s == style_l) {
        log(&format!("WARN SDDM style {} not supported by theme {}", style_l, theme));
        return false;
    }
    let mut updates: Vec<(String, String)> = vec![(
        "appearance".to_string(),
        if style_l == "classic" { "classic".into() } else { "iris".into() },
    )];
    if style_l != "classic" {
        updates.push(("irisLoginStyle".to_string(), style_l.clone()));
    }
    if !write_theme_conf_user(&tdir, &updates) {
        log(&format!("WARN could not write SDDM style to {}/theme.conf.user", tdir));
        return false;
    }
    ensure_readable(&format!("{}/theme.conf.user", tdir));
    log(&format!("SDDM style theme={} style={} ok=True", theme, style_l));
    true
}

fn sddm_source(p: &Paths, wp: &str) -> String {
    if !wp.is_empty() && is_video(wp) {
        let still = ensure_still(p, wp);
        if !still.is_empty() {
            return still;
        }
    }
    wp.to_string()
}

fn rel_path(path: &str, base: &str) -> String {
    // os.path.relpath equivalent for paths inside base (common case)
    let path = Path::new(path);
    let base = Path::new(base);
    let pc: Vec<_> = path.components().collect();
    let bc: Vec<_> = base.components().collect();
    let mut i = 0;
    while i < pc.len() && i < bc.len() && pc[i] == bc[i] {
        i += 1;
    }
    let mut parts: Vec<String> = Vec::new();
    for _ in i..bc.len() {
        parts.push("..".to_string());
    }
    for c in &pc[i..] {
        parts.push(c.as_os_str().to_string_lossy().to_string());
    }
    if parts.is_empty() {
        ".".to_string()
    } else {
        parts.join("/")
    }
}

fn apply_to_sddm(p: &Paths, wp: &str, force: bool, theme: Option<&str>) -> bool {
    if wp.is_empty() || !Path::new(wp).exists() {
        return false;
    }
    let name = theme.map(|s| s.to_string()).unwrap_or_else(sddm_current_theme);
    if name.is_empty() {
        return false;
    }
    if !force && !sddm_sync_enabled(p) {
        return false;
    }
    let tdir = theme_dir(&name);
    if tdir.is_empty() {
        log(&format!("WARN SDDM theme dir missing for {}", name));
        return false;
    }
    if !valid_theme_dir(&tdir) {
        log(&format!("WARN SDDM theme {} has no metadata/theme.conf/Main.qml", name));
        return false;
    }
    let src = sddm_source(p, wp);
    if src.is_empty() || !Path::new(&src).exists() {
        return false;
    }
    let mut dst = theme_background(&name);
    if dst.is_empty() {
        dst = format!("{}/assets/background.png", tdir);
    }
    let inside = {
        let a = Path::new(&dst);
        let b = Path::new(&tdir);
        a.starts_with(b)
    };
    if !inside {
        let ext = Path::new(&src)
            .extension()
            .map(|e| format!(".{}", e.to_string_lossy().to_lowercase()))
            .unwrap_or_else(|| ".png".to_string());
        dst = format!("{}/assets/background{}", tdir, ext);
    }
    let same = Path::new(&dst).exists()
        && fs::metadata(&dst).map(|m| m.len()).unwrap_or(0) == fs::metadata(&src).map(|m| m.len()).unwrap_or(0)
        && !md5_of(Path::new(&dst)).is_empty()
        && md5_of(Path::new(&dst)) == md5_of(Path::new(&src));
    let ok = if same { true } else { copy_file_fallback(&src, &dst) };
    if !ok {
        log(&format!("WARN could not write SDDM background {}", dst));
        return false;
    }
    ensure_readable(&dst);

    let mut updates: Vec<(String, String)> = vec![("background".to_string(), rel_path(&dst, &tdir))];
    let vals = theme_conf_values(&tdir);
    let video_keys: Vec<&str> = ["backgroundvideo", "videobackground", "video", "wallpapervideo"]
        .iter()
        .filter(|k| vals.contains_key(**k))
        .cloned()
        .collect();
    if is_video(wp) && !video_keys.is_empty() {
        let ext = Path::new(wp)
            .extension()
            .map(|e| format!(".{}", e.to_string_lossy().to_lowercase()))
            .unwrap_or_default();
        let vdst = format!("{}/assets/background{}", tdir, ext);
        if copy_file_fallback(wp, &vdst) {
            ensure_readable(&vdst);
            let vrel = rel_path(&vdst, &tdir);
            for k in video_keys {
                updates.push((k.to_string(), vrel.clone()));
            }
        }
    }
    if !write_theme_conf_user(&tdir, &updates) {
        log(&format!("WARN could not write {}/theme.conf.user", tdir));
        return false;
    }
    update_awww_cache(&src);
    true
}

fn apply(p: &Paths, wp_in: &str, force_sddm: bool) -> bool {
    let wp = clean(wp_in);
    if wp.is_empty() || !Path::new(&wp).exists() {
        return false;
    }
    let mut changed = false;

    // Serpantinum: every monitor the same single wallpaper.
    let mut files = serp_files(p);
    if files.is_empty() {
        files = vec![p.serp_dir.join("current_eDP-1")];
    }
    for f in &files {
        if clean(&read_text(f)) != wp {
            let name_file = PathBuf::from(format!("{}_name", f.display()));
            let base = Path::new(&wp)
                .file_name()
                .map(|s| s.to_string_lossy().to_string())
                .unwrap_or_default();
            match write_text_atomic(f, &format!("{}\n", wp)).and_then(|_| write_text_atomic(&name_file, &format!("{}\n", base))) {
                Ok(()) => changed = true,
                Err(e) => log(&format!("WARN serp write {}: {}", f.display(), e)),
            }
        }
    }

    // Caelestia
    match (|| -> Result<(), String> {
        if clean(&read_text(&p.cae_wp)) != wp {
            write_text_atomic(&p.cae_wp, &format!("{}\n", wp)).map_err(|e| e.to_string())?;
            changed = true;
        }
        let is_link = fs::symlink_metadata(&p.cae_link).map(|m| m.file_type().is_symlink()).unwrap_or(false);
        if is_link || !p.cae_link.exists() {
            if is_link {
                let _ = fs::remove_file(&p.cae_link);
            }
            #[cfg(unix)]
            let _ = std::os::unix::fs::symlink(&wp, &p.cae_link);
        }
        Ok(())
    })() {
        Err(e) => log(&format!("WARN caelestia write: {}", e)),
        Ok(()) => {}
    }

    // iNiR / iRiS (only when the separate install exists)
    if p.inir_cfg.exists() {
        match (|| -> Result<(), String> {
            let mut d = read_json(&p.inir_cfg);
            let mut dirty = false;
            if let Some(bg) = d.get_mut("background").filter(|b| b.is_object()) {
                if clean(get_str(bg, "wallpaperPath")) != wp {
                    bg.as_object_mut().unwrap().insert("wallpaperPath".into(), Value::String(wp.clone()));
                    dirty = true;
                }
                if let Some(mons) = bg.get_mut("wallpapersByMonitor").and_then(|m| m.as_array_mut()) {
                    for m in mons.iter_mut() {
                        if m.is_object() && clean(get_str(m, "path")) != wp {
                            m.as_object_mut().unwrap().insert("path".into(), Value::String(wp.clone()));
                            dirty = true;
                        }
                    }
                }
            }
            if dirty {
                dump_json(&p.inir_cfg, &d).map_err(|e| e.to_string())?;
                changed = true;
            }
            Ok(())
        })() {
            Err(e) => log(&format!("WARN inir write: {}", e)),
            Ok(()) => {}
        }
    }

    // Win11 mode config
    if p.win11_cfg.exists() {
        match (|| -> Result<(), String> {
            let mut d = read_json(&p.win11_cfg);
            let mut dirty = false;
            if let Some(bg) = d.get_mut("background").filter(|b| b.is_object()) {
                if clean(get_str(bg, "wallpaperPath")) != wp {
                    bg.as_object_mut().unwrap().insert("wallpaperPath".into(), Value::String(wp.clone()));
                    dirty = true;
                }
                if let Some(mons) = bg.get_mut("wallpapersByMonitor").and_then(|m| m.as_array_mut()) {
                    for m in mons.iter_mut() {
                        if m.is_object() && clean(get_str(m, "path")) != wp {
                            m.as_object_mut().unwrap().insert("path".into(), Value::String(wp.clone()));
                            dirty = true;
                        }
                    }
                }
                if let Some(bd) = bg.get_mut("backdrop").filter(|b| b.is_object()) {
                    let cur = clean(get_str(bd, "wallpaperPath"));
                    if !cur.is_empty() && cur != wp {
                        bd.as_object_mut().unwrap().insert("wallpaperPath".into(), Value::String(wp.clone()));
                        dirty = true;
                    }
                }
            }
            if let Some(waf) = d.get_mut("waffles").and_then(|w| w.get_mut("background")).filter(|b| b.is_object()) {
                if clean(get_str(waf, "wallpaperPath")) != wp {
                    waf.as_object_mut().unwrap().insert("wallpaperPath".into(), Value::String(wp.clone()));
                    dirty = true;
                }
            }
            if dirty {
                dump_json(&p.win11_cfg, &d).map_err(|e| e.to_string())?;
                changed = true;
            }
            Ok(())
        })() {
            Err(e) => log(&format!("WARN win11 write: {}", e)),
            Ok(()) => {}
        }
    }

    // Canonical record + SDDM + awww
    if clean(&read_text(&p.canonical)) != wp {
        let _ = write_text_atomic(&p.canonical, &format!("{}\n", wp));
    }
    apply_to_sddm(p, &wp, force_sddm, None);
    log(&format!("APPLIED {}", wp));
    changed
}

fn watch(p: &Paths) {
    let canonical = resolve(p);
    if !canonical.is_empty() {
        apply(p, &canonical, false);
    }
    log("watcher started");
    let mut last = canonical;
    loop {
        std::thread::sleep(Duration::from_secs(2));
        let cand = resolve(p);
        if !cand.is_empty() && cand != last {
            apply(p, &cand, false);
            last = cand;
        } else if !cand.is_empty() {
            last = cand;
        }
    }
}

fn user_face() -> String {
    let user = std::env::var("USER").unwrap_or_default();
    let h = home_dir();
    let cands = [
        if user.is_empty() { String::new() } else { format!("/var/lib/AccountsService/icons/{}", user) },
        h.join(".face.icon").to_string_lossy().to_string(),
        h.join(".face").to_string_lossy().to_string(),
    ];
    for c in cands {
        if !c.is_empty() && Path::new(&c).is_file() {
            return c;
        }
    }
    String::new()
}

fn sddm_info(p: &Paths) -> Value {
    let installed = list_sddm_themes();
    let current = sddm_current_theme();
    let wp = resolve(p);
    let bg = if current.is_empty() { String::new() } else { theme_background(&current) };
    let src = if wp.is_empty() { String::new() } else { sddm_source(p, &wp) };
    let real = |s: &str| fs::canonicalize(s).map(|c| c.to_string_lossy().to_string()).unwrap_or_else(|_| s.to_string());
    let same_path = !wp.is_empty() && !bg.is_empty() && real(&wp) == real(&bg);
    let matches = !src.is_empty()
        && !bg.is_empty()
        && Path::new(&bg).exists()
        && !md5_of(Path::new(&bg)).is_empty()
        && (same_path || md5_of(Path::new(&src)) == md5_of(Path::new(&bg)));
    let mut backgrounds = Map::new();
    let mut confs = Map::new();
    let mut metas = Map::new();
    let mut styles = Map::new();
    let mut names: Vec<String> = Vec::new();
    for (name, _dir) in &installed {
        names.push(name.clone());
        backgrounds.insert(name.clone(), Value::String(theme_background(name)));
        let summary = theme_conf_summary(name);
        let mut sm = Map::new();
        // stable-ish order not required for JSON consumers; sort for determinism
        let mut keys: Vec<&String> = summary.keys().collect();
        keys.sort();
        for k in keys {
            sm.insert(k.clone(), Value::String(summary[k].clone()));
        }
        confs.insert(name.clone(), Value::Object(sm));
        let meta = theme_metadata(name);
        let mut mm = Map::new();
        for k in ["name", "description", "author", "version", "type", "mainscript", "website"] {
            mm.insert(k.to_string(), Value::String(meta.get(k).cloned().unwrap_or_default()));
        }
        metas.insert(name.clone(), Value::Object(mm));
        styles.insert(
            name.clone(),
            Value::Array(theme_supported_styles(name).iter().map(|s| Value::String(s.clone())).collect()),
        );
    }
    let mut sorted_names = names.clone();
    sorted_names.sort();
    let mut out = Map::new();
    out.insert("themes".into(), Value::Array(sorted_names.iter().map(|s| Value::String(s.clone())).collect()));
    out.insert(
        "themeDirs".into(),
        Value::Object(installed.iter().map(|(n, d)| (n.clone(), Value::String(d.clone()))).collect()),
    );
    out.insert("currentTheme".into(), Value::String(current));
    out.insert("sddmBackground".into(), Value::String(bg));
    out.insert("desktopWallpaper".into(), Value::String(wp));
    out.insert("desktopStill".into(), Value::String(src));
    out.insert("sddmMatches".into(), Value::Bool(matches));
    out.insert("userFace".into(), Value::String(user_face()));
    out.insert("syncEnabled".into(), Value::Bool(sddm_sync_enabled(p)));
    out.insert("themeBackgrounds".into(), Value::Object(backgrounds));
    out.insert("themeConf".into(), Value::Object(confs));
    out.insert("themeMeta".into(), Value::Object(metas));
    out.insert("themeStyles".into(), Value::Object(styles));
    Value::Object(out)
}

fn opt_value(args: &[String], flag: &str) -> Option<String> {
    args.windows(2).find(|w| w[0] == flag).map(|w| w[1].clone())
}

fn main() {
    let p = paths();
    let args: Vec<String> = std::env::args().skip(1).collect();
    let has = |f: &str| args.iter().any(|a| a == f);
    if has("--sddm-info") {
        println!("{}", serde_json::to_string(&sddm_info(&p)).unwrap_or_default());
        return;
    }
    if has("--sddm-style") {
        if let Some(i) = args.iter().position(|a| a == "--sddm-style") {
            if i + 2 < args.len() {
                std::process::exit(if set_sddm_style(&args[i + 1], &args[i + 2]) { 0 } else { 1 });
            }
        }
        std::process::exit(2);
    }
    if has("--apply-sddm") {
        let theme = opt_value(&args, "--theme");
        let wp = resolve(&p);
        let ok = !wp.is_empty() && apply_to_sddm(&p, &wp, true, theme.as_deref());
        log(&format!(
            "SDDM forced apply theme={} wp={} ok={}",
            theme.clone().unwrap_or_else(sddm_current_theme),
            wp,
            ok
        ));
        std::process::exit(if ok { 0 } else { 1 });
    }
    if has("--apply") {
        if let Some(i) = args.iter().position(|a| a == "--apply") {
            if i + 1 < args.len() {
                std::process::exit(if apply(&p, &args[i + 1], false) { 0 } else { 1 });
            }
        }
        std::process::exit(2);
    }
    if has("--resolve-apply") || has("--once") {
        let wp = resolve(&p);
        // Python: return 0 if (wp and apply(wp)) or wp else 1
        let ok = !wp.is_empty();
        if ok {
            apply(&p, &wp, false);
        }
        std::process::exit(if ok { 0 } else { 1 });
    }
    // default: watch (--watch or no args)
    watch(&p);
}

