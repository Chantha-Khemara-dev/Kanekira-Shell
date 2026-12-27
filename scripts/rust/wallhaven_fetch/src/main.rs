//! Fetch + parse wallpaper catalogue data for the Serpantinum Wallhaven tab.
//! Rust core replacing wallhaven_fetch.py (backup: wallhaven_fetch.py.bak).
//! Same CLI and JSON output, so the QML side is unchanged apart from the
//! program path: it prints one small JSON array QML can parse instantly.

use serde::{Deserialize, Serialize};
use sha1::{Digest, Sha1};
use serde_json::Value;
use std::collections::{HashMap, HashSet};
use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::sync::mpsc;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

const UA: &str = "Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0";
const WATERCRAFT_HOST: &str = "https://images.wallpaperscraft.com/image/single/";
const WCRAFT_SOURCES: [&str; 6] = ["wcraft", "dark", "nature", "anime", "fantasy", "space"];
const WATERMARK_HOSTS: [&str; 9] = [
    "shutterstock.", "istockphoto.", "gettyimages.", "alamy.", "123rf.",
    "dreamstime.", "depositphotos.", "vecteezy.", "freepik.",
];

#[derive(Clone, Debug, Default, Serialize, Deserialize)]
struct Item {
    #[serde(default)]
    key: String,
    #[serde(default)]
    id: String,
    #[serde(default)]
    source: String,
    #[serde(default)]
    thumb: String,
    #[serde(rename = "smallThumb", default)]
    small_thumb: String,
    #[serde(default)]
    path: String,
    #[serde(rename = "fallbackPath", default)]
    fallback_path: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    video: String,
    #[serde(rename = "videoFallback", default, skip_serializing_if = "String::is_empty")]
    video_fallback: String,
    #[serde(rename = "videoPreview", default, skip_serializing_if = "String::is_empty")]
    video_preview: String,
    #[serde(default)]
    url: String,
    #[serde(default)]
    res: String,
    #[serde(rename = "sizeKb", default)]
    size_kb: i64,
}

fn mk(key: &str, id: &str, source: &str, thumb: &str, small: &str, path: &str,
      fallback: &str, video: &str, vfb: &str, vprev: &str, url: &str, res: &str,
      size_kb: i64) -> Item {
    Item {
        key: key.to_string(), id: id.to_string(), source: source.to_string(),
        thumb: thumb.to_string(), small_thumb: small.to_string(),
        path: path.to_string(), fallback_path: fallback.to_string(),
        video: video.to_string(), video_fallback: vfb.to_string(),
        video_preview: vprev.to_string(), url: url.to_string(),
        res: res.to_string(), size_kb,
    }
}

// Tiny xorshift RNG seeded from the wall clock (the Python core used
// random.randint for page rotation; exact values do not matter).
struct Rng(u64);
impl Rng {
    fn new() -> Self {
        let n = SystemTime::now().duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos() as u64).unwrap_or(0x9e3779b97f4a7c15);
        let t = std::thread::current().id();
        let h = format!("{:?}", t).bytes().fold(0u64, |a, b| a.wrapping_mul(31).wrapping_add(b as u64));
        Rng((n ^ h ^ 0xa0761d6478bd642f).max(1))
    }
    fn next_u64(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x >> 12; x ^= x << 25; x ^= x >> 27;
        self.0 = x;
        x.wrapping_mul(0x2545F4914F6CDD1D)
    }
    fn range(&mut self, lo: u64, hi: u64) -> u64 {
        if hi <= lo { lo } else { lo + self.next_u64() % (hi - lo + 1) }
    }
    fn chance(&mut self, p: f64) -> bool {
        (self.next_u64() % 10000) as f64 / 10000.0 < p
    }
    fn choice<'a>(&mut self, v: &[&'a str]) -> &'a str {
        v[(self.next_u64() % v.len() as u64) as usize]
    }
}

