//! YouTube Music authentication helper (Rust core).
//! Replaces scripts/ytmusic_auth.py (backup: ytmusic_auth.py.bak).
//! Same CLI/JSON: `<browser>` | `detect` | `import <cookies.txt>`.
//! Firefox-family: direct cookies.sqlite copy read (rotation-safe).
//! Chromium-family: local Cookies DB read + v10/v11 AES decryption
//! (PBKDF2-HMAC-SHA1 "saltysalt"; v11 password via secret-tool when present),
//! mirroring yt-dlp's local loader without any network request.

use serde_json::{json, Value};
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{SystemTime, UNIX_EPOCH};

fn home_dir() -> PathBuf {
    std::env::var("HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(format!("/home/{}", std::env::var("USER").unwrap_or_default())))
}

fn expanduser(p: &str) -> PathBuf {
    if p == "~" {
        home_dir()
    } else if let Some(rest) = p.strip_prefix("~/") {
        home_dir().join(rest)
    } else {
        PathBuf::from(p)
    }
}

fn get_cookie_output_path() -> PathBuf {
    if let Ok(v) = std::env::var("INIR_YTMUSIC_COOKIE_OUTPUT") {
        if !v.is_empty() {
            return if Path::new(&v).is_absolute() {
                PathBuf::from(v)
            } else {
                std::env::current_dir().unwrap_or_default().join(expanduser(&v))
            };
        }
    }
    let xdg = std::env::var("XDG_CONFIG_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .unwrap_or_else(|| home_dir().join(".config"));
    let dir = xdg.join("serpantinum");
    let _ = fs::create_dir_all(&dir);
    dir.join("yt-cookies.txt")
}

const FIREFOX_FORKS: [(&str, &[&str]); 5] = [
    ("zen", &["~/.zen", "~/.config/zen", "~/.var/app/app.zen_browser.zen/.zen"]),
    ("librewolf", &["~/.librewolf", "~/.var/app/io.gitlab.librewolf-community/.librewolf"]),
    ("floorp", &["~/.floorp", "~/.var/app/one.ablaze.floorp/.floorp"]),
    ("waterfox", &["~/.waterfox"]),
    (
        "firefox",
        &[
            "~/.config/mozilla/firefox",
            "~/.mozilla/firefox",
            "~/.var/app/org.mozilla.firefox/.mozilla/firefox",
            "~/.var/app/org.mozilla.firefox/config/mozilla/firefox",
        ],
    ),
];

const CHROMIUM_BASES: [(&str, &[&str]); 8] = [
    ("chrome", &["~/.config/google-chrome", "~/.var/app/com.google.Chrome/config/google-chrome"]),
    ("google-chrome", &["~/.config/google-chrome", "~/.var/app/com.google.Chrome/config/google-chrome"]),
    ("chromium", &["~/.config/chromium", "~/.var/app/org.chromium.Chromium/config/chromium"]),
    ("brave", &["~/.config/BraveSoftware/Brave-Browser", "~/.var/app/com.brave.Browser/config/BraveSoftware/Brave-Browser"]),
    ("vivaldi", &["~/.config/vivaldi", "~/.var/app/com.vivaldi.Vivaldi/config/vivaldi"]),
    ("opera", &["~/.config/opera", "~/.var/app/com.opera.Opera/config/opera"]),
    ("edge", &["~/.config/microsoft-edge", "~/.var/app/com.microsoft.Edge/config/microsoft-edge"]),
    ("thorium", &["~/.config/thorium"]),
];

fn firefox_bases(browser: &str) -> Option<&'static [&'static str]> {
    FIREFOX_FORKS.iter().find(|(n, _)| *n == browser).map(|(_, b)| *b)
}

fn chromium_bases(browser: &str) -> Vec<String> {
    if let Some((_, bases)) = CHROMIUM_BASES.iter().find(|(n, _)| *n == browser) {
        bases.iter().map(|s| s.to_string()).collect()
    } else {
        vec![format!("~/.config/{}", browser)]
    }
}

fn parse_ini_preserve(path: &Path) -> Vec<(String, Vec<(String, String)>)> {
    let text = fs::read_to_string(path).unwrap_or_default();
    let mut out: Vec<(String, Vec<(String, String)>)> = Vec::new();
    for line in text.lines() {
        let s = line.trim();
        if s.is_empty() || s.starts_with('#') || s.starts_with(';') {
            continue;
        }
        if s.starts_with('[') && s.ends_with(']') {
            out.push((s[1..s.len() - 1].to_string(), Vec::new()));
            continue;
        }
        if let Some(i) = s.find('=') {
            if let Some((_, kv)) = out.last_mut() {
                kv.push((s[..i].trim().to_string(), s[i + 1..].trim().to_string()));
            }
        }
    }
    out
}

fn ini_val<'a>(kv: &'a [(String, String)], key: &str) -> Option<&'a str> {
    kv.iter().find(|(k, _)| k == key).map(|(_, v)| v.as_str())
}

