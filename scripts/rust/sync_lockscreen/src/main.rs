//! Sync live desktop wallpaper to the lock screen (Rust core).
//! Replaces scripts/bin/sync-lockscreen-wallpaper.py (backup: .py.bak).
//! Same behaviour: one sync() pass merges file/dbus/inir/serpantinum props,
//! the running shell wins, writes ~/.config/kscreenlockerrc on change and
//! refreshes the SDDM greeter image + awww cache.
//! Daemon mode polls watched files every 2s (debounced like the Gio version,
//! which also polled every 30s) instead of Gio monitors + D-Bus signals.
//! Usage: --once (single pass) or no args (daemon).

use serde_json::Value;
use std::collections::HashMap;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant, SystemTime};

fn home() -> PathBuf {
    std::env::var("HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(format!("/home/{}", std::env::var("USER").unwrap_or_default())))
}

struct Paths {
    lock_file: PathBuf,
    desktop_file: PathBuf,
    config_dir: PathBuf,
    inir_config: PathBuf,
    inir_dir: PathBuf,
    serp_dir: PathBuf,
    sddm_bg: PathBuf,
    stills_dir: PathBuf,
}

fn paths() -> Paths {
    let h = home();
    Paths {
        lock_file: h.join(".config/kscreenlockerrc"),
        desktop_file: h.join(".config/plasma-org.kde.plasma.desktop-appletsrc"),
        config_dir: h.join(".config"),
        inir_config: h.join(".config/inir/config.json"),
        inir_dir: h.join(".config/inir"),
        serp_dir: h.join(".cache/serpantinum/wallpaper"),
        sddm_bg: PathBuf::from("/usr/share/sddm/themes/ii-pixel/assets/background.png"),
        stills_dir: h.join("Pictures/Wallpapers/video-stills"),
    }
}

const VIDEO_EXTS: [&str; 5] = [".mp4", ".webm", ".mkv", ".avi", ".mov"];

fn ext_of(p: &str) -> String {
    Path::new(p)
        .extension()
        .map(|e| format!(".{}", e.to_string_lossy().to_lowercase()))
        .unwrap_or_default()
}

fn run_status(args: &[&str], timeout_secs: u64) -> Option<i32> {
    run_output(args, timeout_secs).map(|(c, _, _)| c)
}

fn run_output(args: &[&str], timeout_secs: u64) -> Option<(i32, String, String)> {
    if args.is_empty() {
        return None;
    }
    let mut child = Command::new(args[0])
        .args(&args[1..])
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .stdin(Stdio::null())
        .spawn()
        .ok()?;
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
    Some((
        out.status.code().unwrap_or(-1),
        String::from_utf8_lossy(&out.stdout).to_string(),
        String::from_utf8_lossy(&out.stderr).to_string(),
    ))
}

fn run_null(args: &[&str], timeout_secs: u64) -> Option<i32> {
    if args.is_empty() {
        return None;
    }
    let mut child = Command::new(args[0])
        .args(&args[1..])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .stdin(Stdio::null())
        .spawn()
        .ok()?;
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

fn ensure_still_for_video(p: &Paths, video_url: &str) {
    if video_url.is_empty() {
        return;
    }
    let path = video_url.replace("file://", "");
    if !Path::new(&path).exists() {
        return;
    }
    let _ = fs::create_dir_all(&p.stills_dir);
    let base = Path::new(&path)
        .file_stem()
        .map(|s| s.to_string_lossy().to_string())
        .unwrap_or_default();
    let out = p.stills_dir.join(format!("{}.png", base));
    if !out.exists() || fs::metadata(&out).map(|m| m.len() == 0).unwrap_or(true) {
        let out_s = out.to_string_lossy().to_string();
        let _ = run_null(
            &["ffmpeg", "-y", "-ss", "00:00:02", "-i", &path, "-vframes", "1", "-q:v", "2", &out_s],
            5,
        );
    }
}

fn update_awww_cache(image_path: &str) {
    if image_path.is_empty() || !Path::new(image_path).exists() {
        return;
    }
    let alive = run_status(&["awww", "query"], 1) == Some(0);
    if alive {
        let _ = run_status(&["awww", "img", "--transition-type", "none", image_path], 2);
    }
    let base = home().join(".cache/awww");
    if base.exists() {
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

// configparser-like reader: [(section, [(key_lower, value)])], keys lowercased.
fn parse_configparser(path: &Path) -> Vec<(String, Vec<(String, String)>)> {
    let text = fs::read_to_string(path).unwrap_or_default();
    let mut out: Vec<(String, Vec<(String, String)>)> = Vec::new();
    let mut cur: Option<usize> = None;
    for line in text.lines() {
        let s = line.trim();
        if s.is_empty() || s.starts_with('#') || s.starts_with(';') {
            continue;
        }
        if s.starts_with('[') && s.ends_with(']') {
            let name = s[1..s.len() - 1].to_string();
            out.push((name, Vec::new()));
            cur = Some(out.len() - 1);
            continue;
        }
        if let Some(idx) = cur {
            // delimiter: first '=' or ':' (configparser default)
            let eq = s.find('=');
            let co = s.find(':');
            let pos = match (eq, co) {
                (Some(a), Some(b)) => Some(a.min(b)),
                (Some(a), None) => Some(a),
                (None, Some(b)) => Some(b),
                (None, None) => None,
            };
            if let Some(i) = pos {
                let k = s[..i].trim().to_lowercase();
                let v = s[i + 1..].trim().to_string();
                out[idx].1.push((k, v));
            }
        }
    }
    out
}

fn section_get<'a>(sections: &'a [(String, Vec<(String, String)>)], name: &str) -> Option<&'a [(String, String)]> {
    sections.iter().find(|(s, _)| s == name).map(|(_, kv)| kv.as_slice())
}

fn key_get(kv: &[(String, String)], key: &str) -> String {
    kv.iter().find(|(k, _)| k == key).map(|(_, v)| v.clone()).unwrap_or_default()
}

fn get_wallpaper_from_file(p: &Paths) -> HashMap<String, String> {
    if !p.desktop_file.exists() {
        return HashMap::new();
    }
    let sections = parse_configparser(&p.desktop_file);
    let mut desktop_id: Option<String> = None;
    for (sec, kv) in &sections {
        if sec.starts_with("Containments][")
            && !sec.contains("Wallpaper")
            && !sec.contains("Applets")
            && !sec.contains("General")
        {
            let plugin = key_get(kv, "plugin");
            let formfactor = key_get(kv, "formfactor");
            if plugin == "org.kde.plasma.folder" || formfactor == "0" {
                if let Some(rest) = sec.strip_prefix("Containments][") {
                    desktop_id = Some(rest.trim_end_matches(']').to_string());
                    break;
                }
            }
        }
    }
    let desktop_id = desktop_id.unwrap_or_else(|| "43".to_string());
    let main_name = format!("Containments][{}", desktop_id);
    let main = match section_get(&sections, &main_name) {
        Some(kv) => kv,
        None => return HashMap::new(),
    };
    let plugin_raw = key_get(main, "wallpaperplugin");
    let plugin = if plugin_raw.is_empty() { "org.kde.image".to_string() } else { plugin_raw };
    let mut props: HashMap<String, String> = HashMap::new();
    props.insert("wallpaperPlugin".to_string(), plugin.clone());
    let plugin_sec = format!("Containments][{}][Wallpaper][{}][General", desktop_id, plugin);
    if let Some(kv) = section_get(&sections, &plugin_sec) {
        for (src, dst) in [
            ("image", "Image"),
            ("previewimage", "PreviewImage"),
            ("lastvideo", "LastVideo"),
            ("videourls", "VideoUrls"),
            ("fillmode", "FillMode"),
        ] {
            let v = key_get(kv, src);
            if !v.is_empty() || kv.iter().any(|(k, _)| k == src) {
                props.insert(dst.to_string(), v);
            }
        }
    }
    props
}

fn get_wallpaper_from_dbus() -> Option<HashMap<String, String>> {
    let (code, stdout, _stderr) = run_output(
        &[
            "qdbus6",
            "org.kde.plasmashell",
            "/PlasmaShell",
            "org.kde.PlasmaShell.wallpaper",
            "0",
        ],
        2,
    )?;
    if code != 0 || stdout.trim().is_empty() {
        return None;
    }
    let mut props: HashMap<String, String> = HashMap::new();
    // wallpaperPlugin:\s*(\S+)
    for line in stdout.lines() {
        if let Some(rest) = line.find("wallpaperPlugin:") {
            let v: String = line[rest + "wallpaperPlugin:".len()..]
                .trim_start()
                .chars()
                .take_while(|c| !c.is_whitespace())
                .collect();
            if !v.is_empty() {
                props.insert("wallpaperPlugin".to_string(), v);
            }
            break;
        }
    }
    // (?:^|\n|\s)Image:\s*([^\n]+)
    for line in stdout.lines() {
        let t = line.trim_start();
        if let Some(rest) = t.strip_prefix("Image:") {
            props.insert("Image".to_string(), rest.trim().to_string());
            break;
        }
    }
    for line in stdout.lines() {
        if let Some(i) = line.find(": ") {
            let k = line[..i].trim().to_string();
            let v = line[i + 2..].trim().to_string();
            props.entry(k).or_insert(v);
        }
    }
    Some(props)
}


fn video_urls_json(path: &str) -> String {
    // Python json.dumps([{"filename": path, "enabled": True}]) default separators.
    format!("[{{\"filename\": {}, \"enabled\": true}}]", serde_json::to_string(path).unwrap_or_else(|_| "\"\"".into()))
}

fn props_from_path(path_in: &str) -> Option<HashMap<String, String>> {
    if path_in.is_empty() {
        return None;
    }
    let path = path_in.trim().replace("file://", "");
    if path.is_empty() || !Path::new(&path).exists() {
        return None;
    }
    let is_vid = VIDEO_EXTS.contains(&ext_of(&path).as_str());
    let mut m: HashMap<String, String> = HashMap::new();
    m.insert(
        "wallpaperPlugin".to_string(),
        if is_vid {
            "luisbocanegra.smart.video.wallpaper.reborn".to_string()
        } else {
            "org.kde.image".to_string()
        },
    );
    m.insert("LastVideo".to_string(), if is_vid { path.clone() } else { String::new() });
    m.insert(
        "VideoUrls".to_string(),
        if is_vid {
            video_urls_json(&path)
        } else {
            "[]".to_string()
        },
    );
    m.insert("Image".to_string(), path.clone());
    m.insert("path".to_string(), path);
    m.insert("isVideo".to_string(), if is_vid { "True".to_string() } else { "False".to_string() });
    Some(m)
}

fn is_video_prop(props: &HashMap<String, String>) -> bool {
    props.get("isVideo").map(|v| v == "True").unwrap_or(false)
}

fn get_wallpaper_from_inir(p: &Paths) -> Option<HashMap<String, String>> {
    if !p.inir_config.exists() {
        return None;
    }
    let text = fs::read_to_string(&p.inir_config).ok()?;
    let cfg: Value = serde_json::from_str(&text).ok()?;
    let bg = cfg.get("background").cloned().unwrap_or(Value::Null);
    let mut path = String::new();
    if let Some(mons) = bg.get("wallpapersByMonitor").and_then(|m| m.as_array()) {
        for m in mons {
            if m.get("monitor").and_then(|v| v.as_str()) == Some("eDP-1") {
                if let Some(v) = m.get("path").and_then(|v| v.as_str()) {
                    if !v.is_empty() {
                        path = v.to_string();
                        break;
                    }
                }
            }
        }
        if path.is_empty() {
            if let Some(first) = mons.first() {
                if let Some(v) = first.get("path").and_then(|v| v.as_str()) {
                    if !v.is_empty() {
                        path = v.to_string();
                    }
                }
            }
        }
    }
    if path.is_empty() {
        path = bg.get("wallpaperPath").and_then(|v| v.as_str()).unwrap_or("").to_string();
    }
    if path.is_empty() {
        return None;
    }
    props_from_path(&path)
}

fn get_wallpaper_from_serpantinum(p: &Paths) -> Option<HashMap<String, String>> {
    if !p.serp_dir.is_dir() {
        return None;
    }
    let mut names: Vec<String> = Vec::new();
    if let Ok(rd) = fs::read_dir(&p.serp_dir) {
        for e in rd.flatten() {
            let n = e.file_name().to_string_lossy().to_string();
            if n.starts_with("current_") && !n.ends_with("_name") && !n["current_".len()..].contains('.') {
                names.push(n);
            }
        }
    }
    names.sort_by_key(|n| (if n == "current_eDP-1" { 0 } else { 1 }, n.clone()));
    for name in names {
        let text = fs::read_to_string(p.serp_dir.join(&name)).unwrap_or_default();
        if let Some(props) = props_from_path(text.trim()) {
            return Some(props);
        }
    }
    None
}

fn apply_wallpaper_to_login(p: &Paths, props: &HashMap<String, String>) {
    let wp_path = props
        .get("path")
        .cloned()
        .filter(|s| !s.is_empty())
        .or_else(|| props.get("Image").cloned())
        .unwrap_or_default();
    if wp_path.is_empty() || !Path::new(&wp_path).exists() {
        return;
    }
    let mut target_image = wp_path.clone();
    if is_video_prop(props) {
        ensure_still_for_video(p, &wp_path);
        let base = Path::new(&wp_path)
            .file_stem()
            .map(|s| s.to_string_lossy().to_string())
            .unwrap_or_default();
        let still = p.stills_dir.join(format!("{}.png", base));
        if still.exists() && fs::metadata(&still).map(|m| m.len() > 0).unwrap_or(false) {
            target_image = still.to_string_lossy().to_string();
        }
    }
    if let Some(bg_dir) = p.sddm_bg.parent() {
        if bg_dir.is_dir() {
            let tmp = PathBuf::from(format!("{}.tmp", p.sddm_bg.display()));
            if fs::copy(&target_image, &tmp).is_ok() {
                if fs::rename(&tmp, &p.sddm_bg).is_err() {
                    eprintln!("[Sync] Could not update SDDM background: rename failed");
                }
            } else {
                eprintln!("[Sync] Could not update SDDM background: copy of {} failed", target_image);
            }
        }
    }
    update_awww_cache(&target_image);
}

fn detect_running_shell() -> String {
    if let Ok(rd) = fs::read_dir("/proc") {
        for e in rd.flatten() {
            let name = e.file_name().to_string_lossy().to_string();
            if !name.chars().all(|c| c.is_ascii_digit()) || name.is_empty() {
                continue;
            }
            let cmd = fs::read(format!("/proc/{}/cmdline", name))
                .map(|b| String::from_utf8_lossy(&b).to_string())
                .unwrap_or_default();
            if !cmd.contains("quickshell") {
                continue;
            }
            if cmd.contains("serpantinum/src/quickshell") {
                return "serpantinum".to_string();
            }
            if cmd.contains("quickshell/inir") {
                return "inir".to_string();
            }
        }
    }
    String::new()
}

fn sync(p: &Paths) {
    let file_props = get_wallpaper_from_file(p);
    let dbus_props = get_wallpaper_from_dbus().unwrap_or_default();
    let inir_props = get_wallpaper_from_inir(p).unwrap_or_default();
    let serp_props = get_wallpaper_from_serpantinum(p).unwrap_or_default();

    let mut props: HashMap<String, String> = HashMap::new();
    props.extend(file_props.iter().map(|(k, v)| (k.clone(), v.clone())));
    props.extend(dbus_props.iter().map(|(k, v)| (k.clone(), v.clone())));
    if !inir_props.is_empty() {
        props.extend(inir_props.iter().map(|(k, v)| (k.clone(), v.clone())));
    }

    let running = detect_running_shell();
    let primary: HashMap<String, String> = if running == "inir" && !inir_props.is_empty() {
        inir_props.clone()
    } else if running == "serpantinum" && !serp_props.is_empty() {
        serp_props.clone()
    } else if !serp_props.is_empty() {
        serp_props.clone()
    } else {
        inir_props.clone()
    };
    if !primary.is_empty() {
        props.extend(primary.iter().map(|(k, v)| (k.clone(), v.clone())));
        apply_wallpaper_to_login(p, &primary);
    }

    if props.is_empty() {
        return;
    }
    let plugin = props.get("wallpaperPlugin").cloned().unwrap_or_default();
    if plugin.is_empty() {
        return;
    }

    let mut active_video = String::new();
    let mut image_path = String::new();
    let target_content: String;
    if plugin.contains("video") {
        let video_urls = props.get("VideoUrls").cloned().unwrap_or_else(|| "[]".to_string());
        let last_video = props.get("LastVideo").cloned().unwrap_or_default();
        if let Ok(Value::Array(urls)) = serde_json::from_str::<Value>(&video_urls) {
            let enabled: Vec<String> = urls
                .iter()
                .filter(|v| v.get("enabled").and_then(|b| b.as_bool()).unwrap_or(false))
                .filter_map(|v| v.get("filename").and_then(|s| s.as_str()).map(|s| s.to_string()))
                .collect();
            if let Some(first) = enabled.first() {
                active_video = first.clone();
            } else if !last_video.is_empty() {
                active_video = last_video.clone();
            }
        } else if !last_video.is_empty() {
            active_video = last_video.clone();
        }
        if active_video.is_empty() {
            return;
        }
        ensure_still_for_video(p, &active_video);
        let single = video_urls_json(&active_video);
        target_content = format!(
            "[Daemon]\nLockOnResume=true\nTimeout=5\n\n[Greeter]\nWallpaperPlugin=luisbocanegra.smart.video.wallpaper.reborn\n\n[Greeter][Wallpaper][luisbocanegra.smart.video.wallpaper.reborn][General]\nBackgroundColor=#000000\nDebugEnabled=false\nLastVideo={}\nVideoUrls={}\n",
            active_video, single
        );
    } else {
        image_path = props.get("Image").cloned().unwrap_or_default();
        if image_path.is_empty() {
            image_path = file_props.get("Image").cloned().unwrap_or_default();
        }
        let fill_mode = props.get("FillMode").cloned().unwrap_or_else(|| "2".to_string());
        target_content = format!(
            "[Daemon]\nLockOnResume=true\nTimeout=5\n\n[Greeter]\nWallpaperPlugin={}\n\n[Greeter][Wallpaper][{}][General]\nFillMode={}\nImage={}\nPreviewImage={}\n",
            plugin, plugin, fill_mode, image_path, image_path
        );
    }

    let current_content = fs::read_to_string(&p.lock_file).unwrap_or_default();
    if current_content.trim() != target_content.trim() {
        let tmp = PathBuf::from(format!("{}.tmp", p.lock_file.display()));
        match fs::write(&tmp, &target_content).and_then(|_| fs::rename(&tmp, &p.lock_file)) {
            Ok(()) => {
                let info = if plugin.contains("video") { &active_video } else { &image_path };
                println!("[Sync] Updated lock screen wallpaper to ({}): {}", plugin, info);
                let _ = std::io::stdout().flush();
            }
            Err(e) => eprintln!("[Sync] Error updating lock file: {}", e),
        }
    }
}

fn watched_signature(p: &Paths) -> u64 {
    // Cheap change detector over the files the Gio monitors watched.
    let mut h: u64 = 1469598103934665603;
    let mut mix = |v: u64| {
        h ^= v.wrapping_add(0x9e3779b97f4a7c15);
        h = h.wrapping_mul(1099511628211);
    };
    let mix_path = |path: &Path, mix: &mut dyn FnMut(u64)| {
        if let Ok(m) = fs::metadata(path) {
            if let Ok(t) = m.modified() {
                if let Ok(d) = t.duration_since(SystemTime::UNIX_EPOCH) {
                    mix(d.as_nanos() as u64);
                }
            }
            mix(m.len());
        }
    };
    mix_path(&p.desktop_file, &mut mix);
    mix_path(&p.inir_config, &mut mix);
    for dir_name in ["current_eDP-1"] {
        let _ = dir_name;
    }
    if let Ok(rd) = fs::read_dir(&p.serp_dir) {
        let mut names: Vec<String> = rd
            .flatten()
            .map(|e| e.file_name().to_string_lossy().to_string())
            .filter(|n| n.starts_with("current_"))
            .collect();
        names.sort();
        for n in names {
            mix_path(&p.serp_dir.join(&n), &mut mix);
        }
    }
    // config dir file names that matter
    mix_path(&p.config_dir.join("plasma-org.kde.plasma.desktop-appletsrc"), &mut mix);
    h
}

fn main() {
    let p = paths();
    let args: Vec<String> = std::env::args().collect();
    sync(&p);
    if args.iter().any(|a| a == "--once") {
        return;
    }
    // Daemon: poll watched state every 2s, debounce 300ms like the Gio version;
    // force a full pass every 30s as the Python periodic fallback did.
    let mut last_sig = watched_signature(&p);
    let mut last_force = Instant::now();
    loop {
        std::thread::sleep(Duration::from_secs(2));
        let sig = watched_signature(&p);
        if sig != last_sig {
            std::thread::sleep(Duration::from_millis(300));
            sync(&p);
            last_sig = watched_signature(&p);
            last_force = Instant::now();
        } else if last_force.elapsed() >= Duration::from_secs(30) {
            sync(&p);
            last_force = Instant::now();
        }
    }
}

