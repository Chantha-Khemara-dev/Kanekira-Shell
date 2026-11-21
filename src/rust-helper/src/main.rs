use std::collections::HashSet;
use std::env;
use std::fs;
use std::io::{self, Write};
use std::process::Command;
use std::thread;
use std::time::{Duration, Instant};

const PAUSE_TIMEOUT_SECS: u64 = 600;
const UA: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36";

fn get_state(control_file: &str) -> String {
    fs::read_to_string(control_file)
        .map(|s| s.trim().to_string())
        .unwrap_or_else(|_| "run".to_string())
}

fn url_encode(s: &str) -> String {
    let mut out = String::with_capacity(s.len() * 3);
    for &b in s.as_bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char);
            }
            b' ' => out.push_str("%20"),
            _ => {
                out.push('%');
                out.push_str(&format!("{:02X}", b));
            }
        }
    }
    out
}

fn curl_get(url: &str, cookie_jar: &str, referer: &str, accept: &str) -> Option<String> {
    let out = Command::new("curl")
        .args([
            "-sL",
            "--max-time",
            "10",
            "-b",
            cookie_jar,
            "-c",
            cookie_jar,
            "-A",
            UA,
            "-H",
            &format!("Referer: {}", referer),
            "-H",
            &format!("Accept: {}", accept),
            "-H",
            "Accept-Language: en-US,en;q=0.5",
            url,
        ])
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    String::from_utf8(out.stdout).ok()
}

fn extract_vqd(html: &str) -> Option<String> {
    for needle in ["vqd=", "vqd\":\"", "vqd':'", "vqd\": \"", "vqd': '"] {
        if let Some(pos) = html.find(needle) {
            let rest = &html[pos + needle.len()..];
            let token: String = rest
                .chars()
                .take_while(|c| c.is_ascii_alphanumeric() || *c == '-' || *c == '_')
                .collect();
            if !token.is_empty() {
                return Some(token);
            }
        }
    }
    None
}

fn unescape_json_str(s: &str) -> String {
    s.replace("\\/", "/")
        .replace("\\u0026", "&")
        .replace("\\\"", "\"")
}

fn extract_json_str(obj: &str, key: &str) -> Option<String> {
    let pat = format!("\"{}\":", key);
    let pos = obj.find(&pat)?;
    let mut rest = obj[pos + pat.len()..].trim_start();
    if !rest.starts_with('"') {
        return None;
    }
    rest = &rest[1..];
    let mut out = String::new();
    let mut escaped = false;
    for ch in rest.chars() {
        if escaped {
            out.push('\\');
            out.push(ch);
            escaped = false;
        } else if ch == '\\' {
            escaped = true;
        } else if ch == '"' {
            return Some(unescape_json_str(&out));
        } else {
            out.push(ch);
        }
    }
    None
}

fn extract_json_int(obj: &str, key: &str) -> i64 {
    let pat = format!("\"{}\":", key);
    let Some(pos) = obj.find(&pat) else {
        return 0;
    };
    let rest = obj[pos + pat.len()..].trim_start();
    let digits: String = rest.chars().take_while(|c| c.is_ascii_digit()).collect();
    digits.parse::<i64>().unwrap_or(0)
}

fn ddg_links(query_arg: &str) {
    let qs_run_wp = env::var("QS_RUN_WALLPAPER").unwrap_or_else(|_| "/tmp/quickshell/wallpaper".to_string());
    let control_file = format!("{}/ddg_search_control", qs_run_wp);
    let cookie_jar = format!("/tmp/serpantinum_ddg_cookies_{}.txt", std::process::id());
    let query = format!("{} wallpaper", query_arg.trim());
    let search_url = format!(
        "https://duckduckgo.com/?q={}&iar=images&iax=images&ia=images&kp=1",
        url_encode(&query)
    );

    let mut vqd = None;
    for _ in 0..3 {
        if let Some(html) = curl_get(
            &search_url,
            &cookie_jar,
            "https://duckduckgo.com/",
            "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        ) {
            if let Some(tok) = extract_vqd(&html) {
                vqd = Some(tok);
                break;
            }
        }
        thread::sleep(Duration::from_secs(1));
    }

    let Some(vqd) = vqd else {
        let _ = fs::remove_file(&cookie_jar);
        return;
    };

    let mut next_url: Option<String> = None;
    let mut seen_urls: HashSet<String> = HashSet::new();
    let stdout = io::stdout();

    for _ in 0..5 {
        let mut state = get_state(&control_file);
        if state == "stop" {
            break;
        }
        let paused_at = Instant::now();
        while state == "pause" {
            if paused_at.elapsed() >= Duration::from_secs(PAUSE_TIMEOUT_SECS) {
                let _ = fs::remove_file(&cookie_jar);
                return;
            }
            thread::sleep(Duration::from_secs(1));
            state = get_state(&control_file);
        }

        let url = if let Some(ref nu) = next_url {
            let mut u = format!("https://duckduckgo.com{}", nu);
            if !u.contains("p=1") {
                u.push_str("&p=1");
            }
            if !u.contains("vqd=") {
                u.push_str(&format!("&vqd={}", vqd));
            }
            u
        } else {
            format!(
                "https://duckduckgo.com/i.js?l=us-en&o=json&q={}&vqd={}&f=,,,&p=1&ex=-1",
                url_encode(&query),
                url_encode(&vqd)
            )
        };

        let Some(body) = curl_get(
            &url,
            &cookie_jar,
            &search_url,
            "application/json, text/javascript, */*; q=0.01",
        ) else {
            break;
        };

        // Parse each object in "results":[{...},{...}]
        if let Some(res_pos) = body.find("\"results\"") {
            let slice = &body[res_pos..];
            let mut depth = 0usize;
            let mut in_str = false;
            let mut esc = false;
            let mut obj_start: Option<usize> = None;

            for (idx, ch) in slice.char_indices() {
                if esc {
                    esc = false;
                    continue;
                }
                if ch == '\\' && in_str {
                    esc = true;
                    continue;
                }
                if ch == '"' {
                    in_str = !in_str;
                    continue;
                }
                if in_str {
                    continue;
                }
                if ch == '{' {
                    if depth == 0 {
                        obj_start = Some(idx);
                    }
                    depth += 1;
                } else if ch == '}' {
                    depth = depth.saturating_sub(1);
                    if depth == 0 {
                        if let Some(st) = obj_start {
                            let obj = &slice[st..=idx];
                            let w = extract_json_int(obj, "width");
                            let h = extract_json_int(obj, "height");
                            if w >= 1920 && h >= 1080 {
                                if let (Some(t), Some(img)) = (
                                    extract_json_str(obj, "thumbnail"),
                                    extract_json_str(obj, "image"),
                                ) {
                                    if seen_urls.insert(img.clone()) {
                                        let mut out = stdout.lock();
                                        if writeln!(out, "{}|{}", t, img).is_err() || out.flush().is_err() {
                                            let _ = fs::remove_file(&cookie_jar);
                                            return;
                                        }
                                    }
                                }
                            }
                        }
                        obj_start = None;
                    }
                } else if ch == ']' && depth == 0 && idx > 10 {
                    break;
                }
            }
        }

        next_url = extract_json_str(&body, "next").filter(|s| !s.is_empty());
        if next_url.is_none() {
            break;
        }
        thread::sleep(Duration::from_millis(200));
    }

    let _ = fs::remove_file(&cookie_jar);
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() >= 3 && args[1] == "ddg-links" {
        ddg_links(&args[2]);
    } else if args.len() >= 2 && args[1] != "ddg-links" {
        ddg_links(&args[1]);
    }
}