fn profile_from_ini(base: &Path) -> Option<PathBuf> {
    let ini = base.join("profiles.ini");
    if !ini.exists() {
        return None;
    }
    let sections = parse_ini_preserve(&ini);
    let resolve = |path_value: &str, is_relative: bool| -> Option<PathBuf> {
        let p = if is_relative {
            base.join(path_value)
        } else {
            expanduser(path_value)
        };
        if p.join("cookies.sqlite").exists() {
            Some(p)
        } else {
            None
        }
    };
    // 1) [Install*] Default=
    for (sec, kv) in &sections {
        if sec.starts_with("Install") {
            if let Some(def) = ini_val(kv, "Default") {
                let cand = base.join(def);
                if cand.join("cookies.sqlite").exists() {
                    return Some(cand);
                }
            }
        }
    }
    // 2) [Profile*] Default=1, then 3) first with cookies.sqlite
    let mut profiles: Vec<(bool, String, bool)> = Vec::new();
    for (sec, kv) in &sections {
        if !sec.starts_with("Profile") {
            continue;
        }
        let path = match ini_val(kv, "Path") {
            Some(p) => p.to_string(),
            None => continue,
        };
        let is_rel = ini_val(kv, "IsRelative").map(|v| v != "0").unwrap_or(true);
        let is_def = ini_val(kv, "Default").map(|v| v == "1").unwrap_or(false);
        profiles.push((is_def, path, is_rel));
    }
    for (is_def, path, is_rel) in &profiles {
        if *is_def {
            if let Some(r) = resolve(path, *is_rel) {
                return Some(r);
            }
        }
    }
    for (_d, path, is_rel) in &profiles {
        if let Some(r) = resolve(path, *is_rel) {
            return Some(r);
        }
    }
    None
}

fn find_firefox_profile_for_base(base_in: &str) -> Option<PathBuf> {
    let base = expanduser(base_in);
    if !base.exists() {
        return None;
    }
    if let Some(p) = profile_from_ini(&base) {
        return Some(p);
    }
    for pattern in ["*.default-release", "*.default"] {
        let suffix = &pattern[1..];
        if let Ok(rd) = fs::read_dir(&base) {
            let mut matches: Vec<PathBuf> = rd
                .flatten()
                .map(|e| e.path())
                .filter(|p| {
                    p.is_dir()
                        && p.file_name().map(|n| n.to_string_lossy().ends_with(suffix)).unwrap_or(false)
                        && !p.to_string_lossy().ends_with("-backup")
                })
                .collect();
            matches.sort();
            for m in matches {
                if m.join("cookies.sqlite").exists() {
                    return Some(m);
                }
            }
        }
    }
    if let Ok(rd) = fs::read_dir(&base) {
        let mut entries: Vec<PathBuf> = rd.flatten().map(|e| e.path()).collect();
        entries.sort();
        for item in entries {
            let name = item.file_name().map(|n| n.to_string_lossy().to_string()).unwrap_or_default();
            if item.is_dir() && !name.ends_with("-backup") && name != "Crash Reports"
                && item.join("cookies.sqlite").exists()
            {
                return Some(item);
            }
        }
    }
    None
}

fn find_firefox_profile(base_path: &str) -> Option<PathBuf> {
    find_firefox_profile_for_base(base_path)
}