// urllib.parse.quote with the default safe="/" (matches the Python core).
fn quote(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'_' | b'.' | b'-' | b'~' | b'/' => out.push(b as char),
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

// urllib.parse.quote_plus (urlencode): spaces become '+', nothing else safe.
fn quote_plus(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'_' | b'.' | b'-' | b'~' => out.push(b as char),
            b' ' => out.push('+'),
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

fn utf8_len(b: u8) -> usize {
    if b < 0x80 { 1 } else if b >> 5 == 0b110 { 2 } else if b >> 4 == 0b1110 { 3 } else { 4 }
}

// html.unescape equivalent for the entities seen in catalogue attributes.
fn decode_attr(s: &str) -> String {
    let bytes = s.as_bytes();
    let mut out = String::with_capacity(s.len());
    let mut i = 0usize;
    while i < bytes.len() {
        if bytes[i] == b'&' {
            if let Some(end) = s[i..].find(';') {
                let ent = &s[i + 1..i + end];
                let decoded: Option<String> = match ent {
                    "amp" => Some("&".into()),
                    "quot" => Some("\"".into()),
                    "lt" => Some("<".into()),
                    "gt" => Some(">".into()),
                    "apos" => Some("'".into()),
                    _ => {
                        if let Some(num) = ent.strip_prefix("#x").or_else(|| ent.strip_prefix("#X")) {
                            u32::from_str_radix(num, 16).ok().and_then(char::from_u32).map(|c| c.to_string())
                        } else if let Some(num) = ent.strip_prefix('#') {
                            num.parse::<u32>().ok().and_then(char::from_u32).map(|c| c.to_string())
                        } else { None }
                    }
                };
                if let Some(d) = decoded {
                    out.push_str(&d);
                    i += end + 1;
                    continue;
                }
            }
        }
        let n = utf8_len(bytes[i]).min(bytes.len() - i);
        out.push_str(&s[i..i + n]);
        i += n;
    }
    out
}

fn agent(timeout: u64) -> ureq::Agent {
    ureq::Agent::config_builder()
        .timeout_global(Some(Duration::from_secs(timeout.max(1))))
        .http_status_as_error(false)
        .build()
        .new_agent()
}

fn fetch_text(url: &str, timeout: u64) -> String {
    if url.is_empty() { return String::new(); }
    let agent = agent(timeout);
    match agent.get(url).header("User-Agent", UA).call() {
        Ok(mut resp) => resp.body_mut().read_to_string().unwrap_or_default(),
        Err(_) => String::new(),
    }
}

fn fetch_to_file(url: &str, path: &Path, timeout: u64) -> bool {
    let agent = agent(timeout);
    let resp = match agent.get(url).header("User-Agent", UA).call() {
        Ok(r) => r,
        Err(_) => return false,
    };
    if !resp.status().is_success() { return false; }
    let mut resp = resp;
    match resp.body_mut().read_to_vec() {
        Ok(bytes) => fs::write(path, bytes).is_ok(),
        Err(_) => false,
    }
}

fn pg(page: i64) -> i64 { if page < 1 { 1 } else { page } }

// ---- URL builders (mirror the Python core) ----

fn wcraft_order(sort: &str) -> &'static str {
    match sort {
        "hot" => "downloads",
        "date_added" => "date",
        _ => "ratings",
    }
}

fn wcraft_url(cat: &str, page: i64, query: &str, sort: &str, ignore_query: bool, rng: &mut Rng) -> String {
    let q = if ignore_query { "" } else { query.trim() };
    let order = wcraft_order(sort);
    let pgn = if sort == "random" { rng.range(1, 100) as i64 } else { pg(page) };
    if !q.is_empty() {
        if q.eq_ignore_ascii_case("anime") && (cat.is_empty() || cat == "all" || cat == "anime") {
            return format!("https://wallpaperscraft.com/catalog/anime/{}/1920x1080/page{}", order, pgn);
        }
        return format!("https://wallpaperscraft.com/search/?order={}&page={}&query={}&size=1920x1080",
                       order, pgn, quote(q));
    }
    if cat.is_empty() || cat == "all" {
        return format!("https://wallpaperscraft.com/all/{}/1920x1080/page{}", order, pgn);
    }
    format!("https://wallpaperscraft.com/catalog/{}/{}/1920x1080/page{}", cat, order, pgn)
}

fn clean_booru_tags(query: &str) -> Vec<String> {
    let s = query.trim().to_lowercase();
    if s.is_empty() { return Vec::new(); }
    let ignore = ["anime", "wallpaper", "wallpapers", "4k", "hd", "1080p", "background"];
    let remap = |w: &str| -> String {
        match w {
            "girl" => "1girl".to_string(), "girls" => "multiple_girls".to_string(),
            "dark" => "night".to_string(), "nature" => "landscape".to_string(),
            "city" => "cityscape".to_string(), other => other.to_string(),
        }
    };
    let is_remapped = |w: &str| matches!(w, "girl" | "girls" | "dark" | "nature" | "city");
    let words: Vec<String> = s.split(|c: char| c.is_whitespace() || c == ',')
        .filter(|w| !w.is_empty() && !ignore.contains(w))
        .map(|w| w.to_string()).collect();
    if words.is_empty() { return Vec::new(); }
    if words.len() == 2 && words[1].len() <= 3 && words[1].bytes().all(|b| b.is_ascii_digit()) {
        return vec![format!("{}-{}", words[0], words[1])];
    }
    if words.len() == 2 && !is_remapped(&words[0]) && !is_remapped(&words[1]) {
        return vec![format!("{}_{}", words[0], words[1])];
    }
    words.iter().map(|w| remap(w)).collect()
}

fn booru_url(prov: &str, page: i64, limit: i64, nsfw: bool, query: &str, sort: &str) -> String {
    let base = if prov == "yandere" { "https://yande.re/post.json" } else { "https://konachan.net/post.json" };
    let mut tags = clean_booru_tags(query);
    tags.push("width:1920..".into());
    tags.push("height:1080..".into());
    if sort == "toplist" || sort == "hot" {
        tags.push("order:score".into());
    } else if sort == "random" {
        tags.push("order:random".into());
    }
    if prov == "konachan" {
        tags.push("rating:safe".into());
    } else {
        tags.push(if nsfw { "rating:explicit" } else { "rating:safe" }.into());
    }
    format!("{}?limit={}&page={}&tags={}", base, limit, pg(page), quote(&tags.join(" ")))
}

fn web_search_url(query: &str, page: i64, sort: &str, rng: &mut Rng) -> String {
    let mut q = query.trim().to_string();
    if q.is_empty() {
        q = "4k desktop wallpaper".into();
    } else if !q.to_lowercase().contains("wallpaper") {
        q += " 4k wallpaper";
    }
    if sort == "date_added" { q += " latest"; }
    let pgn = if sort == "random" { rng.range(1, 12) as i64 } else { pg(page) };
    let first = (pgn - 1) * 35 + 1;
    format!("https://www.bing.com/images/async?q={}&first={}&count=35&adlt=strict&qft=+filterui:imagesize-wallpaper+filterui:aspect-wide",
            quote(&q), first)
}

fn motion_url(query: &str, page: i64, sort: &str, rng: &mut Rng) -> String {
    let q = query.trim();
    if sort == "random" {
        let p = rng.range(1, 30) as i64;
        let home = if p > 1 { format!("https://motionbgs.com/{}/", p) } else { "https://motionbgs.com/".to_string() };
        if !q.is_empty() && rng.chance(0.5) { return home; }
        if !q.is_empty() {
            let alt = rng.choice(&[q, "waifu", "anime", "girl", "cyberpunk", "genshin"]);
            return format!("https://motionbgs.com/search?q={}", quote(alt));
        }
        return home;
    }
    let p = pg(page);
    if !q.is_empty() {
        if p == 1 {
            return format!("https://motionbgs.com/search?q={}", quote(q));
        }
        let alts = ["waifu", "anime", "girl", "genshin", "cyberpunk"];
        let ql = q.to_lowercase();
        if (p - 2) >= 0 && (p - 2) < alts.len() as i64 && (ql == "anime girl" || ql == "ecchi") {
            return format!("https://motionbgs.com/search?q={}", quote(alts[(p - 2) as usize]));
        }
        return format!("https://motionbgs.com/{}/", p);
    }
    if p > 1 { format!("https://motionbgs.com/{}/", p) } else { "https://motionbgs.com/".to_string() }
}

fn wallhaven_url(query: &str, page: i64, sort: &str, nsfw: bool, atleast: &str, cats: &str) -> String {
    let sorting = match sort {
        "random" => "random",
        "date_added" => "date_added",
        "hot" => "hot",
        _ => "toplist",
    };
    let purity = if nsfw { "110" } else { "100" };
    let mut params = vec![
        format!("categories={}", quote_plus(cats)),
        format!("purity={}", quote_plus(purity)),
        format!("sorting={}", quote_plus(sorting)),
        format!("page={}", quote_plus(&pg(page).to_string())),
    ];
    if !atleast.is_empty() { params.push(format!("atleast={}", quote_plus(atleast))); }
    if !query.is_empty() { params.push(format!("q={}", quote_plus(query))); }
    format!("https://wallhaven.cc/api/v1/search?{}", params.join("&"))
}

#[derive(Clone, Default)]
struct Args {
    provider: String,
    page: i64,
    query: String,
    sort: String,
    nsfw: bool,
    live: bool,
    cache_dir: PathBuf,
    thumb_dir: String,
    max_age: i64,
    thumb_wait: f64,
    timeout: u64,
    download_thumbs: bool,
    rest: Vec<String>,
}

struct Job {
    parser: String,
    url: String,
    limit: usize,
}

fn build_jobs(args: &Args) -> Vec<Job> {
    let prov = args.provider.as_str();
    let page = args.page;
    let q = args.query.trim();
    let sort = args.sort.as_str();
    let nsfw = args.nsfw;
    let job = |parser: &str, url: String, limit: usize| Job { parser: parser.to_string(), url, limit };
    if args.live || prov == "motionbgs" {
        let mq = if !q.is_empty() { q } else if nsfw { "anime girl" } else { "" };
        let mut rng = Rng::new();
        return vec![job("motionbgs", motion_url(mq, page, sort, &mut rng), 0)];
    }
    if prov == "wh_4k" || prov == "wh_1080" || prov == "wallhaven" {
        let atleast = if prov == "wh_4k" { "3840x2160" } else { "1920x1080" };
        let cats = if nsfw && q.is_empty() { "010" } else { "111" };
        let mut jobs = vec![job("wallhaven", wallhaven_url(q, page, sort, nsfw, atleast, cats), 0)];
        if nsfw {
            jobs.push(job("yandere", booru_url("yandere", page, 16, true, q, sort), 12));
        }
        return jobs;
    }
    if !q.is_empty() {
        return vec![
            job("wallhaven", wallhaven_url(q, page, sort, nsfw, "1920x1080", "111"), 0),
            { let mut rng = Rng::new(); job("web", web_search_url(q, page, sort, &mut rng), 0) },
            job("konachan", booru_url("konachan", page, 18, false, q, sort), 0),
            job("yandere", booru_url("yandere", page, 18, nsfw, q, sort), 0),
        ];
    }
    if prov == "anime" {
        let mut rng = Rng::new();
        let pg1 = (page - 1) * 2 + 1;
        let mut jobs: Vec<Job> = Vec::new();
        if nsfw {
            jobs.push(job("yandere", booru_url("yandere", page, 18, true, "", sort), 14));
        }
        jobs.push(job("wallhaven", wallhaven_url("", page, sort, nsfw, "1920x1080", "010"), 14));
        jobs.push(job("anime", wcraft_url("anime", pg1, "", sort, true, &mut rng), 8));
        jobs.push(job("konachan", booru_url("konachan", page, 14, false, "", sort), 8));
        return jobs;
    }
    if prov == "all" {
        let mut rng = Rng::new();
        let mut jobs = vec![
            job("wcraft", wcraft_url("all", page, "", sort, false, &mut rng), 8),
            job("dark", wcraft_url("dark", page, "", sort, false, &mut rng), 6),
            job("nature", wcraft_url("nature", page, "", sort, false, &mut rng), 6),
            job("anime", wcraft_url("anime", page, "", sort, true, &mut rng), 6),
            job("konachan", booru_url("konachan", page, 14, false, "", sort), 6),
        ];
        if nsfw {
            jobs.push(job("yandere", booru_url("yandere", page, 10, true, "", sort), 6));
        }
        return jobs;
    }
    if prov == "konachan" || prov == "yandere" {
        let mut jobs = vec![job(prov, booru_url(prov, page, 24, nsfw, q, sort), 0)];
        if nsfw {
            jobs.push(job("yandere", booru_url("yandere", page, 10, true, q, sort), 6));
        }
        return jobs;
    }
    let mut rng = Rng::new();
    let mut jobs = vec![job(prov, wcraft_url(prov, page, q, sort, false, &mut rng), 0)];
    if nsfw {
        jobs.push(job("yandere", booru_url("yandere", page, 10, true, q, sort), 6));
    }
    jobs
}

// ---- Parsers ----

fn vstr(v: &Value, key: &str) -> String {
    v.get(key).and_then(|x| x.as_str()).unwrap_or("").to_string()
}

fn vany_str(v: &Value, key: &str) -> String {
    match v.get(key) {
        Some(Value::String(s)) => s.clone(),
        Some(Value::Number(n)) => n.to_string(),
        _ => String::new(),
    }
}

fn vi64(v: &Value, key: &str) -> i64 {
    match v.get(key) {
        Some(Value::Number(n)) => n.as_i64().unwrap_or_else(|| n.as_f64().map(|f| f as i64).unwrap_or(0)),
        Some(Value::String(s)) => s.trim().parse::<i64>().unwrap_or(0),
        _ => 0,
    }
}

fn parse_wcraft(prov: &str, text: &str) -> Vec<Item> {
    let re = regex::Regex::new(r"https://images\.wallpaperscraft\.com/image/single/([a-zA-Z0-9_]+)_300x168\.jpg").unwrap();
    let mut out = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();
    for cap in re.captures_iter(text) {
        let slug = cap[1].to_string();
        if !seen.insert(slug.clone()) { continue; }
        out.push(mk(
            &format!("{}-{}", prov, slug), &slug, prov,
            &format!("{}{}_1920x1080.jpg", WATERCRAFT_HOST, slug),
            &format!("{}{}_300x168.jpg", WATERCRAFT_HOST, slug),
            &format!("{}{}_3840x2160.jpg", WATERCRAFT_HOST, slug),
            &format!("{}{}_1920x1080.jpg", WATERCRAFT_HOST, slug),
            "", "", "",
            &format!("https://wallpaperscraft.com/wallpaper/{}", slug),
            "1920x1080", 0,
        ));
    }
    out
}

fn parse_web(text: &str) -> Vec<Item> {
    let re = regex::Regex::new(r#"m="(\{[^"]+\})"[^>]*href="([^"]*)""#).unwrap();
    let wre = regex::Regex::new(r"expw=(\d+)").unwrap();
    let hre = regex::Regex::new(r"exph=(\d+)").unwrap();
    let mut out: Vec<Item> = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();
    for cap in re.captures_iter(text) {
        let meta: Value = match serde_json::from_str(&decode_attr(&cap[1])) {
            Ok(v) => v,
            Err(_) => continue,
        };
        let href = decode_attr(&cap[2]);
        let murl = vstr(&meta, "murl");
        let turl = vstr(&meta, "turl");
        let mut purl = vstr(&meta, "purl");
        if purl.is_empty() { purl = murl.clone(); }
        let mut cid = vany_str(&meta, "cid");
        if cid.is_empty() { cid = vany_str(&meta, "md5"); }
        if cid.is_empty() { cid = out.len().to_string(); }
        let cid: String = cid.chars().filter(|c| c.is_ascii_alphanumeric() || *c == '_' || *c == '-').collect();
        if murl.is_empty() { continue; }
        let ml = murl.to_lowercase();
        let pl = purl.to_lowercase();
        if WATERMARK_HOSTS.iter().any(|h| ml.contains(h) || pl.contains(h)) { continue; }
        if seen.contains(&cid) { continue; }
        let w: i64 = wre.captures(&href).and_then(|c| c[1].parse().ok()).unwrap_or(0);
        let h: i64 = hre.captures(&href).and_then(|c| c[1].parse().ok()).unwrap_or(0);
        if w < 1920 || h < 1080 || w < h { continue; }
        seen.insert(cid.clone());
        let crisp = if turl.is_empty() { murl.clone() } else { format!("{}&w=640&h=360&c=7&rs=1&qlt=92", turl) };
        let hd = if turl.is_empty() { murl.clone() } else { format!("{}&w=1920&h=1080&qlt=100", turl) };
        out.push(mk(
            &format!("web-{}", cid), &cid, "web",
            &murl, &crisp, &murl, &hd, "", "", "",
            &purl, &format!("{}x{}", w, h), 0,
        ));
    }
    out
}

fn parse_booru(prov: &str, text: &str) -> Vec<Item> {
    let t = text.trim();
    if t.is_empty() || t.contains("<html") || t.contains("<!DOCTYPE") { return Vec::new(); }
    let arr: Vec<Value> = match serde_json::from_str(t) {
        Ok(v) => match v { Value::Array(a) => a, _ => return Vec::new() },
        Err(_) => return Vec::new(),
    };
    let host = if prov == "yandere" { "https://yande.re" } else { "https://konachan.net" };
    let mut out = Vec::new();
    for w in &arr {
        let file_url = vstr(w, "file_url");
        let jpeg_url = vstr(w, "jpeg_url");
        if file_url.is_empty() && jpeg_url.is_empty() { continue; }
        let width = vi64(w, "width");
        let height = vi64(w, "height");
        if width < 1920 || height < 1080 || width < height { continue; }
        let sample_url = vstr(w, "sample_url");
        let mut full = file_url.clone();
        if full.is_empty() { full = jpeg_url.clone(); }
        if full.is_empty() { full = sample_url.clone(); }
        let mut sample = sample_url.clone();
        if sample.is_empty() { sample = jpeg_url.clone(); }
        if sample.is_empty() { sample = full.clone(); }
        let mut grid = vstr(w, "preview_url");
        if grid.is_empty() { grid = sample.clone(); }
        let wid = vany_str(w, "id");
        let size = vi64(w, "file_size");
        let size_kb = if size != 0 { (size + 512) / 1024 } else { 0 };
        out.push(mk(
            &format!("{}-{}", prov, wid), &wid, prov,
            &sample, &grid, &full, &sample, "", "", "",
            &format!("{}/post/show/{}", host, wid),
            &format!("{}x{}", width, height), size_kb,
        ));
    }
    out
}

fn strip_webp(s: &str) -> String {
    if s.len() >= 5 && s.to_lowercase().ends_with(".webp") {
        format!("{}.jpg", &s[..s.len() - 5])
    } else {
        s.to_string()
    }
}

fn motion_preview(full: &str) -> String {
    if full.len() >= 4 && full.to_lowercase().ends_with(".jpg") {
        let stem = &full[..full.len() - 4];
        let sl = stem.to_lowercase();
        for suf in [".3840x2160", ".1920x1080"] {
            if sl.ends_with(suf) {
                return format!("{}.960x540.mp4", &stem[..stem.len() - suf.len()]);
            }
        }
        return format!("{}.960x540.mp4", stem);
    }
    full.to_string()
}

fn parse_motion(text: &str) -> Vec<Item> {
    let re = regex::Regex::new(r#"(?s)<a\s+title="([^"]*)"\s+href="?([^" >]+)"?[^>]*>(.*?)</a>"#).unwrap();
    let img1 = regex::Regex::new(r#"(?i)src="([^"]*/media/[^"]+\.(?:jpg|jpeg|webp))""#).unwrap();
    let img2 = regex::Regex::new(r"(?i)src=(/i/c/[^ >]+\.(?:jpg|jpeg|webp))").unwrap();
    let idre = regex::Regex::new(r"/media/(\d+)/").unwrap();
    let sizedre = regex::Regex::new(r"/i/c/\d+x\d+/").unwrap();
    let mut out: Vec<Item> = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();
    for cap in re.captures_iter(text) {
        let block = &cap[3];
        let img = match img1.captures(block).or_else(|| img2.captures(block)) {
            Some(c) => decode_attr(&c[1]),
            None => continue,
        };
        let img = if let Some(rest) = img.strip_prefix("//") {
            format!("https://{}", rest)
        } else if img.starts_with('/') {
            format!("https://motionbgs.com{}", img)
        } else { img };
        let wid = idre.captures(&img).map(|c| c[1].to_string())
            .unwrap_or_else(|| (out.len() + 1).to_string());
        if !seen.insert(wid.clone()) { continue; }
        let mut page_url = decode_attr(&cap[2]);
        if page_url.starts_with('/') {
            page_url = format!("https://motionbgs.com{}", page_url);
        }
        let full = strip_webp(&sizedre.replace(&img, "/"));
        let thumb = strip_webp(&sizedre.replace(&img, "/i/c/480x270/"));
        let preview = motion_preview(&full);
        let res = if full.contains("3840x2160") { "3840x2160" } else { "1920x1080" };
        out.push(mk(
            &format!("motionbgs-{}", wid), &wid, "motionbgs",
            &full, &thumb, &full, &thumb,
            &format!("https://motionbgs.com/dl/4k/{}", wid),
            &format!("https://motionbgs.com/dl/hd/{}", wid),
            &preview,
            if page_url.is_empty() { "https://motionbgs.com" } else { &page_url },
            res, 0,
        ));
    }
    out
}

fn parse_wallhaven(text: &str) -> Vec<Item> {
    let data: Value = match serde_json::from_str(text) {
        Ok(v) => v,
        Err(_) => return Vec::new(),
    };
    let arr = match data.get("data") {
        Some(Value::Array(a)) => a.clone(),
        _ => return Vec::new(),
    };
    let mut out = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();
    for item in &arr {
        let wid = vstr(item, "id");
        let path = vstr(item, "path");
        let thumbs = item.get("thumbs");
        let tget = |k: &str| thumbs.and_then(|t| t.get(k)).and_then(|x| x.as_str()).unwrap_or("").to_string();
        let mut thumb = tget("large");
        if thumb.is_empty() { thumb = tget("original"); }
        if thumb.is_empty() { thumb = path.clone(); }
        let mut small = tget("small");
        if small.is_empty() { small = thumb.clone(); }
        if wid.is_empty() || path.is_empty() || !seen.insert(wid.clone()) { continue; }
        let mut url = vstr(item, "url");
        if url.is_empty() { url = path.clone(); }
        let mut res = vstr(item, "resolution");
        if res.is_empty() { res = "1920x1080".into(); }
        out.push(mk(
            &format!("wh-{}", wid), &wid, "wallhaven",
            &thumb, &small, &path, &thumb, "", "", "",
            &url, &res, vi64(item, "file_size") / 1024,
        ));
    }
    out
}

fn parse(parser: &str, text: &str) -> Vec<Item> {
    match parser {
        "wcraft" | "dark" | "nature" | "anime" | "fantasy" | "space" => parse_wcraft(parser, text),
        "konachan" | "yandere" => parse_booru(parser, text),
        "web" => parse_web(text),
        "motionbgs" => parse_motion(text),
        "wallhaven" => parse_wallhaven(text),
        _ => Vec::new(),
    }
}

fn fetch_and_parse(args: &Args) -> Vec<Item> {
    let jobs = build_jobs(args);
    let timeout = args.timeout;
    let results: Vec<Vec<Item>> = std::thread::scope(|s| {
        let mut handles = Vec::new();
        for job in &jobs {
            let parser = job.parser.clone();
            let url = job.url.clone();
            let limit = job.limit;
            handles.push(s.spawn(move || {
                let text = fetch_text(&url, timeout);
                let mut items = parse(&parser, &text);
                if limit > 0 { items.truncate(limit); }
                items
            }));
        }
        handles.into_iter().map(|h| h.join().unwrap_or_default()).collect()
    });
    let mut out: Vec<Item> = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();
    for items in results {
        for it in items {
            if seen.insert(it.key.clone()) { out.push(it); }
        }
    }
    out
}

// ---- Thumbnail localisation ----

fn thumb_file(thumb_dir: &Path, slug: &str) -> PathBuf {
    thumb_dir.join(format!("{}_300x168.jpg", slug))
}

fn is_image(path: &Path) -> bool {
    let meta = match fs::metadata(path) { Ok(m) => m, Err(_) => return false };
    if meta.len() < 512 { return false; }
    if let Ok(mut f) = fs::File::open(path) {
        let mut head = [0u8; 3];
        if f.read_exact(&mut head).is_ok() {
            return (head[0] == 0xff && head[1] == 0xd8) || head == [0x89, b'P', b'N'];
        }
    }
    false
}

fn download_thumb(url: &str, path: &Path, timeout: u64) -> bool {
    // Unique temp name per process so a detached thread and the background
    // respawn can never write the same .part file at once.
    let tmp = PathBuf::from(format!("{}.part.{}", path.to_string_lossy(), std::process::id()));
    let ok = fetch_to_file(url, &tmp, timeout) && is_image(&tmp);
    if ok {
        let _ = fs::rename(&tmp, path);
        return true;
    }
    let _ = fs::remove_file(&tmp);
    false
}

fn spawn_background_thumbs(thumb_dir: &Path, timeout: u64, urls: &[String]) {
    if urls.is_empty() { return; }
    if let Ok(exe) = std::env::current_exe() {
        let _ = std::process::Command::new(exe)
            .arg("--download-thumbs")
            .arg(thumb_dir)
            .arg("--timeout")
            .arg(timeout.to_string())
            .arg("--")
            .args(urls.iter())
            .stdin(std::process::Stdio::null())
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .spawn();
    }
}

fn localise_thumbs(items: &mut [Item], thumb_dir: &Path, wait_secs: f64, timeout: u64) {
    let _ = fs::create_dir_all(thumb_dir);
    let mut missing: Vec<(String, PathBuf)> = Vec::new();
    let mut missing_urls: HashSet<String> = HashSet::new();
    for it in items.iter() {
        if !WCRAFT_SOURCES.contains(&it.source.as_str()) { continue; }
        if it.id.is_empty() { continue; }
        let path = thumb_file(thumb_dir, &it.id);
        if is_image(&path) {
            // handled below in the refresh pass
        } else if it.small_thumb.starts_with("http") && missing_urls.insert(it.small_thumb.clone()) {
            missing.push((it.small_thumb.clone(), path));
        }
    }

    let mut done: HashSet<String> = HashSet::new();
    if wait_secs > 0.0 && !missing.is_empty() {
        let (tx, rx) = mpsc::channel::<String>();
        for (url, path) in &missing {
            let tx = tx.clone();
            let url = url.clone();
            let path = path.clone();
            std::thread::spawn(move || {
                if download_thumb(&url, &path, timeout) {
                    let _ = tx.send(url);
                }
            });
        }
        drop(tx);
        let deadline = Instant::now() + Duration::from_secs_f64(wait_secs);
        loop {
            let remaining = deadline.saturating_duration_since(Instant::now());
            match rx.recv_timeout(remaining) {
                Ok(url) => { done.insert(url); }
                Err(_) => break,
            }
        }
    }

    for it in items.iter_mut() {
        if !WCRAFT_SOURCES.contains(&it.source.as_str()) { continue; }
        let path = thumb_file(thumb_dir, &it.id);
        if is_image(&path) {
            it.small_thumb = format!("file://{}", path.display());
        }
    }

    let remaining: Vec<String> = missing.iter()
        .filter(|(url, _)| !done.contains(url))
        .map(|(url, _)| url.clone())
        .collect();
    if !remaining.is_empty() {
        // Keep filling the disk cache quietly after we answer the UI.
        spawn_background_thumbs(thumb_dir, timeout, &remaining);
    }
}

// ---- Cache ----

fn cache_path(cache_dir: &Path, args: &Args) -> PathBuf {
    let key = [
        args.provider.as_str(),
        &args.page.to_string(),
        args.query.trim(),
        args.sort.as_str(),
        if args.nsfw { "1" } else { "0" },
        if args.live { "1" } else { "0" },
    ].join("|");
    let mut hasher = Sha1::new();
    hasher.update(key.as_bytes());
    let digest = hasher.finalize();
    let hex: String = digest.iter().map(|b| format!("{:02x}", b)).collect();
    cache_dir.join(format!("q-{}.json", &hex[..16.min(hex.len())]))
}

// ---- Args (same flags/defaults as the Python core) ----

fn default_cache_dir() -> PathBuf {
    match std::env::var("HOME") {
        Ok(h) if !h.is_empty() => PathBuf::from(h).join(".cache/serpantinum/wallhaven"),
        _ => PathBuf::from("~/.cache/serpantinum/wallhaven"),
    }
}

fn parse_args() -> Args {
    let mut args = Args {
        provider: "all".into(),
        page: 1,
        query: String::new(),
        sort: "toplist".into(),
        nsfw: false,
        live: false,
        cache_dir: default_cache_dir(),
        thumb_dir: String::new(),
        max_age: 3600,
        thumb_wait: 2.5,
        timeout: 8,
        download_thumbs: false,
        rest: Vec::new(),
    };
    let argv: Vec<String> = std::env::args().skip(1).collect();
    let mut i = 0usize;
    while i < argv.len() {
        let tok = argv[i].clone();
        let take_value = |args: &mut Args, i: &mut usize| -> Option<String> {
            let _ = args;
            if *i + 1 < argv.len() {
                *i += 1;
                Some(argv[*i].clone())
            } else { None }
        };
        match tok.as_str() {
            "--download-thumbs" => args.download_thumbs = true,
            "--provider" => if let Some(v) = take_value(&mut args, &mut i) { args.provider = v; },
            "--page" => if let Some(v) = take_value(&mut args, &mut i) { args.page = v.parse().unwrap_or(1); },
            "--query" => if let Some(v) = take_value(&mut args, &mut i) { args.query = v; },
            "--sort" => if let Some(v) = take_value(&mut args, &mut i) { args.sort = v; },
            "--nsfw" => if let Some(v) = take_value(&mut args, &mut i) { args.nsfw = v == "1" || v.eq_ignore_ascii_case("true"); },
            "--live" => if let Some(v) = take_value(&mut args, &mut i) { args.live = v == "1" || v.eq_ignore_ascii_case("true"); },
            "--cache-dir" => if let Some(v) = take_value(&mut args, &mut i) { args.cache_dir = PathBuf::from(v); },
            "--thumb-dir" => if let Some(v) = take_value(&mut args, &mut i) { args.thumb_dir = v; },
            "--max-age" => if let Some(v) = take_value(&mut args, &mut i) { args.max_age = v.parse().unwrap_or(3600); },
            "--thumb-wait" => if let Some(v) = take_value(&mut args, &mut i) { args.thumb_wait = v.parse().unwrap_or(2.5); },
            "--timeout" => if let Some(v) = take_value(&mut args, &mut i) { args.timeout = v.parse().unwrap_or(8); },
            "--" => {
                for rest in &argv[i + 1..] { args.rest.push(rest.clone()); }
                break;
            }
            other => args.rest.push(other.to_string()),
        }
        i += 1;
    }
    args
}

// ---- main ----

// ---- ddg-links mode (replaces get_ddg_links.py; backup: get_ddg_links.py.bak) ----
// Same stdout contract: one "thumbnail|image" line per >=1920x1080 result,
// same control-file pause/stop handling, same vqd bootstrap flow.

fn ddg_quote(s: &str) -> String {
    // urllib.parse.quote (safe='/')
    let mut out = String::new();
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'_' | b'.' | b'-' | b'~' | b'/' => out.push(b as char),
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

fn ddg_quote_plus(s: &str) -> String {
    // urllib.parse.urlencode (quote_plus)
    let mut out = String::new();
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'_' | b'.' | b'-' | b'~' => out.push(b as char),
            b' ' => out.push('+'),
            _ => out.push_str(&format!("%{:02X}", b)),
        }
    }
    out
}

fn ddg_control_state() -> String {
    let base = std::env::var("QS_RUN_WALLPAPER").unwrap_or_else(|_| "/tmp/quickshell/wallpaper".into());
    let f = Path::new(&base).join("ddg_search_control");
    fs::read_to_string(&f).map(|s| s.trim().to_string()).unwrap_or_else(|_| "run".into())
}

fn ddg_int(v: Option<&Value>) -> i64 {
    match v {
        Some(Value::Number(n)) => n.as_i64().unwrap_or_else(|| n.as_f64().map(|f| f as i64).unwrap_or(0)),
        Some(Value::String(s)) => s.trim().parse::<i64>().unwrap_or(0),
        _ => 0,
    }
}

fn mode_ddg(raw_query: &str) -> i32 {
    use std::io::Write;
    // Missing arg is handled by the dispatcher; "" searches " wallpaper"
    // exactly like the Python core (strip + " wallpaper").
    let query = format!("{} wallpaper", raw_query.trim());
    const DDG_UA: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36";
    let agent = agent(10);
    let search_url = format!(
        "https://duckduckgo.com/?q={}&iar=images&iax=images&ia=images&kp=1",
        ddg_quote(&query)
    );

    let re1 = regex::Regex::new(r"vqd=([0-9a-zA-Z_-]+)").ok();
    let re2 = regex::Regex::new(r#"vqd['"]?\s*:\s*['"]?([0-9a-zA-Z_-]+)"#).ok();
    let mut vqd: Option<String> = None;
    for _ in 0..3 {
        match agent
            .get(&search_url)
            .header("User-Agent", DDG_UA)
            .header("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8")
            .header("Accept-Language", "en-US,en;q=0.5")
            .header("Referer", "https://duckduckgo.com/")
            .call()
        {
            Ok(mut resp) => {
                let html = resp.body_mut().read_to_string().unwrap_or_default();
                let m = re1.as_ref().and_then(|r| r.captures(&html))
                    .or_else(|| re2.as_ref().and_then(|r| r.captures(&html)));
                if let Some(c) = m {
                    vqd = Some(c[1].to_string());
                    break;
                }
            }
            Err(_) => std::thread::sleep(Duration::from_secs(1)),
        }
    }
    let vqd = match vqd {
        Some(v) => v,
        None => return 0,
    };

    let stdout = std::io::stdout();
    let mut out = stdout.lock();
    let mut next_url: Option<String> = None;
    let mut seen: HashSet<String> = HashSet::new();

    for _ in 0..5 {
        let mut state = ddg_control_state();
        if state == "stop" {
            break;
        }
        let paused_at = Instant::now();
        while state == "pause" {
            if paused_at.elapsed() >= Duration::from_secs(600) {
                return 0;
            }
            std::thread::sleep(Duration::from_secs(1));
            state = ddg_control_state();
        }

        let url = if let Some(nx) = &next_url {
            let mut u = format!("https://duckduckgo.com{}", nx);
            if !u.contains("p=1") { u.push_str("&p=1"); }
            if !u.contains("vqd=") { u.push_str(&format!("&vqd={}", vqd)); }
            u
        } else {
            let params = [
                ("l", "us-en"), ("o", "json"), ("q", query.as_str()), ("vqd", vqd.as_str()),
                ("f", ",,,"), ("p", "1"), ("ex", "-1"),
            ];
            let qs: Vec<String> = params.iter().map(|(k, v)| format!("{}={}", ddg_quote_plus(k), ddg_quote_plus(v))).collect();
            format!("https://duckduckgo.com/i.js?{}", qs.join("&"))
        };

        let body = match agent
            .get(&url)
            .header("User-Agent", DDG_UA)
            .header("Accept", "application/json, text/javascript, */*; q=0.01")
            .header("Accept-Language", "en-US,en;q=0.5")
            .header("Referer", &search_url)
            .call()
        {
            Ok(mut resp) => resp.body_mut().read_to_string().unwrap_or_default(),
            Err(_) => break,
        };
        let data: Value = match serde_json::from_str(&body) {
            Ok(d) => d,
            Err(_) => break,
        };

        if let Some(results) = data.get("results").and_then(|r| r.as_array()) {
            for res in results {
                let w = ddg_int(res.get("width"));
                let h = ddg_int(res.get("height"));
                if w >= 1920 && h >= 1080 {
                    let t = res.get("thumbnail").and_then(|v| v.as_str()).unwrap_or("");
                    let img = res.get("image").and_then(|v| v.as_str()).unwrap_or("");
                    if !t.is_empty() && !img.is_empty() && seen.insert(img.to_string()) {
                        if writeln!(out, "{}|{}", t, img).is_err() || out.flush().is_err() {
                            return 0; // broken pipe: consumer gone (Python os._exit(0))
                        }
                    }
                }
            }
        }

        next_url = data.get("next").and_then(|v| v.as_str())
            .filter(|s| !s.is_empty()).map(|s| s.to_string());
        if next_url.is_none() {
            break;
        }
    }
    let _ = out.flush();
    0
}

fn main() {
    // Subcommand: ddg-links <query> (DuckDuckGo image search for the picker)
    {
        let mut cli = std::env::args();
        let _ = cli.next();
        if cli.next().as_deref() == Some("ddg-links") {
            match cli.next() {
                Some(q) => std::process::exit(mode_ddg(&q)),
                None => std::process::exit(0),
            }
        }
    }
    let args = parse_args();
    let cache_dir = args.cache_dir.clone();
    let thumb_dir = if args.thumb_dir.is_empty() {
        cache_dir.join("thumbs")
    } else {
        PathBuf::from(&args.thumb_dir)
    };
    let _ = fs::create_dir_all(&cache_dir);
    let _ = fs::create_dir_all(&thumb_dir);

    if args.download_thumbs {
        let urls: Vec<String> = args.rest.iter()
            .filter(|u| u.starts_with("http"))
            .cloned().collect();
        let timeout = args.timeout;
        std::thread::scope(|s| {
            for url in &urls {
                let td = thumb_dir.clone();
                let url = url.clone();
                s.spawn(move || {
                    let name = url.rsplit('/').next().unwrap_or("thumb.jpg").to_string();
                    download_thumb(&url, &td.join(name), timeout);
                });
            }
        });
        return;
    }

    let cpath = cache_path(&cache_dir, &args);
    let mut items: Option<Vec<Item>> = None;
    if args.sort != "random" {
        if let Ok(meta) = fs::metadata(&cpath) {
            let fresh = meta.modified().ok()
                .and_then(|t| t.elapsed().ok())
                .map(|d| d.as_secs() as i64)
                .unwrap_or(i64::MAX) < args.max_age;
            if fresh {
                if let Ok(data) = fs::read_to_string(&cpath) {
                    items = serde_json::from_str(&data).ok();
                }
            }
        }
    }

    let mut items = match items {
        Some(mut cached) => {
            // Refresh local thumb paths (a background prefetch may have finished).
            localise_thumbs(&mut cached, &thumb_dir, 0.0, args.timeout);
            cached
        }
        None => {
            let mut fetched = fetch_and_parse(&args);
            localise_thumbs(&mut fetched, &thumb_dir, args.thumb_wait, args.timeout);
            // Best-effort cache write (tmp + rename, like the Python core).
            if let Ok(json) = serde_json::to_string(&fetched) {
                let tmp = PathBuf::from(format!("{}.tmp", cpath.to_string_lossy()));
                if fs::write(&tmp, json).is_ok() {
                    let _ = fs::rename(&tmp, &cpath);
                }
            }
            fetched
        }
    };

    let _ = &mut items;
    match serde_json::to_string(&items) {
        Ok(json) => print!("{}", json),
        Err(_) => print!("[]"),
    }
}