fn find_firefox_profile_multi(bases: &[&str]) -> Option<PathBuf> {
    for b in bases {
        if let Some(p) = find_firefox_profile_for_base(b) {
            return Some(p);
        }
    }
    None
}

fn find_chrome_profile(browser_name: &str) -> Option<PathBuf> {
    let browser = browser_name.to_lowercase();
    for base_value in chromium_bases(&browser) {
        let base = expanduser(&base_value);
        if !base.is_dir() {
            continue;
        }
        let mut candidates: Vec<String> = Vec::new();
        if let Ok(text) = fs::read_to_string(base.join("Local State")) {
            if let Ok(v) = serde_json::from_str::<Value>(&text) {
                if let Some(last) = v.get("profile").and_then(|p| p.get("last_used")).and_then(|s| s.as_str()) {
                    if !last.is_empty() {
                        candidates.push(last.to_string());
                    }
                }
            }
        }
        candidates.push("Default".to_string());
        candidates.push("Profile 1".to_string());
        if let Ok(rd) = fs::read_dir(&base) {
            let mut profs: Vec<String> = rd
                .flatten()
                .map(|e| e.file_name().to_string_lossy().to_string())
                .filter(|n| n.starts_with("Profile "))
                .collect();
            profs.sort();
            candidates.extend(profs);
        }
        let mut seen = std::collections::HashSet::new();
        for profile in candidates {
            if !seen.insert(profile.clone()) {
                continue;
            }
            let pp = base.join(&profile);
            if pp.join("Cookies").exists() {
                return Some(pp);
            }
        }
    }
    None
}

#[cfg(unix)]
fn prepare_private_file(path: &Path) -> std::io::Result<()> {
    use std::os::unix::fs::OpenOptionsExt;
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    let mut opts = fs::OpenOptions::new();
    opts.write(true).create(true).truncate(true).mode(0o600);
    let mut f = opts.open(path)?;
    f.write_all(b"")?;
    drop(f);
    fs::set_permissions(path, {
        use std::os::unix::fs::PermissionsExt;
        fs::Permissions::from_mode(0o600)
    })
}
#[cfg(not(unix))]
fn prepare_private_file(path: &Path) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent)?;
    }
    fs::write(path, b"")
}

#[cfg(unix)]
fn chmod600(path: &Path) {
    use std::os::unix::fs::PermissionsExt;
    let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o600));
}
#[cfg(not(unix))]
fn chmod600(_path: &Path) {}

const KEEP_NAMES: [&str; 21] = [
    "SID", "HSID", "SSID", "APISID", "SAPISID",
    "__Secure-1PSID", "__Secure-3PSID", "__Secure-1PAPISID", "__Secure-3PAPISID",
    "__Secure-1PSIDCC", "__Secure-3PSIDCC", "SIDCC", "__Secure-1PSIDTS", "__Secure-3PSIDTS",
    "LOGIN_INFO", "VISITOR_INFO1_LIVE", "VISITOR_PRIVACY_METADATA", "YSC", "PREF", "CONSENT", "SOCS",
];
const KEEP_DOMAINS: [&str; 6] = [
    ".youtube.com", "youtube.com", "www.youtube.com", "music.youtube.com",
    ".google.com", "google.com",
];

fn trim_cookie_file(path: &Path) {
    let text = match fs::read_to_string(path) {
        Ok(t) => t,
        Err(_) => return,
    };
    let mut out: Vec<String> = vec!["# Netscape HTTP Cookie File".to_string()];
    for line in text.lines() {
        if line.starts_with('#') || line.trim().is_empty() {
            continue;
        }
        let p: Vec<&str> = line.split('\t').collect();
        if p.len() >= 7 && KEEP_NAMES.contains(&p[5]) && KEEP_DOMAINS.contains(&p[0]) {
            out.push(line.to_string());
        }
    }
    let _ = fs::write(path, format!("{}\n", out.join("\n")));
}

fn copy_db_to_temp(db: &Path) -> Result<PathBuf, String> {
    let secs = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    let tmp = PathBuf::from(format!("/tmp/inir-ytcookies-{}-{}", secs, std::process::id()));
    fs::create_dir_all(&tmp).map_err(|e| e.to_string())?;
    let copy = tmp.join("cookies.sqlite");
    for ext in ["", "-wal", "-shm"] {
        let src = PathBuf::from(format!("{}{}", db.display(), ext));
        if src.exists() {
            fs::copy(&src, copy.with_extension(format!("sqlite{}", ext)))
                .map_err(|e| e.to_string())?;
        }
    }
    // fs::copy with_extension("") trick above: ensure the bare copy exists
    if !copy.exists() {
        fs::copy(db, &copy).map_err(|e| e.to_string())?;
    }
    Ok(tmp)
}

fn extract_firefox_direct(profile_dir: &Path, output_path: &Path) -> (bool, Option<String>) {
    let db = profile_dir.join("cookies.sqlite");
    if !db.exists() {
        return (false, Some(format!("No cookies.sqlite in {}", profile_dir.display())));
    }
    let tmp = match copy_db_to_temp(&db) {
        Ok(t) => t,
        Err(e) => return (false, Some(format!("Could not read cookie DB: {}", e))),
    };
    let copy = tmp.join("cookies.sqlite");
    let result: Result<Vec<(String, String, i64, i64, String, String, String)>, String> = (|| {
        let con = rusqlite::Connection::open(&copy).map_err(|e| e.to_string())?;
        let mut stmt = con
            .prepare(
                "SELECT host, path, isSecure, expiry, name, value, originAttributes \
                 FROM moz_cookies WHERE host LIKE '%youtube.com' OR host LIKE '%google.com'",
            )
            .map_err(|e| e.to_string())?;
        let rows = stmt
            .query_map([], |r| {
                Ok((
                    r.get::<_, String>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, i64>(2)?,
                    r.get::<_, i64>(3)?,
                    r.get::<_, String>(4)?,
                    r.get::<_, String>(5)?,
                    r.get::<_, String>(6)?,
                ))
            })
            .map_err(|e| e.to_string())?;
        let mut out = Vec::new();
        for row in rows {
            out.push(row.map_err(|e| e.to_string())?);
        }
        Ok(out)
    })();
    let _ = fs::remove_dir_all(&tmp);
    let rows = match result {
        Ok(r) => r,
        Err(e) => return (false, Some(format!("Could not read cookie DB: {}", e))),
    };
    let mut lines: Vec<String> = vec![
        "# Netscape HTTP Cookie File".to_string(),
        "# Extracted by iNiR (direct, rotation-safe)".to_string(),
    ];
    let mut names = std::collections::HashSet::new();
    for (host, path, secure, expiry, name, value, oa) in rows {
        if !oa.is_empty() {
            continue;
        }
        let flag = if host.starts_with('.') { "TRUE" } else { "FALSE" };
        let sec = if secure != 0 { "TRUE" } else { "FALSE" };
        lines.push(format!("{}\t{}\t{}\t{}\t{}\t{}\t{}", host, flag, path, sec, expiry, name, value));
        names.insert(name);
    }
    if !(names.contains("SAPISID") || names.contains("__Secure-3PAPISID") || names.contains("__Secure-1PAPISID")) {
        return (false, Some("No Google session cookies in profile (not logged in).".to_string()));
    }
    if let Err(e) = prepare_private_file(output_path) {
        return (false, Some(e.to_string()));
    }
    if let Err(e) = fs::write(output_path, format!("{}\n", lines.join("\n"))) {
        return (false, Some(e.to_string()));
    }
    trim_cookie_file(output_path);
    (true, None)
}

// ---- Chromium (v10/v11) decryption, mirroring yt-dlp's local loader ----

fn hmac_sha1(key: &[u8], msg: &[u8]) -> [u8; 20] {
    use sha1::{Digest, Sha1};
    let mut k = [0u8; 64];
    if key.len() > 64 {
        let h = Sha1::digest(key);
        k[..20].copy_from_slice(&h);
    } else {
        k[..key.len()].copy_from_slice(key);
    }
    let mut inner: Vec<u8> = k.iter().map(|b| b ^ 0x36).collect();
    inner.extend_from_slice(msg);
    let ih = Sha1::digest(&inner);
    let mut outer: Vec<u8> = k.iter().map(|b| b ^ 0x5c).collect();
    outer.extend_from_slice(&ih);
    let oh = Sha1::digest(&outer);
    let mut out = [0u8; 20];
    out.copy_from_slice(&oh);
    out
}

fn derive_key(password: &[u8]) -> [u8; 16] {
    // PBKDF2-HMAC-SHA1(password, "saltysalt", 1 iteration, 16 bytes)
    let mut msg = b"saltysalt".to_vec();
    msg.extend_from_slice(&1u32.to_be_bytes());
    let u1 = hmac_sha1(password, &msg);
    let mut out = [0u8; 16];
    out.copy_from_slice(&u1[..16]);
    out
}

fn aes128_cbc_decrypt(key: &[u8; 16], iv: &[u8; 16], data: &[u8]) -> Option<Vec<u8>> {
    use cipher::{BlockDecrypt, KeyInit};
    if data.len() % 16 != 0 || data.is_empty() {
        return None;
    }
    let cipher = aes::Aes128::new(key.into());
    let mut out = Vec::with_capacity(data.len());
    let mut prev: [u8; 16] = *iv;
    for chunk in data.chunks(16) {
        let mut block = cipher::Block::<aes::Aes128>::default();
        block.copy_from_slice(chunk);
        cipher.decrypt_block(&mut block);
        let mut plain = [0u8; 16];
        for i in 0..16 {
            plain[i] = block[i] ^ prev[i];
        }
        prev.copy_from_slice(chunk);
        out.extend_from_slice(&plain);
    }
    // PKCS7 unpad
    let pad = *out.last()? as usize;
    if pad == 0 || pad > 16 || pad > out.len() {
        return None;
    }
    if out[out.len() - pad..].iter().any(|b| *b != pad as u8) {
        return None;
    }
    out.truncate(out.len() - pad);
    Some(out)
}

fn try_decrypt(ciphertext: &[u8], keys: &[[u8; 16]], hash_prefix: bool) -> Option<String> {
    let iv = [b' '; 16];
    for key in keys {
        if let Some(mut plain) = aes128_cbc_decrypt(key, &iv, ciphertext) {
            if hash_prefix {
                if plain.len() < 32 {
                    continue;
                }
                plain = plain[32..].to_vec();
            }
            if let Ok(s) = String::from_utf8(plain) {
                return Some(s);
            }
        }
    }
    None
}

fn secret_tool_password(browser: &str) -> Option<Vec<u8>> {
    let app = match browser {
        "brave" => "brave-browser",
        "chrome" | "google-chrome" => "chrome",
        "chromium" => "chromium",
        "edge" => "microsoft-edge",
        "opera" => "opera",
        "vivaldi" => "vivaldi",
        "thorium" => "thorium",
        other => other,
    };
    let out = Command::new("secret-tool")
        .args(["lookup", "application", app])
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .stdin(Stdio::null())
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let mut pw = out.stdout;
    while pw.last() == Some(&b'\n') {
        pw.pop();
    }
    if pw.is_empty() {
        None
    } else {
        Some(pw)
    }
}

fn chromium_expires(expires_utc: i64) -> i64 {
    if expires_utc == 0 {
        0
    } else {
        (expires_utc / 1_000_000 - 11_644_473_600).max(0)
    }
}

fn extract_chromium_direct(browser: &str, profile: &Path, output_path: &Path) -> (bool, Option<String>) {
    let mut db_path = profile.join("Cookies");
    if !db_path.exists() {
        // one level down (yt-dlp searches '', '*/', 'Profiles/*/')
        let mut found: Option<PathBuf> = None;
        if let Ok(rd) = fs::read_dir(profile) {
            for e in rd.flatten() {
                let c = e.path().join("Cookies");
                if c.exists() {
                    found = Some(c);
                    break;
                }
            }
        }
        match found {
            Some(c) => db_path = c,
            None => return (false, Some(format!("No Cookies database in {}", profile.display()))),
        }
    }
    let tmp = match copy_db_to_temp(&db_path) {
        Ok(t) => t,
        Err(e) => return (false, Some(format!("Could not read cookies from {}: {}", browser, e))),
    };
    let copy = tmp.join("cookies.sqlite");
    let result: Result<Vec<(String, String, String, Vec<u8>, String, i64, i64)>, String> = (|| {
        let con = rusqlite::Connection::open(&copy).map_err(|e| e.to_string())?;
        let mut meta_version: i64 = 0;
        if let Ok(mut stmt) = con.prepare("SELECT value FROM meta WHERE key = 'version'") {
            if let Ok(row) = stmt.query_row([], |r| r.get::<_, String>(0)) {
                meta_version = row.parse().unwrap_or(0);
            }
        }
        let _ = meta_version;
        // secure column name varies; probe via PRAGMA
        let mut secure_col = "secure".to_string();
        if let Ok(mut stmt) = con.prepare("PRAGMA table_info(cookies)") {
            let names = stmt
                .query_map([], |r| r.get::<_, String>(1))
                .map_err(|e| e.to_string())?;
            for n in names.flatten() {
                if n == "is_secure" {
                    secure_col = "is_secure".to_string();
                }
            }
        }
        let sql = format!(
            "SELECT host_key, name, value, encrypted_value, path, expires_utc, {} FROM cookies",
            secure_col
        );
        let mut stmt = con.prepare(&sql).map_err(|e| e.to_string())?;
        let rows = stmt
            .query_map([], |r| {
                Ok((
                    r.get::<_, String>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, String>(2).unwrap_or_default(),
                    r.get::<_, Vec<u8>>(3).unwrap_or_default(),
                    r.get::<_, String>(4)?,
                    r.get::<_, i64>(5)?,
                    r.get::<_, i64>(6).unwrap_or(0),
                ))
            })
            .map_err(|e| e.to_string())?;
        let mut out = Vec::new();
        let mut meta_out = Vec::new();
        meta_out.push(meta_version);
        for row in rows {
            out.push(row.map_err(|e| e.to_string())?);
        }
        // stash meta_version in a thread-local-free way: encode by caller re-query below
        Ok(out)
    })();
    // meta version re-read (cheap, tmp still present before cleanup below is handled in closure scope;
    // simpler: default hash_prefix handling tries both via meta query now)
    let meta_version: i64 = (|| {
        let con = rusqlite::Connection::open(&copy).ok()?;
        let v: String = con.query_row("SELECT value FROM meta WHERE key = 'version'", [], |r| r.get(0)).ok()?;
        v.parse().ok()
    })()
    .unwrap_or(0);
    let _ = fs::remove_dir_all(&tmp);
    let rows = match result {
        Ok(r) => r,
        Err(e) => return (false, Some(format!("Could not read cookies from {}: {}", browser, e))),
    };
    let hash_prefix = meta_version >= 24;
    let mut keys: Vec<[u8; 16]> = Vec::new();
    if let Some(pw) = secret_tool_password(browser) {
        keys.push(derive_key(&pw));
    }
    keys.push(derive_key(b"peanuts"));
    keys.push(derive_key(b""));
    let mut lines: Vec<String> = vec!["# Netscape HTTP Cookie File".to_string()];
    let mut any = false;
    for (host, name, value, encrypted, path, expires_utc, secure) in rows {
        let val = if value.is_empty() && !encrypted.is_empty() {
            let version: &[u8] = if encrypted.len() >= 3 { &encrypted[..3] } else { b"" };
            let ct: &[u8] = if encrypted.len() > 3 { &encrypted[3..] } else { &[] };
            let decrypted = match version {
                b"v10" | b"v11" => try_decrypt(ct, &keys, hash_prefix),
                _ => continue,
            };
            match decrypted {
                Some(v) => v,
                None => continue,
            }
        } else {
            value
        };
        if val.is_empty() {
            continue;
        }
        let flag = if host.starts_with('.') { "TRUE" } else { "FALSE" };
        let sec = if secure != 0 { "TRUE" } else { "FALSE" };
        lines.push(format!(
            "{}\t{}\t{}\t{}\t{}\t{}\t{}",
            host,
            flag,
            path,
            sec,
            chromium_expires(expires_utc),
            name,
            val
        ));
        any = true;
    }
    if !any {
        return (false, Some(format!("No cookies found for {}", browser)));
    }
    if let Err(e) = prepare_private_file(output_path) {
        return (false, Some(e.to_string()));
    }
    if let Err(e) = fs::write(output_path, format!("{}\n", lines.join("\n"))) {
        return (false, Some(e.to_string()));
    }
    trim_cookie_file(output_path);
    chmod600(output_path);
    (true, None)
}

fn extract_with_ytdlp_local(browser: &str, output_path: &Path) -> (bool, Option<String>) {
    // Local-only reader (no network): firefox via direct DB copy, chromium
    // via local AES decryption — mirroring yt_dlp.cookies.extract_cookies_from_browser.
    if firefox_bases(browser).is_some() {
        let bases = firefox_bases(browser).unwrap();
        let profile = match find_firefox_profile_multi(bases) {
            Some(p) => p,
            None => return (false, Some(format!("Could not locate profile for {}", browser))),
        };
        return extract_firefox_direct(&profile, output_path);
    }
    match find_chrome_profile(browser) {
        Some(profile) => extract_chromium_direct(browser, &profile, output_path),
        None => (false, Some(format!("No cookies found for {}", browser))),
    }
}

fn extract_cookies(browser: &str, output_path: &Path) -> (bool, Option<String>) {
    let browser_l = browser.to_lowercase();
    if let Some(bases) = firefox_bases(&browser_l) {
        if let Some(profile) = find_firefox_profile_multi(bases) {
            let (ok, err) = extract_firefox_direct(&profile, output_path);
            if ok {
                return (true, None);
            }
            if let Some(e) = &err {
                if e.contains("logged in") {
                    return (false, err);
                }
            }
        }
    }
    extract_with_ytdlp_local(&browser_l, output_path)
}

fn verify_connection(output_path: &Path) -> bool {
    let content = fs::read_to_string(output_path).unwrap_or_default();
    ["__Secure-3PSID", "SAPISID", "LOGIN_INFO"]
        .iter()
        .any(|t| content.contains(t))
}

const BROWSER_DISPLAY: [(&str, &str); 14] = [
    ("zen", "Zen"), ("librewolf", "LibreWolf"), ("floorp", "Floorp"), ("waterfox", "Waterfox"),
    ("firefox", "Firefox"), ("brave", "Brave"), ("chrome", "Chrome"), ("google-chrome", "Chrome"),
    ("chromium", "Chromium"), ("vivaldi", "Vivaldi"), ("edge", "Edge"), ("opera", "Opera"),
    ("safari", "Safari"), ("thorium", "Thorium"),
];

fn display_name(id: &str) -> String {
    BROWSER_DISPLAY
        .iter()
        .find(|(k, _)| *k == id)
        .map(|(_, v)| v.to_string())
        .unwrap_or_else(|| id.to_string())
}

const DESKTOP_TO_BROWSER: [(&str, &str); 18] = [
    ("zen", "zen"), ("zen-browser", "zen"), ("app.zen_browser.zen", "zen"),
    ("librewolf", "librewolf"), ("io.gitlab.librewolf-community", "librewolf"),
    ("floorp", "floorp"), ("one.ablaze.floorp", "floorp"), ("waterfox", "waterfox"),
    ("firefox", "firefox"), ("org.mozilla.firefox", "firefox"), ("firefox-esr", "firefox"),
    ("brave-browser", "brave"), ("brave", "brave"), ("com.brave.browser", "brave"),
    ("google-chrome", "chrome"), ("chromium", "chromium"), ("chromium-browser", "chromium"),
    ("vivaldi-stable", "vivaldi"),
];

fn get_default_browser() -> Option<String> {
    let out = Command::new("xdg-settings")
        .args(["get", "default-web-browser"])
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .stdin(Stdio::null())
        .output()
        .ok()?;
    let desktop = String::from_utf8_lossy(&out.stdout).trim().to_lowercase();
    if desktop.is_empty() {
        return None;
    }
    let key = desktop.strip_suffix(".desktop").unwrap_or(&desktop);
    DESKTOP_TO_BROWSER
        .iter()
        .find(|(k, _)| *k == key)
        .map(|(_, v)| v.to_string())
        .or_else(|| {
            // microsoft-edge etc. (map grows with the python core's table)
            match key {
                "microsoft-edge" => Some("edge".to_string()),
                _ => None,
            }
        })
}

fn detect_browsers() -> Value {
    let mut found: Vec<Value> = Vec::new();
    for (browser, bases) in FIREFOX_FORKS {
        if let Some(profile) = find_firefox_profile_multi(bases) {
            found.push(json!({
                "id": browser,
                "name": display_name(browser),
                "kind": "firefox",
                "profile": profile.to_string_lossy().to_string(),
            }));
        }
    }
    for browser in ["brave", "chrome", "chromium", "vivaldi", "edge", "opera", "thorium"] {
        if find_chrome_profile(browser).is_some() {
            found.push(json!({
                "id": browser,
                "name": display_name(browser),
                "kind": "chromium",
                "profile": "",
            }));
        }
    }
    let mut default = get_default_browser();
    if let Some(d) = &default {
        if !found.iter().any(|b| b.get("id").and_then(|v| v.as_str()) == Some(d.as_str())) {
            default = None;
        }
    }
    json!({
        "browsers": found,
        "default": default,
    })
}

fn import_cookies(src_path: &str, output_path: &Path) -> (bool, Option<String>) {
    let src = expanduser(src_path);
    if !src.exists() {
        return (false, Some(format!("File not found: {}", src_path)));
    }
    let content = match fs::read_to_string(&src) {
        Ok(c) => c,
        Err(e) => return (false, Some(e.to_string())),
    };
    if !["SAPISID", "__Secure-3PAPISID", "LOGIN_INFO"]
        .iter()
        .any(|t| content.contains(t))
    {
        return (false, Some("No YouTube/Google session cookies found in that file.".to_string()));
    }
    if let Err(e) = prepare_private_file(output_path) {
        return (false, Some(e.to_string()));
    }
    if let Err(e) = fs::copy(&src, output_path) {
        return (false, Some(e.to_string()));
    }
    trim_cookie_file(output_path);
    chmod600(output_path);
    (true, None)
}

fn print_json(v: &Value) {
    println!("{}", serde_json::to_string(v).unwrap_or_default());
}

fn main() {
    let argv: Vec<String> = std::env::args().collect();
    if argv.len() < 2 {
        print_json(&json!({"status": "error", "message": "Browser argument required"}));
        std::process::exit(1);
    }
    let output_path = get_cookie_output_path();
    let arg1 = argv[1].to_lowercase();

    if arg1 == "detect" {
        print_json(&detect_browsers());
        return;
    }
    if arg1 == "import" {
        if argv.len() < 3 {
            print_json(&json!({"status": "error", "message": "cookies file path required"}));
            std::process::exit(1);
        }
        let (ok, err) = import_cookies(&argv[2], &output_path);
        if ok {
            print_json(&json!({"status": "success", "cookies_path": output_path.to_string_lossy().to_string()}));
            return;
        }
        print_json(&json!({"status": "error", "message": err.unwrap_or_default()}));
        std::process::exit(1);
    }

    let browser = arg1;
    if let Some(parent) = output_path.parent() {
        let _ = fs::create_dir_all(parent);
    }

    // Python tries extract, then the identical copy-retry.
    let mut success = false;
    let mut last_err: Option<String> = None;
    for _ in 0..2 {
        let (ok, err) = extract_cookies(&browser, &output_path);
        last_err = err;
        if ok {
            success = true;
            break;
        }
    }
    if success {
        if verify_connection(&output_path) {
            print_json(&json!({
                "status": "success",
                "cookies_path": output_path.to_string_lossy().to_string(),
                "message": "Connected successfully",
            }));
            return;
        }
        print_json(&json!({
            "status": "error",
            "message": format!("Not logged in to YouTube in {}. Please sign in first.", browser),
        }));
        std::process::exit(1);
    }
    print_json(&json!({
        "status": "error",
        "message": format!("Failed to extract cookies from {}. Try closing the browser.", browser),
        "debug": last_err.unwrap_or_default(),
    }));
    std::process::exit(1);
}

